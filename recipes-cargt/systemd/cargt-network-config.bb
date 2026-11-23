SUMMARY = "Cargt network manager split: systemd-networkd for CAN, NetworkManager for the rest"
DESCRIPTION = "On NetworkManager distros, enables systemd-networkd only on \
machines with CAN (MACHINE_FEATURES \"can\") and limits it to can0/can1 and \
the USB gadget; NetworkManager owns every other interface. Installs the CAN \
.network files, the presets that pick networkd's state, the networkd \
wait-online condition and NetworkManager's matching config."
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"

# The installed files depend on MACHINE_FEATURES, so this is machine-specific.
# systemd itself (cortexa35, shared between boards) only RRECOMMENDS it.
PACKAGE_ARCH = "${MACHINE_ARCH}"

# The CAN .network files used to be installed by a systemd bbappend, and the
# networkd preset was in systemd too. Unversioned on purpose: upstream systemd
# ships nothing at these paths.
RREPLACES:${PN} = "systemd"

S = "${UNPACKDIR}"

SRC_URI = " \
    file://80-can0.network \
    file://81-can1.network \
    file://00-cargt-networkd-can.preset \
    file://00-cargt-networkd-off.preset \
    file://50-cargt-networkmanager-wait-online.conf \
    file://90-cargt-networkd-devices.conf \
    file://50-cargt-usb-modem-route-metric.conf \
"

CARGT_NM = "${@bb.utils.contains('DISTRO_FEATURES', 'networkmanager', 'true', 'false', d)}"
CARGT_CAN = "${@bb.utils.contains('MACHINE_FEATURES', 'can', 'true', 'false', d)}"

do_install() {
    if ${CARGT_CAN}; then
        install -Dm 0644 ${S}/80-can0.network ${D}${sysconfdir}/systemd/network/80-can0.network
        install -Dm 0644 ${S}/81-can1.network ${D}${sysconfdir}/systemd/network/81-can1.network
    fi

    if ${CARGT_NM}; then
        if ${CARGT_CAN}; then
            install -Dm 0644 ${S}/00-cargt-networkd-can.preset \
                ${D}${systemd_unitdir}/system-preset/00-cargt-networkd.preset
            install -Dm 0644 ${S}/90-cargt-networkd-devices.conf \
                ${D}${sysconfdir}/NetworkManager/conf.d/90-cargt-networkd-devices.conf
        else
            install -Dm 0644 ${S}/00-cargt-networkd-off.preset \
                ${D}${systemd_unitdir}/system-preset/00-cargt-networkd.preset
        fi
        install -Dm 0644 ${S}/50-cargt-networkmanager-wait-online.conf \
            ${D}${systemd_system_unitdir}/systemd-networkd-wait-online.service.d/50-cargt-networkmanager-wait-online.conf
        install -Dm 0644 ${S}/50-cargt-usb-modem-route-metric.conf \
            ${D}${sysconfdir}/NetworkManager/conf.d/50-cargt-usb-modem-route-metric.conf
    fi
}

FILES:${PN} = " \
    ${sysconfdir}/systemd/network \
    ${sysconfdir}/NetworkManager/conf.d \
    ${systemd_unitdir}/system-preset \
    ${systemd_system_unitdir}/systemd-networkd-wait-online.service.d \
"
ALLOW_EMPTY:${PN} = "1"
