SUMMARY = "OpenSTLinux weston image with basic Wayland support (if enable in distro)."
LICENSE = "Proprietary"

include recipes-st/images/st-image.inc
include recipes-cargt/images/cargt-rauc-ab-flashlayout.inc

inherit core-image features_check

# let's make sure we have a good image...
REQUIRED_DISTRO_FEATURES = "wayland"

IMAGE_LINGUAS = "en-us"

IMAGE_FEATURES += "\
    splash              \
    package-management  \
    ssh-server-openssh  \
    hwcodecs            \
    tools-profile       \
    eclipse-debug       \
    allow-empty-password allow-root-login empty-root-password post-install-logging \
    tools-debug         \
    tools-sdk           \
    "

# Weston VNC (cargt-weston-vnc): mirror the panel to a VNC viewer, with
# mouse and keyboard. Opt-in, as in meta-imx-cargt, because it opens port
# 5900 on every interface: set CARGT_WESTON_VNC = "1" in local.conf, e.g.
# for test-rack boards. The viewer logs in as weston with that user's
# password; see CARGT_WESTON_VNC_EMPTY_PASSWORD in its recipe.
CARGT_WESTON_VNC ?= "0"

#
# INSTALL addons
#
CORE_IMAGE_EXTRA_INSTALL += " \
    resize-helper \
    st-hostname \
    \
    packagegroup-framework-core-base    \
    packagegroup-framework-tools-base   \
    \
    packagegroup-framework-core         \
    packagegroup-framework-tools        \
    \
    packagegroup-framework-core-extra   \
    \
    ${@bb.utils.contains('COMBINED_FEATURES', 'optee', 'packagegroup-optee-core', '', d)} \
    ${@bb.utils.contains('COMBINED_FEATURES', 'optee', 'packagegroup-optee-test', '', d)} \
    \
    ${@bb.utils.contains('COMBINED_FEATURES', 'tpm2', 'packagegroup-security-tpm2', '', d)} \
    \
    packagegroup-st-demo \
    \
    curl \
    ${@'cargt-weston-vnc' if d.getVar('CARGT_WESTON_VNC') == '1' else ''} \
    util-linux \
    util-linux-lsblk \
    iperf3 \
    can-utils \
    i2c-tools \
    ppp modemmanager \
    u-boot-fw-utils \
    mosquitto \
    libiio-tests \
    tmux \
    mc \
    vim \
    git \
    ${@bb.utils.contains('DISTRO_FEATURES', 'connman', 'connman-tools connman-tests connman-client', '', d)} \
    ${@bb.utils.contains('DISTRO_FEATURES', 'networkmanager', 'networkmanager networkmanager-nmcli networkmanager-nmtui', '', d)} \
    dtc \
    libiio libiio-tests \
    libp11 opensc openssl-bin \
    net-tools \
    packagegroup-core-tools-debug \
    packagegroup-core-tools-profile \
    packagegroup-core-buildessential \
    ${@bb.utils.contains('MACHINE_FEATURES', '00395', 'kernel-module-nxp-wlan nxp-wlan-firmware-nxp-common nxp-wlan-firmware-nxpiw610-sdio','', d)} \
    ${@bb.utils.contains('COMBINED_FEATURES', 'rauc', 'rauc rauc-conf fwu-gen-metadata-v2 u-boot-tools-stm32mp cargt-device-symlinks','', d)} \
    ${@bb.utils.contains('COMBINED_FEATURES', 'rauc', 'rauc-hawkbit-updater','', d)} \
    ${@bb.utils.contains('COMBINED_FEATURES', 'rauc', 'rauc-web-updater','', d)} \
    cargt-persist \
    ${@bb.utils.contains('COMBINED_FEATURES', 'rauc', 'cargt-growfs-root', '', d)} \
    kernel-modules \
    kernel-module-gud \
    kernel-devsrc \
    udev-extraconf \
    "

# The 00365 machines leave out MACHINE_FEATURES "splashscreen", so the
# "splash" image feature installs nothing there; add the Cargt boot splash
# (psplash-drm.bbappend) directly.
CORE_IMAGE_EXTRA_INSTALL += "${@bb.utils.contains('MACHINE_FEATURES', '00365', 'psplash-drm', '', d)}"

# NOTE:
#   packagegroup-st-demo are installed on rootfs to populate the package
#   database.

# The whole rootfs.ext4 must fit the rootfs partition: RAUC bundles carry
# it as-is into rootfs-a/-b, whose size is STM32MP_ROOTFS_SIZE (3 GiB on
# eMMC). The old fixed 2 GiB limit was below what the slot holds.
IMAGE_ROOTFS_MAXSIZE = "${STM32MP_ROOTFS_SIZE}"

# RAUC OTA demo marker - lets us visibly confirm an installed bundle actually
# took effect (not just that the boot slot flipped). Bump/remove once the
# demo is done.
cargt_write_ota_demo_marker () {
    echo "RAUC OTA demo build: $(date -u +%Y-%m-%dT%H:%M:%SZ)" > ${IMAGE_ROOTFS}${sysconfdir}/ota-demo-version
}
ROOTFS_POSTPROCESS_COMMAND += "${@bb.utils.contains('COMBINED_FEATURES', 'rauc', 'cargt_write_ota_demo_marker; ', '', d)}"