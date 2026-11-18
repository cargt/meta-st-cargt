SUMMARY = "cargt-image-dev with the WPE WebKit browser"
LICENSE = "Proprietary"

require recipes-cargt/images/cargt-image-dev.bb

# Same as cargt-image-dev.bbappend, which only applies to cargt-image-dev itself
CORE_IMAGE_EXTRA_INSTALL += "supersim-connection"

CORE_IMAGE_EXTRA_INSTALL += "cargt-webkit-browser"

ROOTFS_POSTPROCESS_COMMAND += "install_webkit_launcher; "

install_webkit_launcher() {
    ini=${IMAGE_ROOTFS}${sysconfdir}/xdg/weston/weston.ini
    if [ ! -f $ini ]; then
        bbwarn "cargt-image-webkit: $ini not found, so the Web Browser launcher was not added to the Weston panel"
        return 0
    fi
    grep -q "path=/usr/bin/cargt-webkit-browser" $ini && return 0
    printf "\n[launcher]\nicon=/usr/share/weston/icon/cargt-webkit-browser.png\npath=/usr/bin/cargt-webkit-browser\ndisplayname=Web Browser\n" >> $ini
}
