# WebKit features a Cargt image doesn't need, left out to save flash (speech
# synthesis alone pulls in 27 MB of flite). Video, audio and Media Source
# stay. To build them back in, set CARGT_WEBKIT_TRIM = "" in local.conf.
CARGT_WEBKIT_TRIM ?= "accessibility avif gamepad jpegxl libbacktrace mediastream remote-inspector speech-synthesis spellcheck sysprof"
PACKAGECONFIG:remove = "${CARGT_WEBKIT_TRIM}"
PACKAGECONFIG:append = "${@' reduce-size' if d.getVar('CARGT_WEBKIT_TRIM') else ''}"

# Video needs GStreamer's mpegts library (plugins-bad) from 2.54 on, but the
# recipe only depends on plugins-bad through mediastream. Without it,
# do_configure fails on GSTREAMER_MPEGTS_LIBRARIES.
DEPENDS:append = " gstreamer1.0-plugins-bad"
