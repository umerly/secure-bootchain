# No camera or video use: drop the V4L2 command line tools
RDEPENDS:packagegroup-framework-tools-base-kernel:remove = "v4l-utils media-ctl"
