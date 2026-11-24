SUMMARY = "NetworkManager connection profile for the KORE/Twilio Super SIM used by the onboard Telit CMB100 modem"
LICENSE = "CLOSED"

SRC_URI = "file://supersim.nmconnection"

S = "${UNPACKDIR}"

RDEPENDS:${PN} = "networkmanager"

do_install() {
    install -d ${D}${nonarch_libdir}/NetworkManager/system-connections
    install -m 0600 ${UNPACKDIR}/supersim.nmconnection ${D}${nonarch_libdir}/NetworkManager/system-connections/supersim.nmconnection
}

FILES:${PN} += "${nonarch_libdir}/NetworkManager/system-connections/supersim.nmconnection"

# NetworkManager requires connection files to be owner-only readable,
# and refuses to load ones that aren't.
