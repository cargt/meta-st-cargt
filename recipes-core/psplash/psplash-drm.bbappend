# Cargt boot splash: the Cargt logo, centred, in a light (default) or dark
# theme, turned with the panel like the Weston desktop. The same logos and
# colours as the psplash splash in meta-imx-cargt. ST's display has no fbdev
# emulation, so this stays on ST's DRM/KMS psplash-drm rather than oe-core
# psplash; there's no progress bar.
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

# "light" or "dark"; written to /etc/default/psplash, which can be edited
# on the device. Light by default, going into the dark Weston desktop
# (CARGT_WESTON_THEME in weston-init.bbappend).
CARGT_SPLASH_THEME ?= "light"

SRC_URI += " \
    file://cargt-logo-light-480.png \
    file://cargt-logo-light-200.png \
    file://cargt-logo-dark-480.png \
    file://cargt-logo-dark-200.png \
    file://cargt-psplash-drm-start \
    file://cargt-psplash-drm-quit-wait \
    file://zz-cargt-psplash-wait.conf \
    file://zz-cargt.conf \
    file://cargt-psplash.conf \
"

# The theme can differ per machine and lands in /etc/default/psplash
PACKAGE_ARCH = "${MACHINE_ARCH}"
# Changes feed (cortexa35 -> board); see the PR note in conf/layer.conf.
PR = "r2"

do_install:append() {
    for t in light dark; do
        for s in 480 200; do
            install -m 0644 ${UNPACKDIR}/cargt-logo-$t-$s.png ${D}${datadir}/splashscreen/
        done
    done
    install -Dm 0755 ${UNPACKDIR}/cargt-psplash-drm-start ${D}${libexecdir}/psplash/cargt-psplash-drm-start
    install -Dm 0755 ${UNPACKDIR}/cargt-psplash-drm-quit-wait ${D}${libexecdir}/psplash/cargt-psplash-drm-quit-wait

    install -d ${D}${sysconfdir}/default
    echo "CARGT_SPLASH_THEME=${CARGT_SPLASH_THEME}" > ${D}${sysconfdir}/default/psplash

    if ${@bb.utils.contains('DISTRO_FEATURES', 'systemd', 'true', 'false', d)}; then
        # OpenSTLinux 7.0 starts the splash as the template instance
        # psplash-drm-start@card0.service (udev 71-dev-dri-card0.rules), so the
        # drop-in has to sit on the template, not on psplash-drm-start.service.
        install -Dm 0644 ${UNPACKDIR}/zz-cargt.conf \
            ${D}${systemd_system_unitdir}/psplash-drm-start@.service.d/zz-cargt.conf
        install -Dm 0644 ${UNPACKDIR}/cargt-psplash.conf ${D}${nonarch_libdir}/tmpfiles.d/cargt-psplash.conf
        # Weston must not open the display before psplash-drm has exited
        install -Dm 0644 ${UNPACKDIR}/zz-cargt-psplash-wait.conf \
            ${D}${systemd_system_unitdir}/weston-graphical-session.service.d/zz-cargt-psplash-wait.conf
    fi
}

FILES:${PN} += " \
    ${libexecdir}/psplash \
    ${sysconfdir}/default/psplash \
    ${systemd_system_unitdir}/psplash-drm-start@.service.d \
    ${systemd_system_unitdir}/weston-graphical-session.service.d \
    ${nonarch_libdir}/tmpfiles.d \
"
CONFFILES:${PN} += "${sysconfdir}/default/psplash"
