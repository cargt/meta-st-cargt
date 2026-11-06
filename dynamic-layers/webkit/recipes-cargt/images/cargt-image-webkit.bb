SUMMARY = "cargt-image-dev with the WPE WebKit browser"
LICENSE = "Proprietary"

require recipes-cargt/images/cargt-image-dev.bb

# Same as cargt-image-dev.bbappend, which only applies to cargt-image-dev itself
CORE_IMAGE_EXTRA_INSTALL += "supersim-connection"

CORE_IMAGE_EXTRA_INSTALL += "cargt-webkit-browser"

ROOTFS_POSTPROCESS_COMMAND += "install_webkit_launcher; "

install_webkit_launcher() {
    ini=${IMAGE_ROOTFS}${sysconfdir}/xdg/weston/weston.ini
    [ -f $ini ] || return 0
    grep -q "path=/usr/bin/cargt-webkit-browser" $ini && return 0
    printf "\n[launcher]\nicon=/usr/share/weston/icon/cargt-webkit-browser.png\npath=/usr/bin/cargt-webkit-browser\ndisplayname=Web Browser\n" >> $ini
}
