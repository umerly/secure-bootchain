# uvc-gadget (board as USB webcam) is only a build dependency here and is never installed,
# but it makes BitBake build libcamera and GStreamer. USB networking does not need it.
DEPENDS:remove = "uvc-gadget"
