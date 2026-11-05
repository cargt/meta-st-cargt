#@DESCRIPTION: WPE WebKit kiosk in cargt-image-dev and cargt-image-webkit
#
# Boots the image into a full-screen browser (cog) showing the
# cargt-webkit-kiosk demo page. Needs meta-webkit (wrynose-latest on
# wrynose, https://github.com/Igalia/meta-webkit) in bblayers.conf. Enable
# it from a build's local.conf:
#
#   require conf/include/cargt-webkit-kiosk.inc
#
# The WebKit trims that keep the image within the 3 GB rootfs slots are in
# dynamic-layers/webkit/recipes-browser/wpewebkit/wpewebkit_%.bbappend.

PREFERRED_PROVIDER_virtual/wpebackend = "wpebackend-fdo"

IMAGE_INSTALL:append:pn-cargt-image-dev = " cargt-webkit-kiosk"
IMAGE_INSTALL:append:pn-cargt-image-webkit = " cargt-webkit-kiosk"
