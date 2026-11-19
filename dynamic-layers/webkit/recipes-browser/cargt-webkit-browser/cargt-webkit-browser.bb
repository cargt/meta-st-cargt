SUMMARY = "Weston launcher for WPE WebKit"
DESCRIPTION = "cargt-webkit-browser opens a page in a maximized WPE WebKit \
window (cog, or MiniBrowser where WebKit is built with it), plus an icon for \
the Weston panel."
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = " \
    file://cargt-webkit-browser \
    file://cargt-webkit-browser.png \
"

S = "${UNPACKDIR}"

inherit allarch

do_install() {
    install -Dm 0755 ${S}/cargt-webkit-browser ${D}${bindir}/cargt-webkit-browser
    install -Dm 0644 ${S}/cargt-webkit-browser.png ${D}${datadir}/weston/icon/cargt-webkit-browser.png
}

FILES:${PN} += "${datadir}/weston/icon"

RDEPENDS:${PN} = "cog wpewebkit"
