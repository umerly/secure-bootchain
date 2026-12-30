# meta-volcano

The project's own Yocto layer: recipes, bbappends and configuration specific to this secure boot chain, kept separate from the upstream layers (oe-core, meta-openembedded, meta-st-*). Changes to upstream components go here as `.bbappend` files, never as edits inside the upstream submodules.

## Layer information

| | |
|---|---|
| Collection name | `volcano` |
| Priority | `10` (above the ST layers, which use 5 to 7) |
| Compatible with | Scarthgap |
| Depends on | `core`, `stm-st-stm32mp` (meta-st-stm32mp), `st-openstlinux` (meta-st-openstlinux) |

The layer is listed in `yocto/conf/bblayers.conf`. Check it is active from `make shell`:

```bash
bitbake-layers show-layers
```

## Layout

Recipes follow the usual `recipes-<category>/<name>/<name>_<version>.bb` layout, which `conf/layer.conf` picks up automatically:

```
meta-volcano/
├── conf/
│   ├── layer.conf
│   └── distro/volcano.conf
├── wic/sdcard-stm32mp215f-dk-volcano.wks.in
├── recipes-bsp/tools/usbotg-gadget-config.bbappend
├── recipes-core/images/volcano-image-dev.bb
└── recipes-st/packagegroups/packagegroup-framework-tools-base.bbappend
```

Typical additions:

| Path | For |
|---|---|
| `recipes-bsp/tf-a/tf-a-stm32mp_%.bbappend` | Changes to TF-A |
| `recipes-security/optee/optee-os-stm32mp_%.bbappend` | Changes to OP-TEE |
| `recipes-bsp/u-boot/u-boot-stm32mp_%.bbappend` | Changes to U-Boot |
| `recipes-kernel/linux/linux-stm32mp_%.bbappend` | Kernel config fragments and patches |
| `recipes-core/images/` | The project's own image recipes |

## The volcano distro

`conf/distro/volcano.conf` defines the project's distro, selected with `DISTRO ?= "volcano"` in `yocto/conf/local.conf`. It reuses ST's OpenSTLinux base (`openstlinux.inc` and the ST distro rules and providers), so systemd, OP-TEE, usrmerge, initrd and ST's package choices stay the same. On top of that it removes the display, audio, multimedia, Bluetooth and Wi-Fi features:

| Removed feature | What it would bring in |
|---|---|
| `x11`, `wayland` | X server, Weston compositor and their libraries |
| `opengl`, `vulkan`, `opencl` | GPU APIs (Mesa/GPU drivers) |
| `kde` | KDE frameworks support |
| `splashscreen` | The graphical boot splash screen (psplash) |
| `alsa`, `pulseaudio`, `pipewire` | Sound tools, plugins and servers |
| `gstreamer` | ST's GStreamer package group |
| `bluetooth`, `bluez5` | The BlueZ Bluetooth stack |
| `wifi` | `wpa-supplicant`, `iw` and the wireless regulatory database |

`alsa`, `bluetooth` and `wifi` are also removed from `MACHINE_FEATURES`, which drops the Broadcom firmware. The STM32MP215F-DK only has Bluetooth and Wi-Fi with an add-on M.2 card. To use one, or a USB dongle, delete those lines from `volcano.conf`. The kernel modules for these features are still installed, because they come from the kernel configuration.

Two bbappends remove what the features do not control:

| File | Purpose |
|---|---|
| `recipes-bsp/tools/usbotg-gadget-config.bbappend` | Stops building `uvc-gadget` (USB webcam function), which pulled in libcamera and GStreamer. USB networking still works |
| `recipes-st/packagegroups/packagegroup-framework-tools-base.bbappend` | Drops `v4l-utils` and `media-ctl` |

Image file names include the distro, e.g. `st-image-core-volcano-stm32mp21-disco.rootfs.wic`. ST's `st-image-weston` needs Wayland and does not build with this distro.

Check the resulting features from `make shell`:

```bash
bitbake-getvar DISTRO_FEATURES
```

## SD card layout

`wic/sdcard-stm32mp215f-dk-volcano.wks.in` defines the partitions of the `.wic` SD card image. `volcano.conf` selects it for `stm32mp21-disco` through `OPTEE_WIC_FILE`, so every image built with this distro uses it.

It replaces ST's `sdcard-stm32mp215f-dk-optee-vendorfs-example.wks.in`, with these differences:

| Partition | ST's example | This layout |
|---|---|---|
| TF-A BL2 | Named `fsbl1`, `fsbl2` (STM32MP1 names) | Named `fsbla1`, `fsbla2` (STM32MP2 names) |
| `metadata1`, `metadata2` | Generic type, random GUIDs | The type and partition GUIDs TF-A looks for first |
| `u-boot-env` | Generic type | U-Boot environment type GUID |
| `vendorfs`, `userfs` | Marked bootable | Not bootable, only `bootfs` is |

The names and GUIDs match the ones ST's `create_sdcard_from_flashlayout.sh` uses. Do not change them: the boot stages find their partitions by them.

Check which layout an image uses from `make shell`:

```bash
bitbake-getvar -r volcano-image-dev WKS_FILE
```

## volcano-image-dev

`recipes-core/images/volcano-image-dev.bb` is the project's development image, and the one CI builds:

```bash
make build IMAGE=volcano-image-dev
```

It builds on ST's `st-image-core` (with `require`), so it keeps everything that image has: the ST partition images (bootfs, vendorfs, userfs), the flash layouts for the SD card script, the OP-TEE client and tests, SSH (Dropbear) and `opkg`. On top of that it adds:

| Addition | What it does |
|---|---|
| `empty-root-password`, `allow-empty-password`, `allow-root-login` | Log in as `root` without a password, on the serial console and over SSH |
| `serial-autologin-root` | Logs in as `root` automatically on the serial console |
| `tools-debug` | `gdb`, `gdbserver`, `strace` |
| `devmem2` | Read and write physical memory and registers from the command line |
| `htop` | Process and CPU viewer |
| `openssh-sftp-server`, `rsync` | Copy files to the board with `scp`/`sftp` and `rsync` |

ST's base packagegroups already include `i2c-tools`, `usbutils`, `pciutils`, `ethtool`, `memtester` and `xtest`, so they are not listed again.

ST's naming rule appends the distro to every image name, so the output files are called `volcano-image-dev-volcano-stm32mp21-disco.*`.

Passwordless root makes this image unsuitable for anything outside the lab. A production image should be a separate recipe without these features.

## License

Covered by the repository's [LICENSE](../../../LICENSE) (GPLv3). Recipes declare the license of the software they build in their own `LICENSE` field.
