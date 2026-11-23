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

# Enrollment state goes on userfs (/usr/local), which both RAUC rootfs slots
# share, next to what cargt-persist keeps there.
# Write the node config to ${TELEPORT_PERSIST_DIR}/teleport.yaml; the default
# data_dir /var/lib/teleport links to ${TELEPORT_PERSIST_DIR}/data.
TELEPORT_PERSIST_DIR ?= "/usr/local/teleport"
TELEPORT_UNIT_AFTER ?= ""

# ExecReload uses procps pkill (-F/-L); busybox pkill lacks them.
RDEPENDS:${PN} += "procps"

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

    install -d ${D}${localstatedir}/lib
    ln -s ${TELEPORT_PERSIST_DIR}/data ${D}${localstatedir}/lib/teleport

    install -d ${D}${systemd_system_unitdir}
    sed -e 's#@BINDIR@#${bindir}#g' \
        -e 's#@PERSIST_DIR@#${TELEPORT_PERSIST_DIR}#g' \
        -e 's#@AFTER@#${TELEPORT_UNIT_AFTER}#' -e 's# *$##' \
        ${UNPACKDIR}/teleport.service \
        > ${D}${systemd_system_unitdir}/teleport.service
    chmod 0644 ${D}${systemd_system_unitdir}/teleport.service
}

FILES:${PN} = "${bindir}/teleport \
${localstatedir}/lib/teleport \
${systemd_system_unitdir}/teleport.service \
"
FILES:${PN}-tctl = "${bindir}/tctl"
FILES:${PN}-tsh = "${bindir}/tsh"
FILES:${PN}-tbot = "${bindir}/tbot"

INSANE_SKIP:${PN} += "ldflags"
