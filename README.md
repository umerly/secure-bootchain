# secure-bootchain

[![Yocto build](https://github.com/umerly/secure-bootchain/actions/workflows/build.yml/badge.svg)](https://github.com/umerly/secure-bootchain/actions/workflows/build.yml)
[![Lint](https://github.com/umerly/secure-bootchain/actions/workflows/lint.yml/badge.svg)](https://github.com/umerly/secure-bootchain/actions/workflows/lint.yml)
[![Yocto Project](https://img.shields.io/badge/Yocto-Scarthgap_5.0.17-0F6AB4)](https://docs.yoctoproject.org/5.0.17/)
[![Machine](https://img.shields.io/badge/Machine-stm32mp21--disco-03234B?logo=stmicroelectronics&logoColor=white)](https://github.com/STMicroelectronics/meta-st-stm32mp)
[![Distro](https://img.shields.io/badge/Distro-openstlinux--weston-E6007E)](https://github.com/STMicroelectronics/meta-st-openstlinux)
[![Build](https://img.shields.io/badge/Build-Docker_%7C_Podman-2496ED?logo=docker&logoColor=white)](docker/Dockerfile)
[![License](https://img.shields.io/badge/License-GPLv3-blue)](LICENSE)

[![ST Wiki](https://img.shields.io/badge/ST_Wiki-STM32MPU-03234B?style=for-the-badge&logo=stmicroelectronics&logoColor=white)](https://wiki.st.com/stm32mpu)
[![Yocto Wiki](https://img.shields.io/badge/Yocto_Project-Wiki-0F6AB4?style=for-the-badge)](https://wiki.yoctoproject.org/wiki/Main_Page)
[![Yocto Docs](https://img.shields.io/badge/Yocto_Project-Scarthgap_Docs-0F6AB4?style=for-the-badge)](https://docs.yoctoproject.org/scarthgap/)

A Yocto build setup for the secure boot chain (TF-A, OP-TEE, U-Boot, Linux) of the STMicroelectronics **STM32MP215F-DK** discovery board. The build runs inside an Ubuntu 22.04 container, so it works on any Linux host with Docker or Podman.

---

## Quick start

```bash
git clone --recurse-submodules git@github.com:umerly/secure-bootchain.git
cd secure-bootchain
make build
```

`make build` builds the container image the first time, checks the host, fetches the layer submodules and runs BitBake. A first build downloads several GB of sources and can take hours. Later builds reuse the shared caches and are much faster.

The build produces a ready-to-flash `.wic.bz2` SD card image. To write it to a card, see [docs/sdcard-image](docs/sdcard-image/sdcard-image_flashing.md).

### Make targets

| Target | What it does |
|---|---|
| `make help` | List targets and current variable values |
| `make docker-image` | Build the `yocto-ubuntu22` container image |
| `make init` | Check the host (container, UID match, free disk space), update submodules, prepare `yocto/build/` |
| `make build` | Build `IMAGE` for `MACHINE` |
| `make shell` | Open a shell in the container with the BitBake environment sourced |
| `make clean-image` | Remove the build output and sstate of `IMAGE`, forcing a rebuild |
| `make clean` | Delete `yocto/build/tmp*`, keeping config, sstate and downloads |

### Variables

Set any of these on the command line, e.g. `make build IMAGE=volcano-image-dev`.

| Variable | Default | Meaning |
|---|---|---|
| `IMAGE` | `st-image-core` | Image recipe to build, e.g. `volcano-image-dev`, which is what CI builds |
| `MACHINE` | `stm32mp21-disco` | Target board |
| `DOCKER_IMAGE` | `yocto-ubuntu22` | Container image name |
| `SSTATE_DIR` | `~/yocto-cache/sstate-cache` | Shared-state cache on the host |
| `DL_DIR` | `~/yocto-cache/downloads` | Source download cache on the host |
| `BB_ARGS` | (empty) | Extra arguments for `bitbake`, e.g. `-k` |
| `MIN_FREE_GB` | `50` | Minimum free disk space `make init` requires |

---

## The Yocto image in this repo

### Release and layers

Everything is pinned to the **Scarthgap** release (Yocto 5.0, oe-core tag `yocto-5.0.17`). The upstream layers are git submodules under `yocto/sources/`, so a given commit of this repo always builds the same layer versions. The project's own layer, `meta-volcano`, lives in this repo.

| Layer | Source | Purpose |
|---|---|---|
| `openembedded-core/meta` | git.openembedded.org | Core recipes and classes |
| `bitbake` | git.openembedded.org | The build tool |
| `meta-openembedded` (`meta-oe`, `meta-python`, `meta-networking`, `meta-multimedia`, `meta-gnome`, `meta-webserver`) | git.openembedded.org | Extra packages the ST layers depend on |
| `meta-st-stm32mp` | STMicroelectronics on GitHub | BSP: machine configs, TF-A, OP-TEE, U-Boot, kernel |
| `meta-st-openstlinux` | STMicroelectronics on GitHub | The OpenSTLinux distro and the `st-image-*` recipes |
| `meta-st-stm32mp-addons` | STMicroelectronics on GitHub | Extra board support and tooling |
| [`meta-volcano`](yocto/sources/meta-volcano/README.md) | This repo | The project's own recipes and bbappends (priority 10, above the ST layers) |

Layer paths in `yocto/conf/bblayers.conf` are relative to the build directory, so they resolve both on the host and inside the container.

### Machine, distro and image

| Setting | Value | What it means |
|---|---|---|
| `MACHINE` | `stm32mp21-disco` | STM32MP21 discovery kit. The device tree is `stm32mp215f-dk`, the boot scheme is `optee` and the boot device is the SD card |
| `DISTRO` | [`volcano`](yocto/sources/meta-volcano/conf/distro/volcano.conf) | The project's own headless distro from `meta-volcano`. It is ST's OpenSTLinux base (systemd, OP-TEE, initrd) without display features: no X11, Wayland, OpenGL, Vulkan, OpenCL, KDE or boot splash screen, and without audio, GStreamer, Bluetooth or Wi-Fi. It allows GPLv3 software |
| `IMAGE` | `st-image-core` (default) | ST's minimal console image based on `core-image`, with package management (`opkg`) and a Dropbear SSH server. ST's `st-image-weston` needs Wayland, so it does not build with the `volcano` distro |
| | [`volcano-image-dev`](yocto/sources/meta-volcano/README.md#volcano-image-dev) | The project's development image: `st-image-core` plus `gdb`, `strace`, `devmem2`, `htop`, file copy tools and passwordless root login. Not for production |

### Boot chain

The machine builds the full secure boot chain from source:

```
ROM code ──▶ TF-A BL2 ──▶ FIP: OP-TEE (secure world) + U-Boot ──▶ Linux kernel ──▶ rootfs
```

| Recipe | Component |
|---|---|
| `tf-a-stm32mp` | Trusted Firmware-A, the first stage bootloader |
| `optee-os-stm32mp` | OP-TEE, the secure-world OS |
| `u-boot-stm32mp` | U-Boot, the normal-world bootloader |
| `fip-stm32mp` | Packs OP-TEE and U-Boot into the Firmware Image Package (FIP) |
| `linux-stm32mp` | The Linux kernel |
| `tf-m-stm32mp` | Trusted Firmware-M for the Cortex-M core |

The partition layout on the SD card and how each stage finds the next one are explained in [docs/sdcard-image](docs/sdcard-image/sdcard-image_flashing.md#part-2-how-it-works).

### Changes in `local.conf`

On top of the default `local.conf`, this repo sets:

| Setting | Why |
|---|---|
| `IMAGE_ROOTFS_EXTRA_SPACE = "4096"` | Adds 4 MB of free space to the root filesystem |
| `WKS_IMAGE_FSTYPES += "wic wic.bz2 wic.bmap"` and `WKS_FILE += "${OPTEE_WIC_FILE}"` | Also produces a ready-to-flash `.wic` SD card image. The `volcano` distro points `OPTEE_WIC_FILE` at [its own layout](yocto/sources/meta-volcano/README.md#sd-card-layout), which corrects the partition names in ST's example |
| `INHERIT += "rm_work"` | Deletes each recipe's work directory after it is built, to save disk space |
| `RM_WORK_EXCLUDE += "tf-a-stm32mp tf-m-stm32mp optee-os-stm32mp u-boot-stm32mp fip-stm32mp linux-stm32mp"` | Keeps the work directories of the boot chain recipes, so their sources and build output can be inspected |
| `EXTRA_IMAGE_FEATURES ?= "debug-tweaks"` | Root login without a password. For development only, not for a production image |

### Where things live

| Path | Contents |
|---|---|
| `yocto/conf/` | `local.conf` and `bblayers.conf`, tracked in git. `make init` symlinks them into `yocto/build/conf/`, so edit them here |
| `yocto/sources/` | The upstream layer submodules, and the project's own `meta-volcano` layer |
| `yocto/build/` | Build directory, not tracked in git. Safe to delete |
| `yocto/build/tmp-glibc/deploy/images/stm32mp21-disco/` | Build output: SD card images (`.wic`), bootloaders, kernel, filesystems, flash layouts |
| `~/yocto-cache/` | Download and sstate caches, shared between builds and mounted into the container |

---

## Repository layout

| Path | Contents |
|---|---|
| `Makefile` | Entry point. Each target calls the same-named command in `scripts/build.sh` |
| `scripts/build.sh` | Build logic: host checks, container setup, BitBake calls |
| `docker/` | `Dockerfile` for the Ubuntu 22.04 build container, and a Makefile to build it with the host's UID/GID |
| `yocto/` | Yocto configuration and layers (see above) |
| `.github/workflows/` | CI: Yocto build on the self-hosted runner, and lint checks |
| `docs/` | Guides (see below) |

## Documentation

| Guide | Contents |
|---|---|
| [SD card image](docs/sdcard-image/sdcard-image_flashing.md) | Creating and flashing the SD card image, the partition layout and the boot chain |
| [Host requirements](docs/local_PC_build/requirements.md) | Host packages for building without the container, and Docker setup on Fedora |
| [GitHub Actions runner](docs/github-runner/README.md) | Installing the Fedora PC as a self-hosted runner, and the CI workflows |
| [Remote development PC](docs/remote-dev-PC/README.md) | Remote desktop access to the shared Fedora build PC |

## Further reading

[![ST Wiki](https://img.shields.io/badge/ST_Wiki-STM32MPU-03234B?style=for-the-badge&logo=stmicroelectronics&logoColor=white)](https://wiki.st.com/stm32mpu)
[![meta-st-stm32mp](https://img.shields.io/badge/GitHub-meta--st--stm32mp-181717?style=for-the-badge&logo=github)](https://github.com/STMicroelectronics/meta-st-stm32mp)
[![Yocto Wiki](https://img.shields.io/badge/Yocto_Project-Wiki-0F6AB4?style=for-the-badge)](https://wiki.yoctoproject.org/wiki/Main_Page)
[![Yocto Releases](https://img.shields.io/badge/Yocto_Project-Releases-0F6AB4?style=for-the-badge)](https://wiki.yoctoproject.org/wiki/Releases)
[![Yocto Docs](https://img.shields.io/badge/Yocto_Project-Scarthgap_Docs-0F6AB4?style=for-the-badge)](https://docs.yoctoproject.org/scarthgap/)

## License

GPLv3, see [LICENSE](LICENSE).
