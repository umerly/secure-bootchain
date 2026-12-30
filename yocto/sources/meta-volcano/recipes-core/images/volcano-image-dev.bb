SUMMARY = "Volcano development image"
DESCRIPTION = "Headless development image for the volcano distro: st-image-core plus \
debugging tools and passwordless root login. Not for production."

# Start from ST's core image, which keeps the ST partition images (bootfs, vendorfs,
# userfs), the flash layouts and the OP-TEE packages
require recipes-st/images/st-image-core.bb

# Development only: passwordless root login over serial console and SSH, and
# root autologin on the serial console
IMAGE_FEATURES += " \
    empty-root-password \
    allow-empty-password \
    allow-root-login \
    serial-autologin-root \
    tools-debug \
    "

# tools-debug adds gdb, gdbserver and strace. ST's base packagegroups already
# provide i2c-tools, usbutils, pciutils, ethtool, memtester and the OP-TEE tests.
CORE_IMAGE_EXTRA_INSTALL += " \
    devmem2 \
    htop \
    openssh-sftp-server \
    rsync \
    "
