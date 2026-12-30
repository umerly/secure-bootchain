# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

A Yocto (Scarthgap, oe-core `yocto-5.0.17`) build setup for an ST STM32MP secure boot chain (TF-A, OP-TEE, U-Boot, FIP, Linux). Default target: `MACHINE=stm32mp21-disco`, `DISTRO=volcano` (defined in `meta-volcano`), `IMAGE=st-image-core` (CI builds `volcano-image-dev`). There is no application code or test suite here yet; the repo is build configuration plus submodule-pinned layers.

## Commands

All BitBake work runs inside the `yocto-ubuntu22` container. Docker is used if present, otherwise podman. The top-level `Makefile` is only a wrapper: each target runs the command of the same name in `scripts/build.sh`, where all the logic and variable defaults live. Make passes command-line variables to the script through the environment, so `scripts/build.sh build` with env vars set does the same thing as `make build VAR=...`. When adding a target, add a `cmd_*` function and a `case` entry in the script, its line in `usage`, and its name in `TARGETS` in the `Makefile`.

```bash
make help                      # list targets and current variable values
make docker-image              # build the container (delegates to docker/Makefile)
make init                      # host checks + submodules + build dir symlinks
make build                     # bitbake $(IMAGE) for $(MACHINE)
make build IMAGE=st-image-core BB_ARGS="-k"
make shell                     # interactive shell in container, build env sourced
make clean-image               # bitbake -c cleansstate $(IMAGE)
make clean                     # rm yocto/build/tmp* (keeps conf, sstate, downloads)
```

To work on a single recipe (e.g. one boot-chain component), use `make shell` and run bitbake directly, e.g. `bitbake -c compile u-boot-stm32mp` or `bitbake -c cleansstate tf-a-stm32mp`.

Overridable variables: `IMAGE`, `MACHINE`, `DOCKER_IMAGE`, `SSTATE_DIR`, `DL_DIR` (default `~/yocto-cache/{sstate-cache,downloads}`), `BB_ARGS`, `MIN_FREE_GB` (default 50).

## How the build is wired

- **Config lives in `yocto/conf/`, not `yocto/build/conf/`.** `make init` symlinks `yocto/build/conf/{local,bblayers}.conf` to `yocto/conf/`. Edit the files in `yocto/conf/`; `yocto/build/` is gitignored and disposable.
- **Layer paths in `bblayers.conf` are relative to `${TOPDIR}`** (`${TOPDIR}/../sources/...`), so they resolve both on the host and at `/workspace/yocto/build` in the container. Keep new layer entries in that form rather than absolute paths.
- **Upstream layers are git submodules** under `yocto/sources/` (oe-core, bitbake, meta-openembedded, meta-st-*), all on `scarthgap`. Adding one means adding a submodule and a `bblayers.conf` entry.
- **`yocto/sources/meta-volcano` is the project's own layer**, tracked directly in this repo (collection `volcano`, priority 10). Put project changes there, including `.bbappend` files for upstream recipes; never edit files inside the submodules. Don't use `bitbake-layers add-layer`: it writes an absolute path (e.g. `/workspace/...` when run in the container) into `bblayers.conf` instead of the `${TOPDIR}`-relative form.
- **Container run model** (`container_run` in `scripts/build.sh`): repo mounted at `/workspace`, sstate/downloads mounted at `/yocto-cache/*`, and `MACHINE`/`SSTATE_DIR`/`DL_DIR` passed in via `BB_ENV_PASSTHROUGH_ADDITIONS`. `local.conf` uses `?=` for `MACHINE` so the env value wins. Each target sources `oe-init-build-env build` from `yocto/` before running bitbake. `--security-opt label=disable` is needed for SELinux hosts (Fedora).
- **UID matching:** the image is built with the host's UID/GID (`docker/Makefile` passes `--build-arg USER_ID/GROUP_ID`). `make init` fails if the container UID differs from the host UID; fix by rebuilding with `make docker-image`.
- **`rm_work` is enabled**, but `RM_WORK_EXCLUDE` keeps work dirs for the boot-chain recipes (`tf-a-stm32mp`, `tf-m-stm32mp`, `optee-os-stm32mp`, `u-boot-stm32mp`, `fip-stm32mp`, `linux-stm32mp`) for inspection. Add any new recipe you need to debug to that list.
- Images are produced as `wic`/`wic.bz2`/`wic.bmap` using the layout named by `${OPTEE_WIC_FILE}`. For `stm32mp21-disco`, `volcano.conf` overrides it with `meta-volcano/wic/sdcard-stm32mp215f-dk-volcano.wks.in`, because ST's example for this board names the first partitions `fsbl1`/`fsbl2` instead of the STM32MP2 names `fsbla1`/`fsbla2`. Keep the partition names and fixed GUIDs in that file: the boot stages look partitions up by them.

## CI

- `.github/workflows/build.yml` runs `make build` on a self-hosted runner on the Fedora PC (`runs-on: [self-hosted, linux, yocto]`, user `gh-runner`), configured only through its `env` block. It builds `volcano-image-dev` for every trigger, including releases. Setup and operation are in `docs/github-runner/README.md`.
- The repo is public. Keep the job-level `if` that skips fork pull requests, and never move fork-triggered work onto the self-hosted runner.
- Keep `clean: false` on checkout: the default runs `git clean -ffdx`, which deletes the gitignored `yocto/build/` and makes every build start over.
- CI uses `DOCKER_IMAGE=yocto-ubuntu22-ci` and caches in `/srv/yocto-cache`, separate from the developers' `yocto-ubuntu22` image and `~/yocto-cache`. Container images are shared by all host users and each image has its builder's UID built in, and BitBake writes caches with umask 022, so sharing either one breaks the other user's builds.
- `.github/workflows/lint.yml` runs ShellCheck and Hadolint on GitHub-hosted runners. Lint workflows locally with `actionlint`; custom runner labels are declared in `.github/actionlint.yaml`.

## Host notes

- `docs/local_PC_build/requirements.md` lists host packages for building without the container (Ubuntu and Fedora). Per that doc, Yocto 5.0.17 is not supported on hosts newer than Fedora 41, which is the reason the container exists.
- `docs/remote-dev-PC/README.md` covers Tailscale + RDP access to the shared Fedora build PC; it is not related to the build itself.
