# Host Requirements for a Local Yocto Build

Install the following packages on the build host before running a Yocto build.

## Ubuntu / Debian

```bash
sudo apt update
sudo apt install -y \
    build-essential \
    chrpath \
    cpio \
    debianutils \
    diffstat \
    file \
    gawk \
    gcc \
    git \
    iputils-ping \
    libacl1 \
    locales \
    python3 \
    python3-git \
    python3-jinja2 \
    python3-pexpect \
    python3-pip \
    python3-subunit \
    socat \
    texinfo \
    unzip \
    wget \
    xz-utils \
    zstd
```

BitBake requires a UTF-8 locale. Generate `en_US.UTF-8`:

```bash
sudo locale-gen en_US.UTF-8
```

## Fedora

```bash
sudo dnf install -y \
    bzip2 \
    chrpath \
    cpio \
    cpp \
    diffstat \
    diffutils \
    file \
    findutils \
    gawk \
    gcc \
    gcc-c++ \
    git \
    glibc-devel \
    glibc-langpack-en \
    gzip \
    hostname \
    libacl \
    make \
    patch \
    perl \
    perl-Data-Dumper \
    perl-File-Compare \
    perl-File-Copy \
    perl-FindBin \
    perl-Text-ParseWords \
    perl-Thread-Queue \
    perl-bignum \
    perl-locale \
    python \
    python3 \
    python3-GitPython \
    python3-jinja2 \
    python3-pexpect \
    python3-pip \
    python3-websockets \
    rpcgen \
    socat \
    tar \
    texinfo \
    unzip \
    wget \
    which \
    xz \
    zstd \
    lz4c
```

### Fedora 42 and newer

Fedora 42 moved the `script` utility into a separate package. Install it as well:

```bash
sudo dnf install -y util-linux-script
```
