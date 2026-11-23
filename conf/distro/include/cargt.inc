# Distribution definition for openstlinux

# from dev manual:
# Your configuration file needs to set the following variables:
#
#      DISTRO_NAME [required]
#      DISTRO_VERSION [required]
#      DISTRO_FEATURES [required if creating from scratch]
#      DISTRO_EXTRA_RDEPENDS [optional]
#      DISTRO_EXTRA_RRECOMMENDS [optional]
#      TCLIBC [required if creating from scratch]

LOCALCONF_VERSION = "2"
LAYER_CONF_VERSION ?= "7"

# =========================================================================
# Set default distro naming
# =========================================================================
require openstlinux-default-naming.inc

# =========================================================================
# Enable uninative support
# =========================================================================
INHERIT += "uninative"

# =========================================================================
# CVE exclusion
# =========================================================================
require conf/distro/include/cve-extra-exclusions.inc

# =========================================================================
# DISTRO features
# =========================================================================
# oe-core appends DISTRO_FEATURES_DEFAULTS (minus DISTRO_FEATURES_OPTED_OUT)
# to DISTRO_FEATURES, even though DISTRO_FEATURES is assigned with "=" below.
# Setting it here replaces oe-core's longer default list (3g, nfc, ptest,
# vulkan, x11...). pulseaudio stays enabled, as it was on scarthgap through
# DISTRO_FEATURES_BACKFILL; pipewire is added below.
DISTRO_FEATURES_DEFAULTS ?= " \
    acl debuginfod vfat \
    gobject-introspection-data ldconfig \
    pulseaudio \
    "

DISTRO_FEATURES  = "alsa"
DISTRO_FEATURES += "argp"
DISTRO_FEATURES += "ext2"
DISTRO_FEATURES += "ext4"
DISTRO_FEATURES += "largefile"
DISTRO_FEATURES += "ipv4"
DISTRO_FEATURES += "ipv6"
DISTRO_FEATURES += "multiarch"
DISTRO_FEATURES += "pci"
DISTRO_FEATURES += "wifi"
DISTRO_FEATURES += "nfs"
DISTRO_FEATURES += "usbgadget"
DISTRO_FEATURES += "usbhost"
DISTRO_FEATURES += "xattr"
DISTRO_FEATURES += "zeroconf"
DISTRO_FEATURES += "bluetooth"
DISTRO_FEATURES += "bluez5"

# add support of gstreamer
DISTRO_FEATURES:append = " gstreamer "

# add support of optee
DISTRO_FEATURES:append = " optee "

# add support of splashscreen
DISTRO_FEATURES:append = " splashscreen "

# add support of wayland
DISTRO_FEATURES:append = " wayland pam "

# add support of X11
DISTRO_FEATURES:append = " x11 "

# add support of KDE (since OE thud version)
DISTRO_FEATURES:append = " kde "

# add support of systemd
# DISTRO_FEATURES:append = " systemd " is added via include conf/distro/include/init-manager-systemd.inc
# which is include on conf/distro/defaultsetup.conf
DISTRO_FEATURES:append = " polkit "
# activate Predictable Network Interface Names
DISTRO_FEATURES:append = " pni-names "

# add support of efi
DISTRO_FEATURES:append:aarch64 = " efi "

# add support of InitRD installation package
DISTRO_FEATURES:append = " initrd "

# add support of autoresize through InitRD
DISTRO_FEATURES:append = " autoresize "

# add support of tpm2
#DISTRO_FEATURES:append = " tpm2 "

# pipewire too (pulseaudio stays, see DISTRO_FEATURES_DEFAULTS above)
DISTRO_FEATURES:append = "pipewire"

# Disabling sysvinit
DISTRO_FEATURES_OPTED_OUT += "sysvinit"


# =========================================================================
# SDK
# =========================================================================
SDKIMAGE_FEATURES = "dev-pkgs dbg-pkgs"

# =========================================================================
# Preferred version
# =========================================================================

# =========================================================================
# IMAGE addons
# =========================================================================
IMAGE_LINGUAS = "en-us en-gb"

LICENSE_FLAGS_ACCEPTED += " non-commercial commercial"

# X11 addons
DISTRO_EXTRA_RDEPENDS:append = " ${@bb.utils.contains('DISTRO_FEATURES', 'x11', 'xf86-video-modesetting', '', d)} "


# nmtui (NetworkManager's text UI, needs libnewt) is built so cargt-image-dev
# can ship it. The networkmanager package RRECOMMENDS every enabled
# sub-package, so drop nmtui from that list: other images keep nmcli only, and
# an image that wants nmtui asks for networkmanager-nmtui by name.
PACKAGECONFIG:append:pn-networkmanager = " modemmanager ppp nmtui"
RRECOMMENDS:networkmanager:remove:pn-networkmanager = "networkmanager-nmtui"

# NetworkManager owns Ethernet on NetworkManager distros, so drop oe-core's
# catch-all 80-wired.network (DHCP on every Ethernet link, default route
# metric 10). systemd-networkd still runs on machines with CAN, and without
# this file it ran DHCP on the same ports as NetworkManager and took the
# default route (and on a USB modem's ECM port, sent traffic over the SIM).
PACKAGECONFIG:remove:pn-systemd-conf = "${@bb.utils.contains('DISTRO_FEATURES', 'networkmanager', 'dhcp-ethernet', '', d)}"

# dnsmasq is installed for NetworkManager's ipv4.method=shared, which runs its
# own dnsmasq per connection. The stock dnsmasq.service with the stock config
# binds 0.0.0.0:53 on every interface, which makes NetworkManager's instance
# fail ("Address already in use"), so it stays off unless a product enables it.
SYSTEMD_AUTO_ENABLE:dnsmasq:pn-dnsmasq = "disable"
