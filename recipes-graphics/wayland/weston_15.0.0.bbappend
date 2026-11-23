# Weston's VNC backend (vnc-backend.so), so a dev image can mirror the panel
# to a VNC viewer with mouse and keyboard (cargt-weston-vnc). It checks a
# login: the user Weston runs as, through PAM, over TLS. Same patches as
# meta-imx-cargt's weston-imx 15.0.1 append; tied to 15.0.0 so an update
# has to recheck them.
# - 0001, 0002: remove the wl_seat and zwp_input_method_v1 globals before
#   destroying them, so a remote client that drops mid-handshake doesn't
#   kill clients still binding them ("invalid global wl_seat").
# - 0003: build backend-vnc against meta-oe's aml 1.0 (aml1.pc); Weston 15
#   asks for aml 0.3 and failed to configure.
# - 0004: G2D renderer support in backend-vnc (i.MX only, compiled out here;
#   kept so the two layers carry the same series).
# - 0005: [vnc] shared-seat=true: VNC clients drive the existing seat, since
#   Chromium ignores a second wl_seat.
# - 0006: weston-screenshooter --output=NAME, which otherwise hangs waiting
#   on the VNC output while no viewer is connected.
FILESEXTRAPATHS:prepend := "${THISDIR}/weston:"
SRC_URI += " \
    file://0001-libweston-remove-the-wl_seat-global-before-destroyin.patch \
    file://0002-text-backend-remove-the-input_method-global-before-d.patch \
    file://0003-backend-vnc-build-against-aml-1.0.patch \
    file://0004-backend-vnc-support-the-G2D-renderer.patch \
    file://0005-backend-vnc-add-a-shared-seat-option.patch \
    file://0006-clients-screenshot-add-output-to-capture-one-output.patch \
"

# Built on every machine so one Weston stays in the sstate cache. Only dev
# images install it: vnc-backend.so is in weston-vnc, which pulls in
# neatvnc, aml and gnutls. Other images get the same
# weston and libweston packages, with libweston linked to libpam, which the
# Cargt distros already ship.
PACKAGECONFIG:append = " vnc"
DEPENDS += "aml"

PACKAGES =+ "${PN}-vnc"
SUMMARY:${PN}-vnc = "Weston VNC backend"
FILES:${PN}-vnc = "${libdir}/libweston-${WESTON_MAJOR_VERSION}/vnc-backend.so"
RDEPENDS:${PN}-vnc += "libweston-${WESTON_MAJOR_VERSION}"

# cargt-weston-vnc ships the PAM file (/etc/pam.d/weston-remote-access),
# with a lockout and with empty passwords refused unless the image opts in.
# Weston's own includes "login", whose nullok_secure fails without a tty.
# Without a PAM file, every VNC login is refused.
do_install:append() {
    rm -f ${D}${sysconfdir}/pam.d/weston-remote-access
    rmdir --ignore-fail-on-non-empty ${D}${sysconfdir}/pam.d ${D}${sysconfdir} 2>/dev/null || true
}
