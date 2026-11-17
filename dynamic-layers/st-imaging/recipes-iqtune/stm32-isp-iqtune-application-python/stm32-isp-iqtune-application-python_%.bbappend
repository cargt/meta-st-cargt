# The IQTune board app reads the ISP statistics from libcamerasrc
# (statistic-get-average-up, statistic-get-histogram-up), which are
# GstValueArray properties. PyGObject can only convert those with the
# GStreamer Python overrides; without them the app's command loop dies with
# "TypeError: unknown type GstValueArray" and the PC tool shows
# "ISP Firmware Internal Error".
RDEPENDS:${PN} += "gstreamer1.0-python"
