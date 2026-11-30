#!/bin/bash
# RAUC "custom" bootloader backend for the TF-A FWU metadata A/B scheme,
# backed by U-Boot's env-based bootcount mechanism for automatic rollback
# safety (see 0007-enable-bootcount-env-for-ab-rollback-safety.patch).
#
# RAUC 1.15 calls this as (src/bootloaders/custom.c):
#   get-primary                 -> print the bootname U-Boot will boot next
#   set-primary BOOTNAME        -> make BOOTNAME the bank to boot next
#   get-state BOOTNAME          -> print "good" or "bad"
#   set-state BOOTNAME good|bad -> record BOOTNAME's state
#
# Who calls what:
#   rauc install      : set-state <target> bad (before writing), then
#                       set-primary <target> (after writing, before the
#                       post-install handler runs)
#   rauc status       : get-primary, get-state A, get-state B (read-only)
#   rauc status mark-good (rauc-mark-good.service, after
#   multi-user.target via rauc-mark-good-cargt.conf) : set-state <booted> good
#   rauc status mark-bad [booted|other] : set-state <slot> bad
#   cargt-rauc-arm-pending.service (after rauc-mark-good) : arm-pending
#   cargt-rauc-deadline.timer (10 min after boot) : deadline
#
# get-primary/get-state MUST stay free of side effects: any status query
# (rauc status, D-Bus GetSlotStatus from an update agent, and even the
# status fetch `rauc status mark-good` itself does before marking) runs
# them. Accepting a trial bank happens only in set-state ... good.
#
# Env variables owned by this script (all in U-Boot's env):
#   bootcmd / altbootcmd     : boot commands for the primary / fallback bank
#   upgrade_available        : 1 while a trial is armed (bootcount active)
#   bootcount / bootlimit    : U-Boot bootcount_env counters
#   rauc_bad                 : space-separated bootnames marked bad
#   cargt_arm_pending        : bootname installed but not armed yet, because
#                              TF-A's trial counter was too low (see
#                              set-primary and arm-pending)
#
# Every state change is written as ONE fw_setenv script (libubootenv
# writes the whole redundant env copy once), so a power loss mid-update
# can't leave e.g. bootcmd pointing at the new bank with altbootcmd stale.

# Matches CONFIG_BOOTCOUNT_BOOTLIMIT in the U-Boot patch - kept here too
# (not just relied on as a compiled-in default) because U-Boot only
# populates NEW default env entries into a genuinely fresh/reset
# environment; an environment already persisted by an older U-Boot build
# (i.e. any board that already went through provisioning before this
# rollback-safety feature existed) carries forward unaffected, silently
# leaving bootlimit unset and the whole safety net disabled. Setting it
# explicitly here makes set-primary self-installing regardless of when
# the board's environment was first created.
BOOTLIMIT=3

PART_PREFIX=/run/cargt-part
UPDATE_METADATA=/usr/lib/fwu/update_metadata.sh

# bootcmd_stm32mp returns to the U-Boot prompt when the bank can't be booted
# (no kernel, bad extlinux.conf), and U-Boot keeps servicing the watchdog at
# the prompt, so the board would sit there for good: bootcount only counts
# resets. "reset" after it makes a failed boot count as one, so U-Boot falls
# back to altbootcmd after bootlimit tries. If both banks are unbootable the
# board resets in a loop instead of stopping at the prompt; type "stop" at
# the autoboot prompt to get a console.
bootcmd_for() {
    case "$1" in
        A) echo "echo 'Boot A';setenv altboot 0;run bootcmd_stm32mp;reset" ;;
        B) echo "echo 'Boot B';setenv altboot 1;run bootcmd_stm32mp;reset" ;;
    esac
}

other_bootname() {
    case "$1" in
        A) echo "B" ;;
        B) echo "A" ;;
    esac
}

metadata_index() {
    case "$1" in
        A) echo 0 ;;
        B) echo 1 ;;
    esac
}

valid_bootname() {
    case "$1" in
        A|B) return 0 ;;
        *) return 1 ;;
    esac
}

# FIP bank TF-A BL2 really booted, as A or B (empty if unreadable). BL2
# records its FWU boot index in TAMP backup register 48 (byte 0xc0 of the
# TAMP nvram, bits [3:0]); scarthgap and wrynose TF-A both use it. U-Boot's
# reader of the same field, fwu_plat_get_bootidx() in
# board/st/common/stm32mp_fwu.c, is only built with
# CONFIG_FWU_MULTI_BANK_UPDATE, which our U-Boot patch 0007 disables. It can
# differ from rauc.slot: when a new FIP fails its TF-A trial, BL2 falls back
# to the old FIP bank while U-Boot's env still boots the new rootfs.
#
# 0x00 (bank A, counter 0) is ambiguous: it is what BL2 leaves after
# falling back to bank A, but the stm32-tamp-nvram driver also returns 0
# for a register outside the zones its access rights let Linux read. It
# is kept as bank A on purpose. On rootfs B that makes mark-good revert to
# A, which is a known-good bank; treating 0x00 as unknown would instead
# accept a FIP B that may just have failed its trial. Register 48 is in a
# zone Linux can read on every image we ship, so this only matters if the
# TAMP zone setup in TF-A/OP-TEE changes.
# CARGT_NVMEM_SYSFS overrides the sysfs path, for testing only.
NVMEM_SYSFS=${CARGT_NVMEM_SYSFS:-/sys/bus/nvmem/devices}
TAMP_NVRAM_NODE=nvram@46010100
FWU_INFO_BKPREG=48

fwu_info_byte() {
    local d
    for d in "$NVMEM_SYSFS"/*; do
        case "$(readlink -f "$d/of_node" 2>/dev/null)" in
            */"$TAMP_NVRAM_NODE") ;;
            *) continue ;;
        esac
        dd if="$d/nvmem" bs=4 skip=$FWU_INFO_BKPREG count=1 2>/dev/null | od -An -tu1 | awk '{print $1}'
        return
    done
}

booted_fip_bank() {
    local byte
    byte=$(fwu_info_byte)
    [ -n "$byte" ] || return
    case $((byte & 15)) in
        0) echo "A" ;;
        1) echo "B" ;;
    esac
}

# TF-A's FIP trial-boot counter, bits [7:4] of the same register (empty if
# unreadable). BL2 counts it down on each boot of a bank still in trial,
# runs the previous bank's FIP once it reaches 1, and resets it to
# FWU_MAX_TRIAL_REBOOT (4, same in TF-A v2.10 and v2.14) only when it boots
# an accepted bank. Non-secure Linux can read it but not write it.
FWU_MAX_TRIAL_REBOOT=4

fip_trial_count() {
    local byte
    byte=$(fwu_info_byte)
    [ -n "$byte" ] || return
    echo $((byte >> 4))
}

current_bootname() {
    local param
    for param in $(cat /proc/cmdline); do
        case "$param" in
            rauc.slot=*) echo "${param#rauc.slot=}"; return ;;
        esac
    done
}

getenv() {
    fw_printenv -n "$1" 2>/dev/null
}

# Bank named by the persisted bootcmd ("Boot A"/"Boot B"), i.e. the bank
# U-Boot tries first. Falls back to the running bank for an env that
# predates set-primary ever running (stock "run bootcmd_stm32mp" etc.).
bootcmd_bootname() {
    case "$(getenv bootcmd)" in
        *"Boot A"*) echo "A" ;;
        *"Boot B"*) echo "B" ;;
        *) current_bootname ;;
    esac
}

# True once U-Boot has given up on bootcmd's bank and is running altbootcmd
# (bootcount_env only counts - and only compares against bootlimit - while
# upgrade_available=1).
trial_exhausted() {
    local count limit
    [ "$(getenv upgrade_available)" = "1" ] || return 1
    count=$(getenv bootcount)
    limit=$(getenv bootlimit)
    [ -n "$limit" ] || limit=$BOOTLIMIT
    [ "${count:-0}" -gt "$limit" ] 2>/dev/null
}

is_marked_bad() {
    case " $(getenv rauc_bad) " in
        *" $1 "*) return 0 ;;
        *) return 1 ;;
    esac
}

# rauc_bad value with $1 added (add) or removed (del).
bad_list() {
    local op=$1 name=$2 out="" b
    for b in $(getenv rauc_bad); do
        [ "$b" = "$name" ] || out="$out $b"
    done
    [ "$op" = "add" ] && out="$out $name"
    echo $out
}

# Apply "name=value" lines from stdin as one env write (empty value deletes).
setenv_atomic() {
    fw_setenv --script -
}

# Refuse to hand the board to a bank with nothing installed in it (e.g. the
# still-empty -b bank of a freshly flashed board): check for an ext4
# superblock magic (0xEF53 at byte 1080) on its rootfs.
bank_has_rootfs() {
    local dev magic
    dev="$PART_PREFIX/rootfs-$(echo "$1" | tr 'AB' 'ab')"
    magic=$(dd if="$dev" bs=1 skip=1080 count=2 2>/dev/null | od -An -tx1 | tr -d ' \n')
    [ "$magic" = "53ef" ]
}

# True if bank $1's bootfs boots its own rootfs, i.e. every extlinux.conf on
# it says rauc.slot=$1. The bundle's bootfs image always says rauc.slot=A,
# and post-install.sh patches it when it installs into B. set-primary uses
# this to tell `rauc status mark-active` (the bank is complete) from the
# set-primary that `rauc install` runs before post-install.sh has patched it.
bootfs_names_bank() {
    local bank=$1 dev mnt slots
    dev="$PART_PREFIX/bootfs-$(echo "$bank" | tr 'AB' 'ab')"
    mnt=$(mktemp -d /tmp/cargt-bootfs.XXXXXX) || return 1
    if ! mount -t ext4 -o ro,noload "$dev" "$mnt" 2> /dev/null; then
        rmdir "$mnt"
        return 1
    fi
    slots=$(find "$mnt" -name extlinux.conf -exec grep -ohE 'rauc\.slot=[AB]' {} + 2> /dev/null | sort -u)
    umount "$mnt"
    rmdir "$mnt"
    [ "$slots" = "rauc.slot=$bank" ]
}

# Make $1 the confirmed-good baseline: accept it in FWU metadata (both
# indexes equal ends TF-A's own trial tracking), point bootcmd at it and
# altbootcmd at the other bank, disarm the bootcount safety net. $2 is the
# rauc_bad value to store alongside, $3 the cargt_arm_pending value (empty
# cancels a deferred arm).
commit_baseline() {
    local bank=$1 bad=$2 pending=${3:-} other idx
    other=$(other_bootname "$bank")
    idx=$(metadata_index "$bank")
    "$UPDATE_METADATA" "$idx" "$idx" accept > /dev/null || return 1
    setenv_atomic <<EOF
bootcmd=$(bootcmd_for "$bank")
altbootcmd=$(bootcmd_for "$other")
upgrade_available=0
bootcount=0
rauc_bad=$bad
cargt_arm_pending=$pending
EOF
}

# Arm a real trial of $1 in U-Boot's env (the FWU metadata side is armed
# separately: by arm_fwu_trial from set-primary or arm-pending, or by
# post-install.sh): bootcmd -> $1, altbootcmd -> the other bank, bootcount
# armed. $2 is upgrade_available (0 when $1 is
# the running bank). Cancels any deferred arm.
arm_env() {
    local bank=$1 trial=$2
    setenv_atomic <<EOF
bootcmd=$(bootcmd_for "$bank")
altbootcmd=$(bootcmd_for "$(other_bootname "$bank")")
bootlimit=$BOOTLIMIT
upgrade_available=$trial
bootcount=0
rauc_bad=$(bad_list del "$bank")
cargt_arm_pending=
EOF
}

# Start TF-A's FIP trial of $1 (FWU metadata: active $1, previous the
# running bank). Callers arm U-Boot first (arm_env $1 1), so TF-A never
# trials a FIP bank whose rootfs U-Boot won't boot:
#  - env write fails: nothing has changed.
#  - this metadata write fails, or power is lost before it: U-Boot boots
#    $1's rootfs on the running bank's FIP, and mark-good there takes the
#    "FIP failed its TF-A trial" branch, which reverts to the running bank.
# The other order is not safe. TF-A would run FIP $1 under the running
# bank's rootfs, and mark-good would then blame the running bank's FIP and
# switch to $1. If the write fails, point U-Boot back at the running bank.
arm_fwu_trial() {
    local bank=$1
    "$UPDATE_METADATA" "$(metadata_index "$bank")" "$(metadata_index "$current")" refuse > /dev/null && return 0
    echo "FWU metadata write for bank $bank failed; pointing U-Boot back at bank $current" >&2
    arm_env "$current" 0
    return 1
}

cmd=$1
current=$(current_bootname)
if ! valid_bootname "$current"; then
    echo "cannot determine booted bank (no rauc.slot=A|B on /proc/cmdline)" >&2
    exit 1
fi

case "$cmd" in
get-primary)
    # The bank the next boot will actually land on: bootcmd's bank, unless
    # U-Boot already exhausted its trial and is running altbootcmd.
    primary=$(bootcmd_bootname)
    if trial_exhausted; then
        primary=$(other_bootname "$primary")
    fi
    echo "$primary"
    ;;

get-state)
    bank=$2
    valid_bootname "$bank" || { echo "get-state: unknown bootname '$bank'" >&2; exit 1; }
    if is_marked_bad "$bank"; then
        echo "bad"
    elif [ "$bank" != "$current" ] && [ "$bank" = "$(bootcmd_bootname)" ] && trial_exhausted; then
        # bootcmd's bank failed bootlimit times and we're on the fallback,
        # but mark-good hasn't run yet to record that permanently.
        echo "bad"
    else
        echo "good"
    fi
    ;;

set-primary)
    # Called by rauc right after writing BOOTNAME, and by `rauc status
    # mark-active`. Arms a real trial when BOOTNAME isn't the running bank:
    # bootcmd -> BOOTNAME, altbootcmd -> the current (known-good) bank,
    # bootcount armed, so U-Boot falls back automatically if BOOTNAME never
    # reaches set-state ... good within bootlimit attempts.
    #
    # TF-A's FIP bank has to switch too. Otherwise BL2 keeps running the
    # current bank's FIP under BOOTNAME's rootfs, and mark-good then rejects
    # BOOTNAME as a failed FIP. For mark-active nothing else arms it, so
    # set-primary does, once BOOTNAME's bootfs is complete (see
    # bootfs_names_bank). During `rauc install` into B the bootfs isn't
    # patched yet, and post-install.sh arms the FWU trial after patching it.
    bank=$2
    valid_bootname "$bank" || { echo "set-primary: unknown bootname '$bank'" >&2; exit 1; }
    if [ "$bank" = "$current" ]; then
        # mark-active booted: also cancel a pending FWU trial of the other
        # bank, or TF-A would still run that bank's FIP on the next boot.
        # Not when TF-A already fell back to the other bank's FIP:
        # set-state ... good sorts that case out.
        # Disarming goes TF-A first, then U-Boot: the reverse of arming,
        # for the same reason (see arm_fwu_trial).
        fip=$(booted_fip_bank)
        if [ -z "$fip" ] || [ "$fip" = "$current" ]; then
            idx=$(metadata_index "$current")
            "$UPDATE_METADATA" "$idx" "$idx" accept > /dev/null || exit 1
        fi
        arm_env "$bank" 0
        exit $?
    fi
    bank_has_rootfs "$bank" || { echo "set-primary: bank $bank holds no rootfs" >&2; exit 1; }
    # BL2 decrements its FIP trial counter on every boot of a bank in
    # trial and refills it to 4 only when it boots an accepted bank, so
    # updates installed back to back (each reboot is a trial boot) drain
    # it: 4 -> 3 -> 2 -> 1. At 1 the new FIP gets no trial boot at all:
    # TF-A would run the old FIP straight away and the update would be
    # rejected on its first boot. Linux can't write the counter, so defer
    # instead: keep booting the current (accepted) bank, whose next boot
    # refills the counter, and let arm-pending arm the update and reboot
    # once more. 0 is fine: TF-A refills an empty counter.
    count=$(fip_trial_count)
    if [ "$count" = 1 ]; then
        echo "set-primary: TF-A's trial counter is $count/$FWU_MAX_TRIAL_REBOOT; bank $bank will be armed after the next reboot, which reboots once more into it" >&2
        setenv_atomic <<EOF
bootcmd=$(bootcmd_for "$current")
altbootcmd=$(bootcmd_for "$bank")
upgrade_available=0
bootcount=0
rauc_bad=$(bad_list del "$bank")
cargt_arm_pending=$bank
EOF
        exit $?
    fi
    # U-Boot first, then TF-A (see arm_fwu_trial).
    arm_env "$bank" 1 || exit 1
    if bootfs_names_bank "$bank"; then
        arm_fwu_trial "$bank" || exit 1
    else
        echo "set-primary: bank $bank's bootfs doesn't boot rauc.slot=$bank yet; leaving the FWU trial to post-install.sh" >&2
    fi
    ;;

deadline)
    # cargt-rauc-deadline.timer, 10 min after every boot: reboot a trial
    # boot that never got as far as rauc-mark-good (a unit hung the boot
    # before multi-user.target), so U-Boot counts it as a failed boot and
    # falls back to the other bank after bootlimit boots. The kernel and
    # hardware watchdogs don't catch this: systemd is alive and feeding
    # them. Does nothing unless the running bank is the one on trial.
    [ "$(getenv upgrade_available)" = "1" ] || exit 0
    [ "$(bootcmd_bootname)" = "$current" ] || exit 0
    systemctl -q is-active rauc-mark-good.service && exit 0
    echo "deadline: bank $current was not marked good in time (trial boot $(getenv bootcount)/$(getenv bootlimit)); rebooting" >&2
    systemctl stop weston-graphical-session.service 2> /dev/null
    systemctl --force reboot
    ;;

arm-pending)
    # cargt-rauc-arm-pending.service, after rauc-mark-good on every boot:
    # finish an update set-primary deferred. On this boot TF-A ran the
    # accepted bank, so its trial counter is full again: arm the pending
    # bank's FIP trial and U-Boot trial, as post-install.sh would have,
    # and reboot into it.
    bank=$(getenv cargt_arm_pending)
    [ -n "$bank" ] || exit 0
    cancel() {
        echo "arm-pending: not arming bank $bank: $1" >&2
        echo "cargt_arm_pending=" | setenv_atomic
        exit 1
    }
    valid_bootname "$bank" || cancel "unknown bootname"
    [ "$bank" != "$current" ] || cancel "it is already running"
    is_marked_bad "$bank" && cancel "it is marked bad"
    bank_has_rootfs "$bank" || cancel "it holds no rootfs"
    [ "$(getenv upgrade_available)" != "1" ] || cancel "a trial is already armed"
    fip=$(booted_fip_bank)
    count=$(fip_trial_count)
    if [ "$fip" != "$current" ] || [ "$count" = 1 ]; then
        # Not on the accepted bank's own FIP, or the counter didn't refill:
        # leave it pending for the next boot.
        echo "arm-pending: bank $bank stays pending (FIP bank ${fip:-?}, trial counter ${count:-?})" >&2
        exit 0
    fi
    arm_env "$bank" 1 || exit 1
    if ! arm_fwu_trial "$bank"; then
        # arm_fwu_trial put U-Boot back on $current, which also cleared
        # cargt_arm_pending. Keep the update pending so the next boot
        # retries it instead of dropping it.
        echo "cargt_arm_pending=$bank" | setenv_atomic
        echo "arm-pending: bank $bank stays pending, retrying on the next boot" >&2
        exit 1
    fi
    echo "arm-pending: armed bank $bank, rebooting into it"
    # Same reason as post-install.sh: weston must be gone before the GPU
    # driver shuts down.
    systemctl stop weston-graphical-session.service 2> /dev/null
    systemctl --no-block reboot
    ;;

set-state)
    bank=$2
    state=$3
    valid_bootname "$bank" || { echo "set-state: unknown bootname '$bank'" >&2; exit 1; }
    case "$state" in
    good)
        if [ "$bank" = "$current" ]; then
            # The real health checkpoint (rauc-mark-good.service). Same
            # handling whether we got here because a fresh install booted
            # fine, or because U-Boot already fell back to this bank after
            # the other one failed - in the latter case, record the failed
            # bank as bad before the trial counters that prove it are reset.
            fip=$(booted_fip_bank)
            failed_trial=
            if [ -z "$fip" ]; then
                echo "warning: can't read the booted FIP bank from TAMP, assuming $current" >&2
            elif [ "$fip" != "$current" ] && [ "$(bootcmd_bootname)" = "$fip" ] &&
                 [ "$(getenv upgrade_available)" = "1" ] && ! is_marked_bad "$current"; then
                # A trial of bank $fip is armed and TF-A ran its FIP, but
                # U-Boot ended up booting our rootfs instead: bank $fip's own
                # bootfs/rootfs could not be booted. Either its bootcount ran
                # out and U-Boot ran altbootcmd, or - before that -
                # bootcmd_stm32mp found no kernel on bootfs-$fip and its
                # distro scan fell through to our bootfs on the next
                # partition (seen with a bundle whose bootfs has no Image.gz:
                # bootcount 1, upgrade_available still 1). Both are a failed
                # trial of bank $fip, not a failed FIP $current: mark $fip bad
                # and re-accept $current, FWU metadata included, so TF-A
                # returns to this bank's FIP on the next boot. $current is
                # the bank the trial started from (altbootcmd), so it is
                # known good: re-accepting it never clears a bad mark.
                echo "bank $fip failed its trial boot: U-Boot booted rootfs $current while TF-A ran FIP $fip" >&2
                failed_trial=$fip
            elif [ "$fip" != "$current" ] && [ "$(bootcmd_bootname)" = "$fip" ]; then
                # Same picture with no trial armed (or with $current marked
                # bad): bank $fip is the accepted one and its FIP ran, but its
                # bootfs could not be booted and the distro scan fell through
                # to rootfs $current. That is not a trial result, so change
                # nothing: re-accepting $current would put FIP $current in
                # the FWU metadata without a TF-A trial, and clear a bad mark
                # it may carry from a FIP that failed one. Report it and fail
                # mark-good. The board keeps running rootfs $current, but
                # rauc install refuses to write $fip while TF-A runs its FIP
                # (set-state ... bad below), so repairing it needs a reflash
                # or a manual set-state by someone who knows FIP $current is
                # sound.
                echo "bootcmd names bank $fip and TF-A ran its FIP, but its bootfs could not be booted: U-Boot fell through to rootfs $current" >&2
                if is_marked_bad "$current"; then
                    why="bank $current is marked bad"
                else
                    why="no trial of bank $fip is armed"
                fi
                echo "$why; leaving the FWU metadata and bad marks alone" >&2
                exit 1
            elif [ "$fip" != "$current" ]; then
                # TF-A rejected this bank's FIP and booted the other bank's
                # firmware under our rootfs. Never accept a FIP that didn't
                # boot: go back to the bank whose firmware did run.
                echo "rootfs $current is running on FIP bank $fip: FIP $current failed its TF-A trial" >&2
                if is_marked_bad "$fip" || ! bank_has_rootfs "$fip"; then
                    echo "bank $fip is not bootable either, leaving the FWU metadata alone" >&2
                    exit 1
                fi
                commit_baseline "$fip" "$(bad_list add "$current")" || exit 1
                echo "reverted to bank $fip and marked $current bad; reboot to run bank $fip" >&2
                exit 1
            fi
            bad=$(bad_list del "$bank")
            if [ -n "$failed_trial" ]; then
                case " $bad " in
                    *" $failed_trial "*) ;;
                    *) bad="$bad $failed_trial" ;;
                esac
            elif [ "$(getenv upgrade_available)" = "1" ] && [ "$(bootcmd_bootname)" != "$current" ]; then
                if ! trial_exhausted; then
                    # An install into the other bank is pending and hasn't
                    # been booted yet (mark-good run by hand before the
                    # reboot) - don't cancel it.
                    echo "rauc_bad=$bad" | setenv_atomic
                    exit $?
                fi
                failed=$(other_bootname "$current")
                case " $bad " in
                    *" $failed "*) ;;
                    *) bad="$bad $failed" ;;
                esac
                echo "bank $failed failed its trial boot, staying on $current" >&2
            fi
            # Keep a deferred arm: this is normally the very boot that
            # refills TF-A's counter for it (arm-pending runs next).
            pending=$(getenv cargt_arm_pending)
            case " $bad " in
                *" $pending "*) pending="" ;;
            esac
            commit_baseline "$current" "$(echo $bad)" "$pending"
        else
            # Only clears a bad mark; making it boot is set-primary's job.
            # Read the env before starting fw_setenv: it takes the env lock
            # and then waits on stdin, so a fw_printenv inside the pipeline
            # (bad_list) could wait for that lock forever.
            bad=$(bad_list del "$bank")
            echo "rauc_bad=$bad" | setenv_atomic
        fi
        ;;
    bad)
        other=$(other_bootname "$bank")
        if [ "$bank" = "$current" ]; then
            # mark-bad on the running bank: switch to the other bank
            # (accepted, no trial - it's the known alternative, and there's
            # nothing to fall back to anyway).
            if is_marked_bad "$other" || ! bank_has_rootfs "$other"; then
                echo "set-state: refusing to mark $bank bad, bank $other is not bootable" >&2
                exit 1
            fi
            commit_baseline "$other" "$(bad_list add "$bank")" || exit 1
            # commit_baseline points bootcmd at $other; nothing else to do.
        else
            # Inactive bank: rauc install does this to its target before
            # overwriting it. If that bank was pending as primary (an
            # earlier install not yet rebooted into), cancel it so a
            # half-written bank can never be booted; set-primary re-arms it
            # once the new write completes.
            # Not while TF-A runs bank $bank's FIP under this rootfs (a FIP
            # fallback, whether or not mark-good has reverted it yet):
            # commit_baseline would accept FIP $current, which just failed
            # its TF-A trial, and the install would overwrite the bank whose
            # firmware did boot. The next boot sorts it out; install after it.
            # The exception is the bad-rootfs rollback that mark-good has
            # already handled: TF-A ran FIP $bank fine but its rootfs never
            # reached mark-good, so mark-good marked $bank bad and pointed
            # U-Boot and the FWU metadata back at $current. TAMP keeps
            # reporting FIP $bank until the next reboot, but FIP $current is
            # the accepted one and overwriting $bank is what the user wants.
            fip=$(booted_fip_bank)
            if [ -n "$fip" ] && [ "$fip" != "$current" ] &&
               ! { [ "$(bootcmd_bootname)" = "$current" ] &&
                   is_marked_bad "$fip" && ! is_marked_bad "$current" &&
                   [ "$(getenv upgrade_available)" != "1" ]; }; then
                echo "set-state: rootfs $current is running on FIP bank $fip; reboot before installing into bank $bank" >&2
                exit 1
            fi
            commit_baseline "$current" "$(bad_list add "$bank")"
        fi
        ;;
    *)
        echo "set-state: unknown state '$state'" >&2
        exit 1
        ;;
    esac
    ;;

*)
    echo "usage: $0 get-primary | set-primary A|B | get-state A|B | set-state A|B good|bad | arm-pending" >&2
    exit 1
    ;;
esac
