# NetworkManager is this distro's network manager (NETWORK_MANAGER =
# "networkmanager", see conf/distro/). systemd-networkd stays installed for
# CAN, which NetworkManager can't configure, but systemd must not enable it
# itself: since Yocto 6.0 networkd is its own package with an explicit
# SYSTEMD_SERVICE, and an explicit enable at rootfs time can't be undone by a
# preset. Whether it runs is decided per machine by cargt-network-config's
# preset (on with MACHINE_FEATURES "can", off without).
SYSTEMD_AUTO_ENABLE:${PN}-networkd = "${@bb.utils.contains('DISTRO_FEATURES', 'networkmanager', 'disable', 'enable', d)}"

# The machine-specific half (CAN .network files, the networkd preset, the
# wait-online condition, NetworkManager's matching config). systemd itself
# stays identical for every board sharing the cortexa35 feed.
RRECOMMENDS:${PN}:append:class-target = " cargt-network-config"
