# GitHub Actions Self-Hosted Runner on the Fedora PC

This document describes how CI works for this repository: the Yocto image is built on a self-hosted GitHub Actions runner, a build PC run by the maintainers.

- [Security and contributions](#security-and-contributions) is for everyone, including contributors opening pull requests from forks.
- [Part 1](#part-1-install-the-runner) is the one-time setup of the runner, done by a maintainer with administrator access to the build PC and the repository.
- [Part 2](#part-2-the-workflows) explains the workflows and how to flash a downloaded image.
- [Part 3](#part-3-operation) covers operation and troubleshooting of the runner.

---

## Why a self-hosted runner

GitHub's hosted runners have about 14 GB of free disk, a 6-hour job limit and no build cache that survives between runs. A Yocto build needs more than 50 GB and can take hours from scratch. The Fedora PC has the disk space, keeps the download and sstate caches between runs, and already runs the build container.

```
push / PR / tag / manual run
        │
        ▼
GitHub Actions ──▶ runner service on the Fedora PC (user gh-runner)
                         │
                         ├─ checkout repo + submodules (build dir kept between runs)
                         ├─ make build  (container yocto-ubuntu22-ci, caches in /srv/yocto-cache)
                         └─ upload .wic.bz2 + .wic.bmap ──▶ run artifact / GitHub Release
```

---

## Security and contributions

This repository is public, but its Yocto build runs on a machine owned by the maintainers, not on GitHub's servers. Code that runs in a workflow on that machine runs with access to Docker on it. For that reason, code from outside contributors never runs on the build machine without a maintainer reviewing it first.

### If you open a pull request from a fork

- **Workflows wait for approval.** The repository requires a maintainer's approval before any workflow runs for a pull request from an external contributor. Your pull request shows the checks as waiting until a maintainer approves them.
- **Only the lint checks run.** After approval, ShellCheck and Hadolint run on GitHub's hosted runners. The Yocto build job is skipped for pull requests from forks.
- **The full build runs after review.** Once your change has been reviewed, a maintainer builds it, either by pushing it to a branch in this repository or after merging it into `main`.
- **Changes under `.github/` get extra scrutiny.** Pull requests that change workflow files are reviewed line by line before any approval, because a workflow change in a pull request takes effect in that pull request's own runs.

### How the build machine is protected

- **Approval required.** Workflow runs for pull requests from external contributors run only after a maintainer approves them in the GitHub interface (repository setting, see [Step 1](#step-1-require-approval-for-fork-pull-requests)).
- **Fork pull requests skip the build job.** The build job has a condition that skips pull requests whose branch is not in this repository. A fork can edit that condition in its own pull request, so it is a second layer, not the main protection.
- **No secrets.** The workflows use no repository secrets. The build job's `GITHUB_TOKEN` can only read the repository (`permissions: contents: read`). Only the release job, which runs for version tags pushed by maintainers, can write.
- **Dedicated account.** The runner runs jobs as a separate `gh-runner` user with no access to maintainers' home directories, SSH keys or Git credentials.

### If you fork this repository

The build job asks for a runner with the label `yocto`, which only exists in this repository. In your fork, that job waits in the queue and eventually fails unless you set up your own runner with Part 1, or disable the **Yocto build** workflow in your fork's **Actions** tab. The lint workflow works in forks without changes.

---

## Part 1: Install the runner

Done once by a maintainer. Step 1 is done on github.com, the rest on the build PC as a user with `sudo`.

### Step 1: Require approval for fork pull requests

Do this before registering the runner:

1. In the repository, go to **Settings → Actions → General → Approval for running fork pull request workflows from contributors**.
2. Select **Require approval for all external contributors** and save.

When a fork pull request's workflows are waiting, read every change under `.github/` and every script the workflows run before clicking **Approve and run**.

### Step 2: Install host packages

```bash
sudo dnf install -y gdisk git
```

Docker must already be installed and running (see [Host requirements](../local_PC_build/requirements.md#docker-config-for-fedora)).

### Step 3: Create the gh-runner user

```bash
sudo useradd --create-home gh-runner
sudo usermod -aG docker gh-runner
```

Membership in the `docker` group gives full control of Docker, which is equivalent to root on this machine. Use this account only for the runner.

### Step 4: Create the runner's build cache

The build PC has two kinds of accounts that run Yocto builds:

| Account | Used by | Cache |
|---|---|---|
| A person's own login, e.g. `umerfarooq` | A maintainer running `make build` by hand | `~/yocto-cache` in that person's home directory |
| `gh-runner` | GitHub Actions, automatically | `/srv/yocto-cache` |

Each account needs its own cache. BitBake creates every cache file and folder writable only by its owner (umask `022`), for example:

```
drwxr-xr-x. umerfarooq umerfarooq  /home/umerfarooq/yocto-cache/downloads
```

If `gh-runner` used that folder, it could read it but not add new downloads, and the CI build would fail with `Permission denied`. The same happens the other way round. Changing the permissions once does not help, because BitBake keeps creating new files with owner-only write access.

To avoid a first CI build that downloads and builds everything from scratch, copy an existing personal cache once (about 12 GB, optional). After that the two caches are independent:

```bash
sudo mkdir -p /srv/yocto-cache
sudo cp -a ~/yocto-cache/downloads ~/yocto-cache/sstate-cache /srv/yocto-cache/   # optional seed
sudo mkdir -p /srv/yocto-cache/downloads /srv/yocto-cache/sstate-cache
sudo chown -R gh-runner:gh-runner /srv/yocto-cache
```

### Step 5: Download the runner

The runner is a program GitHub publishes at [github.com/actions/runner](https://github.com/actions/runner/releases). Create the install directory, switch to the runner user, then download, verify and unpack it:

```bash
sudo mkdir -p /opt/actions-runner
sudo chown gh-runner:gh-runner /opt/actions-runner
sudo -iu gh-runner
cd /opt/actions-runner

# download the runner (~200 MB)
curl -o actions-runner-linux-x64-2.339.1.tar.gz -L \
    https://github.com/actions/runner/releases/download/v2.339.1/actions-runner-linux-x64-2.339.1.tar.gz

# verify the download: must print "actions-runner-linux-x64-2.339.1.tar.gz: OK"
echo "54f810059f43463d2caf9d57fec2fc04fab8f57fd207c6d77be57ff7f07ba11f  actions-runner-linux-x64-2.339.1.tar.gz" | sha256sum -c

# unpack
tar xzf actions-runner-linux-x64-2.339.1.tar.gz
```

If the checksum check does not print `OK`, delete the file and download it again. After unpacking, `ls` shows `config.sh`, `run.sh`, `svc.sh` and a `bin/` folder.

Version 2.339.1 was current when this guide was written. Any newer version works the same way, and the runner updates itself after installation anyway. The download commands and checksum for the current version are also shown on the registration page in the next step.

The runner goes in `/opt` rather than a home directory because SELinux, which is in Enforcing mode on this PC, blocks systemd from starting programs stored in home directories.

### Step 6: Register the runner

Registering needs a one-time token from the repository's settings. It is valid for one hour and is different each time the page is opened. Only repository administrators can open the page:

**https://github.com/umerly/secure-bootchain/settings/actions/runners/new?arch=x64&os=linux**

(or **Settings → Actions → Runners → New self-hosted runner**, then **Linux** and **x64**). The token is in the **Configure** section, in the line `./config.sh --url ... --token <TOKEN>`.

Still as `gh-runner` in `/opt/actions-runner`, run the configure command with that token:

```bash
./config.sh \
    --url https://github.com/umerly/secure-bootchain \
    --token <TOKEN> \
    --name fedora-yocto \
    --labels yocto \
    --work _work \
    --unattended
exit
```

The `yocto` label is what the build workflow asks for (`runs-on: [self-hosted, linux, yocto]`). `self-hosted`, `linux` and `x64` are added automatically.

### Step 7: Install the runner dependencies

Back as the administrator account (after the `exit` above):

```bash
cd /opt/actions-runner
sudo ./bin/installdependencies.sh
```

This installs the libraries the runner needs (it is a .NET program).

### Step 8: Run it as a service

```bash
cd /opt/actions-runner
sudo ./svc.sh install gh-runner
sudo ./svc.sh start
sudo ./svc.sh status
```

The service starts on boot and runs jobs as `gh-runner`. On GitHub, **Settings → Actions → Runners** should now show `fedora-yocto` as **Idle**.

### Step 9: Run a first build

Go to **Actions → Yocto build → Run workflow** and start it on `main`.

The first run takes longer than later ones because it builds the `yocto-ubuntu22-ci` container image for `gh-runner`. It is separate from the `yocto-ubuntu22` image used for manual builds because container images are shared by all users on the host, and each image has the user ID of the account that built it built in.

---

## Part 2: The workflows

### Yocto build (`.github/workflows/build.yml`)

Runs on the Fedora PC.

| Trigger | What happens |
|---|---|
| Push to `main` | Build and upload the image as a run artifact |
| Pull request to `main` from a branch in this repo | Same, as a check on the pull request |
| Pull request from a fork | Build job skipped |
| Push of a tag `v*` (e.g. `v0.1.0`) | Build, then create a GitHub Release with the image attached |
| **Run workflow** button | Build any branch. The image choice currently has one entry, `volcano-image-dev` |

Things to know:

- **Image.** Every trigger builds [`volcano-image-dev`](../../yocto/sources/meta-volcano/README.md#volcano-image-dev), including release tags. It is a development image with passwordless root login, so releases are not suitable for production. A local `make build` without `IMAGE` builds `st-image-core` instead.
- **One build at a time.** All runs share the concurrency group `yocto-build`. A new run waits for the current one to finish; it does not cancel it.
- **Incremental builds.** The checkout step uses `clean: false`, so `yocto/build/` stays in the runner's workspace between runs. With the default `clean: true`, checkout runs `git clean -ffdx`, which deletes the whole build directory, including gitignored files.
- **Timeout.** Jobs are stopped after 24 hours.
- **Outputs.** Each run uploads the compressed SD card image (`.wic.bz2`) and its block map (`.wic.bmap`) as an artifact named `<image>-<machine>-<commit>`, kept for 14 days. Download it from the run's summary page.
- **Same settings as local builds.** The workflow runs `make build` with `IMAGE`, `MACHINE`, `DOCKER_IMAGE`, `SSTATE_DIR` and `DL_DIR` set in its `env` block, exactly like `make build VAR=value` locally.

### Lint (`.github/workflows/lint.yml`)

Runs on GitHub's hosted runners, so it is safe for pull requests from forks and does not use the Fedora PC.

- **ShellCheck** on `scripts/*.sh`.
- **Hadolint** on `docker/Dockerfile`. It fails on errors only. Pinning apt package versions (`DL3008`) is ignored on purpose.

### Flashing a downloaded image

The artifact contains the `.wic.bz2` and `.wic.bmap` files. With `bmaptool` (`sudo dnf install bmap-tools`), which writes only the used blocks and checks them:

```bash
sudo bmaptool copy volcano-image-dev-volcano-stm32mp21-disco.rootfs.wic.bz2 /dev/mmcblk0
```

Without `bmaptool`:

```bash
bzcat volcano-image-dev-volcano-stm32mp21-disco.rootfs.wic.bz2 | \
    sudo dd of=/dev/mmcblk0 bs=8M conv=fdatasync status=progress
```

Check the device name first, as described in the [SD card guide](../sdcard-image/sdcard-image_flashing.md#step-4-find-your-sd-card-device).

---

## Part 3: Operation

### Service commands

```bash
cd /opt/actions-runner
sudo ./svc.sh status
sudo ./svc.sh stop
sudo ./svc.sh start
journalctl -u 'actions.runner.*' -f        # follow the runner log
```

### Things to keep in mind

- **The PC must be on.** If the runner is offline, jobs wait in the queue and fail after 24 hours.
- **Builds use the whole machine.** BitBake uses all 8 cores and most of the RAM, so remote desktop sessions are slow while a build runs.
- **Disk usage grows.** Each build leaves a timestamped copy of its images in the deploy directory, and the caches grow over time. Check with `sudo du -sh /opt/actions-runner/_work /srv/yocto-cache`. To reset the build directory, run `rm -rf /opt/actions-runner/_work/secure-bootchain/secure-bootchain/yocto/build/tmp*` as `gh-runner`, or delete old files from `deploy/images/`.
- **Runner updates.** The runner updates itself when GitHub releases a new version.

### Troubleshooting

| Problem | Cause and fix |
|---|---|
| Job stays at "Waiting for a runner to pick up this job" | Runner offline or busy. Check `sudo ./svc.sh status` and the runner list on GitHub. Also check that `runs-on` labels match the runner's labels |
| Service fails to start, `Permission denied` in `journalctl` | SELinux. Make sure the runner is in `/opt/actions-runner`, not a home directory, then run `sudo restorecon -R /opt/actions-runner` |
| `docker: permission denied while trying to connect to the Docker daemon socket` | `gh-runner` is not in the `docker` group, or the service started before it was added. Run `sudo usermod -aG docker gh-runner`, then `sudo ./svc.sh stop && sudo ./svc.sh start` |
| `ERROR: container UID ... != host UID ...` | The `yocto-ubuntu22-ci` image was built by another user. Remove it with `docker rmi yocto-ubuntu22-ci`; the next run rebuilds it |
| `ERROR: only ...G free` | Less than 50 GB free on the disk. Free space as described above |
| Fork pull request ran on the runner | Check the approval setting from [Step 1](#step-1-require-approval-for-fork-pull-requests) |

### Removing the runner

```bash
cd /opt/actions-runner
sudo ./svc.sh stop
sudo ./svc.sh uninstall
sudo -u gh-runner ./config.sh remove --token <TOKEN>
```

Get the removal token from **Settings → Actions → Runners → fedora-yocto → Remove**.
