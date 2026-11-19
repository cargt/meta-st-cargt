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
    debug-tweaks        \
    tools-debug         \
    tools-sdk           \
    "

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
    ${@bb.utils.contains('DISTRO_FEATURES', 'networkmanager', 'networkmanager networkmanager-nmcli', '', d)} \
    dtc \
    libiio libiio-tests \
    libp11 opensc openssl-bin \
    net-tools \
    packagegroup-core-tools-debug \
    packagegroup-core-tools-profile \
    packagegroup-core-buildessential \
    ${@bb.utils.contains('MACHINE_FEATURES', '00378', 'cc33xx-firmware','', d)} \
    ${@bb.utils.contains('MACHINE_FEATURES', '00395', 'kernel-module-nxp-wlan nxp-wlan-firmware-nxp-common nxp-wlan-firmware-nxpiw610-sdio','', d)} \
    ${@bb.utils.contains('COMBINED_FEATURES', 'rauc', 'rauc rauc-conf fwu-gen-metadata-v2 u-boot-tools-stm32mp cargt-device-symlinks','', d)} \
    "

# The 00365 machines leave out MACHINE_FEATURES "splashscreen", so the
# "splash" image feature installs nothing there; add the Cargt boot splash
# (psplash-drm.bbappend) directly.
CORE_IMAGE_EXTRA_INSTALL += "${@bb.utils.contains('MACHINE_FEATURES', '00365', 'psplash-drm', '', d)}"

# NOTE:
#   packagegroup-st-demo are installed on rootfs to populate the package
#   database.

IMAGE_ROOTFS_MAXSIZE =  "2097152"

# Keep Wi-Fi profiles and the SSH host keys on userfs so they survive RAUC
# slot updates, as in cargt-image-dev.
CORE_IMAGE_EXTRA_INSTALL += "cargt-persist"
