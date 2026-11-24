SUMMARY = "Grow the root filesystem to fill its RAUC A/B slot at boot"
DESCRIPTION = "The rootfs ext4 is built only a little larger than its content \
(IMAGE_OVERHEAD_FACTOR), and the first-boot resize in the initrd and \
resize-helper is skipped for A/B slots. Without this, about half of each \
rootfs slot is never used. systemd-growfs grows the mounted filesystem \
online and does nothing once it already fills the partition."
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

SRC_URI = "file://cargt-growfs-root.service"
S = "${UNPACKDIR}"

inherit systemd allarch
SYSTEMD_SERVICE:${PN} = "cargt-growfs-root.service"

do_install() {
    install -Dm 0644 ${S}/cargt-growfs-root.service ${D}${systemd_system_unitdir}/cargt-growfs-root.service
}

# systemd-growfs is part of the main systemd package.
RDEPENDS:${PN} = "systemd"
