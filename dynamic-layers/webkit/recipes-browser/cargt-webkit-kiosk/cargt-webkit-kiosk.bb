SUMMARY = "Full-screen WPE WebKit kiosk with a Cargt demo page"
DESCRIPTION = "Boots the Weston session into cog showing a local, animated Cargt \
page with a link to cargt.com. Needs meta-webkit; see \
conf/include/cargt-webkit-kiosk.inc."
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

# The page shows the same logo as the boot splash.
FILESEXTRAPATHS:prepend := "${THISDIR}/../../../../recipes-core/psplash/files:"

SRC_URI = " \
    file://index.html \
    file://cargt-kiosk.service \
    file://cargt-logo-dark-480.png \
"

S = "${UNPACKDIR}"

inherit allarch

# cargt-kiosk.service is a user unit for the weston user's session
# (weston.service is one too), so systemd.bbclass doesn't enable it:
# link it into weston.service.wants here, so starting Weston starts it.
do_install() {
    install -Dm 0644 ${S}/index.html ${D}${datadir}/cargt-webkit-kiosk/index.html
    install -Dm 0644 ${S}/cargt-logo-dark-480.png ${D}${datadir}/cargt-webkit-kiosk/cargt-logo.png
    install -Dm 0644 ${S}/cargt-kiosk.service ${D}${systemd_user_unitdir}/cargt-kiosk.service
    install -d ${D}${systemd_user_unitdir}/weston.service.wants
    ln -s ../cargt-kiosk.service ${D}${systemd_user_unitdir}/weston.service.wants/cargt-kiosk.service
}

FILES:${PN} += "${datadir}/cargt-webkit-kiosk ${systemd_user_unitdir}"

RDEPENDS:${PN} = "cog wpewebkit weston-init"
