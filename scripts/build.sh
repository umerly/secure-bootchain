#!/bin/bash
# Build Yocto images inside the yocto-ubuntu22 container.
# Normally run through the top-level Makefile (make <target> VAR=value), but it
# can be called directly too: IMAGE=st-image-core scripts/build.sh build

set -euo pipefail

IMAGE="${IMAGE:-volcano-image-dev}"
MACHINE="${MACHINE:-stm32mp21-disco}"
DOCKER_IMAGE="${DOCKER_IMAGE:-yocto-ubuntu22}"
SSTATE_DIR="${SSTATE_DIR:-$HOME/yocto-cache/sstate-cache}"
DL_DIR="${DL_DIR:-$HOME/yocto-cache/downloads}"
BB_ARGS="${BB_ARGS:-}"
MIN_FREE_GB="${MIN_FREE_GB:-50}"

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
YOCTO_DIR="$REPO_DIR/yocto"
BUILD_DIR="$YOCTO_DIR/build"

BB_ENV="source sources/openembedded-core/oe-init-build-env build >/dev/null"

# Check if docker is available, otherwise use podman
if command -v docker >/dev/null 2>&1; then
    CONTAINER_CMD=docker
else
    CONTAINER_CMD=podman
fi

die() {
    echo "ERROR: $*" >&2
    exit 1
}

usage() {
    cat <<EOF
Usage: make <target> [VARIABLE=value ...]
       scripts/build.sh <target>   (variables taken from the environment)

Targets:
  help           Show this help
  docker-image   Build the container image
  init           Check the host and prepare the build directory
  build          Build IMAGE for MACHINE
  shell          Open a shell in the container with the build env sourced
  clean-image    Remove IMAGE build output and its sstate (forces a rebuild)
  clean          Remove yocto/build/tmp* (keeps conf, sstate and downloads)

Variables:
  IMAGE          $IMAGE
  MACHINE        $MACHINE
  DOCKER_IMAGE   $DOCKER_IMAGE
  SSTATE_DIR     $SSTATE_DIR
  DL_DIR         $DL_DIR
  BB_ARGS        $BB_ARGS
  MIN_FREE_GB    $MIN_FREE_GB
EOF
}

# Container hostname: MAC of the host's default-route interface (aa-bb-cc-dd-ee-ff)
container_hostname() {
    local dev
    dev=$(ip route show default 2>/dev/null | awk '{print $5; exit}') || true
    if [ -n "$dev" ] && [ -r "/sys/class/net/$dev/address" ]; then
        tr ':' '-' < "/sys/class/net/$dev/address"
    else
        echo yocto-build
    fi
}

# Run a command in the container. Allocate a TTY only when one is attached,
# so the same targets run in CI.
container_run() {
    local tty=()
    [ -t 0 ] && tty=(-it)
    "$CONTAINER_CMD" run --rm "${tty[@]}" \
        --hostname "$(container_hostname)" \
        --security-opt label=disable \
        -v "$REPO_DIR:/workspace" \
        -v "$SSTATE_DIR:/yocto-cache/sstate" \
        -v "$DL_DIR:/yocto-cache/downloads" \
        -e MACHINE="$MACHINE" \
        -e SSTATE_DIR=/yocto-cache/sstate \
        -e DL_DIR=/yocto-cache/downloads \
        -e BB_ENV_PASSTHROUGH_ADDITIONS="MACHINE SSTATE_DIR DL_DIR" \
        -w /workspace/yocto \
        "$DOCKER_IMAGE" \
        "$@"
}

cmd_docker_image() {
    make -C "$REPO_DIR/docker" docker IMAGE_NAME="$DOCKER_IMAGE"
}

cmd_init() {
    command -v "$CONTAINER_CMD" >/dev/null || die "docker/podman not found"

    "$CONTAINER_CMD" image inspect "$DOCKER_IMAGE" >/dev/null 2>&1 || cmd_docker_image

    local img_uid
    img_uid=$("$CONTAINER_CMD" run --rm "$DOCKER_IMAGE" id -u)
    if [ "$img_uid" != "$(id -u)" ]; then
        die "container UID $img_uid != host UID $(id -u), run 'make docker-image'"
    fi

    local free_gb
    free_gb=$(df -BG --output=avail "$YOCTO_DIR" | tail -1 | tr -dc '0-9')
    if [ "$free_gb" -lt "$MIN_FREE_GB" ]; then
        die "only ${free_gb}G free in $YOCTO_DIR, need ${MIN_FREE_GB}G (override with MIN_FREE_GB=)"
    fi

    git -C "$REPO_DIR" submodule update --init --recursive
    mkdir -p "$SSTATE_DIR" "$DL_DIR" "$BUILD_DIR/conf"
    ln -sfn ../../conf/local.conf "$BUILD_DIR/conf/local.conf"
    ln -sfn ../../conf/bblayers.conf "$BUILD_DIR/conf/bblayers.conf"
}

cmd_build() {
    cmd_init
    container_run bash -c "$BB_ENV && bitbake $BB_ARGS $IMAGE"
}

cmd_shell() {
    [ -t 0 ] || die "'make shell' needs an interactive terminal"
    cmd_init
    container_run bash -c "$BB_ENV && exec bash"
}

cmd_clean_image() {
    cmd_init
    container_run bash -c "$BB_ENV && bitbake -c cleansstate $BB_ARGS $IMAGE"
}

cmd_clean() {
    rm -rf "$BUILD_DIR"/tmp*
}

case "${1:-help}" in
    help)         usage ;;
    docker-image) cmd_docker_image ;;
    init)         cmd_init ;;
    build)        cmd_build ;;
    shell)        cmd_shell ;;
    clean-image)  cmd_clean_image ;;
    clean)        cmd_clean ;;
    *)            usage >&2; exit 1 ;;
esac
