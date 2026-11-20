#!/bin/sh
# Keep per-device state on userfs (/usr/local) so it survives RAUC slot
# updates: NetworkManager connection keyfiles and SSH host keys. Runs once
# per boot before NetworkManager and sshd. Never prints keyfile contents.
set -u
P=/usr/local/etc
# NetworkManager.conf.d points the keyfile path here.
NM=$P/NetworkManager/system-connections
S=$P/ssh
install -d -m 0755 $P $P/NetworkManager $S
install -d -m 0700 $NM

# Copy user-created NM profiles from <root>/etc (keeps existing ones).
# Profiles this image ships in /usr/lib are skipped: older images kept
# those in /etc too, and a copy on userfs would shadow the shipped one
# (and any later update of it) for good.
SHIPPED=/usr/lib/NetworkManager/system-connections
import_nm() {
    [ -d "$1/etc/NetworkManager/system-connections" ] || return 0
    for f in "$1"/etc/NetworkManager/system-connections/*; do
        [ -f "$f" ] && [ ! -L "$f" ] || continue
        [ -e "$SHIPPED/${f##*/}" ] && continue
        [ -e "$NM/${f##*/}" ] && continue
        cp -pP "$f" "$NM/" && copied=$((copied + 1))
    done
}

# import_nm and import_ssh count the files they copy here.
copied=0

# Seed the userfs SSH host keys from <root>/etc/ssh, if it has any and
# userfs has none yet. Only the ECDSA and Ed25519 keys: those are the ones
# sshd_config.d/50-cargt-userfs-hostkeys.conf lists on userfs.
has_ssh_keys() {
    [ -f "$1/etc/ssh/ssh_host_ecdsa_key" ] || [ -f "$1/etc/ssh/ssh_host_ed25519_key" ]
}
import_ssh() {
    ls $S/ssh_host_*_key >/dev/null 2>&1 && return 0
    has_ssh_keys "$1" || return 0
    for k in "$1"/etc/ssh/ssh_host_ecdsa_key "$1"/etc/ssh/ssh_host_ed25519_key; do
        # Never follow a symlink out of the other slot's /etc/ssh.
        [ -f "$k" ] && [ ! -L "$k" ] || continue
        cp -pP "$k" "$S/" && copied=$((copied + 1))
        [ -f "$k.pub" ] && [ ! -L "$k.pub" ] && cp -pP "$k.pub" "$S/"
    done
}

# One-time import from the other slot. Images without cargt-persist kept
# Wi-Fi profiles and SSH host keys in each slot's own /etc, so on the
# first boot after updating from one, the user's profiles and the device's
# SSH identity are in the other (previous) slot, not this one. Import them
# once, read-only, before this slot's own /etc. The stamp is written only
# after the other slot was looked at (or holds no filesystem), so a boot
# without /run/cargt-part tries again next time.
STAMP=$P/.cargt-persist-imported
import_other_slot() {
    [ -e $STAMP ] && return 0
    slot=$(sed -n 's/.*rauc\.slot=\([AB]\).*/\1/p' /proc/cmdline)
    case "$slot" in
        A) other=b ;;
        B) other=a ;;
        *) return 0 ;;
    esac
    dev=/run/cargt-part/rootfs-$other
    [ -b "$dev" ] || return 0
    mnt=$(mktemp -d /run/cargt-persist.XXXXXX) || return 0
    if mount -t ext4 -o ro,noload,nodev,nosuid,noexec "$dev" "$mnt" 2>/dev/null; then
        copied=0
        import_nm "$mnt"
        import_ssh "$mnt"
        umount "$mnt"
        [ $copied = 0 ] || echo "imported $copied NetworkManager profile(s) and SSH host key(s) from rootfs-$other" | systemd-cat -t cargt-persist
    fi
    # /run is tmpfs: if umount failed, the directory goes away at reboot.
    rmdir "$mnt" 2>/dev/null
    touch $STAMP
}

import_other_slot
# Profiles created in this slot's /etc before the keyfile path moved.
import_nm ""

# SSH host keys: sshd_config.d lists these first, so the device keeps one
# identity across slots. Seed from this slot's keys, or generate.
if ! ls $S/ssh_host_*_key >/dev/null 2>&1; then
    if has_ssh_keys ""; then
        import_ssh ""
    else
        ssh-keygen -q -t ecdsa -N '' -f $S/ssh_host_ecdsa_key
        ssh-keygen -q -t ed25519 -N '' -f $S/ssh_host_ed25519_key
    fi
    chmod 0600 $S/ssh_host_*_key
fi
exit 0
