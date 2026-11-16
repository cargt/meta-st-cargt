SUMMARY = "Keep NetworkManager profiles on userfs across RAUC updates"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = " \
    file://cargt-persist.sh \
    file://cargt-persist.service \
    file://50-cargt-userfs-keyfile.conf \
"
S = "${UNPACKDIR}"

inherit systemd allarch
SYSTEMD_SERVICE:${PN} = "cargt-persist.service"

do_install() {
    install -Dm 0755 ${S}/cargt-persist.sh ${D}${libexecdir}/cargt-persist.sh
    install -Dm 0644 ${S}/cargt-persist.service ${D}${systemd_system_unitdir}/cargt-persist.service
    install -Dm 0644 ${S}/50-cargt-userfs-keyfile.conf ${D}${sysconfdir}/NetworkManager/conf.d/50-cargt-userfs-keyfile.conf
}

FILES:${PN} += "${libexecdir}/cargt-persist.sh"
RDEPENDS:${PN} = "networkmanager"
