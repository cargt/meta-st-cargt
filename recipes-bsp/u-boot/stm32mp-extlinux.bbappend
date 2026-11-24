# No MENU line in extlinux.conf. ST writes "MENU BACKGROUND <splash>" even for a
# single label, and any MENU line makes U-Boot's sysboot show an interactive
# menu ("Enter choice:"). One stray byte on the console during its TIMEOUT
# cancels the timeout, and U-Boot then waits for Enter forever. Without the MENU
# line, sysboot boots the default label at once. The cost is ST's U-Boot splash
# on the panel during that window; the Cargt splash comes from psplash in Linux.
UBOOT_EXTLINUX_SPLASH = ""

# Root by device path on the RAUC A/B machines (see the machine confs). ST's
# machine include forces root=PARTUUID=... for the eMMC and SD card targets in
# an anonymous function; this one runs after it and puts our value back.
python __anonymous() {
    for target in ('target-emmc', 'target-sdcard'):
        root = d.getVar('CARGT_EXTLINUX_ROOT:%s' % target)
        if root:
            d.setVar('UBOOT_EXTLINUX_ROOT:%s' % target, root)
}
# ST's class lists its per-target vardeps as UBOOT_EXTLINUX:<VAR>:<target>,
# which aren't the real variable names, so a change to the root= above would
# reuse a cached extlinux.conf. Make the task depend on the values we set.
do_create_multiextlinux_config[vardeps] += "CARGT_EXTLINUX_ROOT:target-emmc CARGT_EXTLINUX_ROOT:target-sdcard"
