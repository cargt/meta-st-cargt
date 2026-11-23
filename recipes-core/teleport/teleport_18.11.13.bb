DESCRIPTION = "Installs the Teleport Client, NOTE: this recipe does not compile the source code, it only installs the pre-compiled binaries from goteleport.com/download"
LICENSE = "Apache-2.0"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/Apache-2.0;md5=89aea4e17d99a7cacdbeed46a0096b10"
SUMMARY = "Teleport Client"
FILE_NAME = "teleport-v${PV}-linux-arm64-bin.tar.gz"

SRC_URI = "https://cdn.teleport.dev/${FILE_NAME} \
           file://teleport.service \
"

SRC_URI[sha256sum] = "443198d1e13ee3dcff6c89401ddd1fbc941b13a90ea1d9a5a20ab2929247c135"

S = "${UNPACKDIR}/teleport"

inherit systemd

# Starts only once /etc/teleport.yaml exists (ConditionPathExists), so an
# image that has not been enrolled leaves it inactive.
SYSTEMD_SERVICE:${PN} = "teleport.service"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"

# Prebuilt arm64 binaries only
COMPATIBLE_HOST = "aarch64.*-linux"

# Disable already-stripped as it is not needed
INSANE_SKIP:${PN} += "already-stripped"
INSANE_SKIP:${PN}-tbot += "ldflags"

PACKAGES = "${PN} ${PN}-tctl ${PN}-tsh ${PN}-tbot"

do_install() {
    install -d ${D}${bindir}
    install -m 0755 ${S}/teleport ${D}${bindir}
    install -m 0755 ${S}/tctl ${D}${bindir}
    install -m 0755 ${S}/tsh ${D}${bindir}
    install -m 0755 ${S}/tbot ${D}${bindir}

    install -d ${D}/var/lib/teleport

    install -d ${D}${systemd_system_unitdir}
    sed -e 's#@BINDIR@#${bindir}#' ${UNPACKDIR}/teleport.service \
        > ${D}${systemd_system_unitdir}/teleport.service
    chmod 0644 ${D}${systemd_system_unitdir}/teleport.service
}

FILES:${PN} = "${bindir}/teleport \
/var/lib/teleport \
${systemd_system_unitdir}/teleport.service \
"
FILES:${PN}-tctl = "${bindir}/tctl"
FILES:${PN}-tsh = "${bindir}/tsh"
FILES:${PN}-tbot = "${bindir}/tbot"

INSANE_SKIP:${PN} += "ldflags"
