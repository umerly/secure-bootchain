# Creating and Flashing an SD Card Image

This guide explains how to turn the output of `make build` into a raw SD card image for the STM32MP215F-DK board, how to write it to a card, and what each step of ST's script actually does. The example uses the `volcano-image-dev` image with the OP-TEE boot chain.

There are two ways to get an SD card image:

- **The `.wic` image**, which `make build` produces directly. See [Flash the wic image](#flash-the-wic-image).
- **The `.raw` image**, generated from the flash layout with ST's script. The rest of this guide covers this one.

If you just want a bootable card from the flash layout, follow [Part 1: Quick steps](#part-1-quick-steps). To understand the layout, the boot chain and the script output, read [Part 2: How it works](#part-2-how-it-works).

---

## Flash the wic image

The layout comes from [`meta-volcano`](../../yocto/sources/meta-volcano/README.md#sd-card-layout). It has the same partitions, in the same order, as the table in [Part 2](#the-resulting-partitions-and-the-boot-chain), but `fip-b` holds a copy of the FIP instead of being empty, and the filesystem partitions have different sizes.

1. Build the image. The default is the development image, `volcano-image-dev`:

   ```bash
   make build
   ```

2. Check the partition names. The first two must be `fsbla1` and `fsbla2`:

   ```bash
   cd yocto/build/tmp-glibc/deploy/images/stm32mp21-disco
   sfdisk -d volcano-image-dev-volcano-stm32mp21-disco.rootfs.wic
   ```

3. [Find your SD card device](#step-4-find-your-sd-card-device), unmount it, and write the image with `bmaptool` (`sudo dnf install bmap-tools`). This overwrites the card:

   ```bash
   sudo umount /dev/mmcblk0p* 2>/dev/null
   sudo bmaptool copy volcano-image-dev-volcano-stm32mp21-disco.rootfs.wic.bz2 /dev/mmcblk0
   ```

4. Continue with [Step 6](#step-6-verify-the-card) and [Step 7](#step-7-boot-the-board).

> Images built with ST's example layout (`fsbl1`/`fsbl2`) are not expected to boot on this board. Rebuild them.

---

## Part 1: Quick steps

### Step 1: Install the host tools

The script runs on the host, not inside the build container. It needs `sgdisk`, which is in the `gdisk` package:

```bash
sudo dnf install -y gdisk      # Fedora
sudo apt install -y gdisk      # Ubuntu / Debian
```

### Step 2: Build the image

From the repository root:

```bash
make build
```

All build output lands in the deploy directory:

```
yocto/build/tmp-glibc/deploy/images/stm32mp21-disco/
```

> `make clean` deletes `yocto/build/tmp*`, which includes this directory and any `.raw` image you generated in it. Copy the image somewhere else if you want to keep it.

### Step 3: Generate the raw image

Run the script from the deploy directory, passing it the flash layout file:

```bash
cd yocto/build/tmp-glibc/deploy/images/stm32mp21-disco
./scripts/create_sdcard_from_flashlayout.sh \
    flashlayout_volcano-image-dev/optee/FlashLayout_sdcard_stm32mp215f-dk-optee.tsv
```

The result is written two directories above the `.tsv`, which is the deploy directory itself:

```
FlashLayout_sdcard_stm32mp215f-dk-optee.raw
```

Useful options:

| Option / variable | Effect |
|---|---|
| `DEBUG=1` | Print every command the script runs and the values it computes. The walkthrough in Part 2 uses this output |
| `SDCARD_SIZE=<MB>` | Size of the raw image in MB. The default is `4915` (about 4.8 GiB), which fits on any card of 8 GB or more |
| `DEVICE=sdb` | Only changes the device name in the `dd` command the script prints at the end. Default is `mmcblk0` |
| `--compress` | Compress the generated raw image |
| `--force-rootfs` | Use the script's predefined rootfs partition size |
| `-h` | Show the script's help |

### Step 4: Find your SD card device

Insert the card and list block devices:

```bash
lsblk -o NAME,SIZE,TYPE,MOUNTPOINTS,MODEL
```

A built-in card slot usually appears as `/dev/mmcblk0`. A USB card reader appears as `/dev/sdX` (`sdb`, `sdc`, ...). Compare the size with your card and check it again before the next step.

> `dd` overwrites the target device without asking. Writing to the wrong device, for example your system disk, destroys its data. Check the device name twice.

### Step 5: Unmount and write the image

Unmount every partition of the card, then write the image. Replace `mmcblk0` with your device:

```bash
sudo umount /dev/mmcblk0p* 2>/dev/null
sudo dd if=FlashLayout_sdcard_stm32mp215f-dk-optee.raw of=/dev/mmcblk0 \
    bs=8M conv=fdatasync status=progress
```

### Step 6: Verify the card

```bash
sudo sgdisk /dev/mmcblk0 -p     # print the partition table
sudo sgdisk /dev/mmcblk0 -v     # verify it
```

The image is about 4.8 GiB, so on a larger card the backup GPT (stored at the end of the disk) is not at the real end. If `-v` reports a problem, move the backup GPT to the end of the card:

```bash
sudo sgdisk /dev/mmcblk0 -e
```

### Step 7: Boot the board

Put the card in the board, set the boot switches to SD card boot (see the board's user manual), and power it on. To look at the boot partition from the host, you can mount it by label:

```bash
udisksctl mount -b /dev/disk/by-partlabel/bootfs
```

---

## Part 2: How it works

### The flash layout file

A flash layout (`.tsv`) file describes every partition on the boot device: its name, its offset, and which file goes into it. The build generates one per boot device and boot scheme under `flashlayout_<image>/`:

| Folder | Meaning |
|---|---|
| `optee/` | Boot chain with OP-TEE as the secure OS. Used in this guide |
| `extensible/` | Same chain, but without `userfs`, so the rootfs is the last partition and can be grown to fill the card |
| `deleteall/` | Erases the whole device. Used with STM32CubeProgrammer, not for SD cards |

This is the layout used here:

```
#Opt  Id    Name        Type       IP    Offset       Binary
-     0x01  fsbl-boot   Binary     none  0x0          arm-trusted-firmware/tf-a-...-programmer-usb.stm32
-     0x02  fip-ddr     FIP        none  0x0          fip/fip-...-ddr-optee-programmer-usb.bin
-     0x03  fip-boot    FIP        none  0x0          fip/fip-...-optee-programmer-usb.bin
P     0x04  fsbla1      Binary     mmc0  0x00004400   arm-trusted-firmware/tf-a-stm32mp215f-dk-optee-sdcard.stm32
P     0x05  fsbla2      Binary     mmc0  0x00044400   arm-trusted-firmware/tf-a-stm32mp215f-dk-optee-sdcard.stm32
PD    0x06  metadata1   FWU_MDATA  mmc0  0x00084400   arm-trusted-firmware/metadata.bin
PD    0x07  metadata2   FWU_MDATA  mmc0  0x000C4400   arm-trusted-firmware/metadata.bin
P     0x08  fip-a       FIP        mmc0  0x00104400   fip/fip-stm32mp215f-dk-optee-sdcard.bin
PED   0x09  fip-b       FIP        mmc0  0x00504400   none
PED   0x0A  u-boot-env  ENV        mmc0  0x00904400   none
P     0x10  bootfs      System     mmc0  0x00984400   volcano-image-dev-...-bootfs.ext4
P     0x11  vendorfs    FileSystem mmc0  0x04984400   volcano-image-dev-...-vendorfs.ext4
P     0x12  rootfs      FileSystem mmc0  0x14384400   volcano-image-dev-...-rootfs.ext4
P     0x13  userfs      FileSystem mmc0  0x114384400  volcano-image-dev-...-userfs.ext4
```

The columns:

- **Opt** says what to do with the entry. The letters can be combined:
  - `-`: a boot stage loaded over USB by STM32CubeProgrammer. It is not stored on the card, so the SD card script skips these three lines. That is why the debug output says 15 lines but only 11 partitions are created.
  - `P`: program, meaning create the partition and write the binary into it.
  - `E`: erase, meaning the partition is created but left empty.
  - `D`: delete the old contents first (relevant when flashing with STM32CubeProgrammer).
- **Id**: the partition ID STM32CubeProgrammer uses. The SD card script ignores it.
- **Name**: the GPT partition name. The boot stages find their partitions by these names, so do not rename them.
- **Type**: what the partition holds (TF-A binary, FIP, FWU metadata, U-Boot environment, filesystem).
- **IP**: the target device. `mmc0` is the SD card.
- **Offset**: where the partition starts on the card, in bytes. The script computes each partition's size as the gap to the next offset.
- **Binary**: the file to write, relative to the deploy directory. `none` means the partition stays empty.

### The resulting partitions and the boot chain

The table from the script's `sgdisk -p` output, with the role of each partition:

| # | Name | Size | Contents | Role in the boot chain |
|---|---|---|---|---|
| 1 | `fsbla1` | 256 KiB | TF-A BL2 (`.stm32`) | First stage bootloader, loaded by the chip's ROM code |
| 2 | `fsbla2` | 256 KiB | TF-A BL2, same file | Backup copy, used if `fsbla1` fails |
| 3 | `metadata1` | 256 KiB | FWU metadata | Records which FIP bank (A or B) is active |
| 4 | `metadata2` | 256 KiB | FWU metadata | Backup copy of the metadata |
| 5 | `fip-a` | 4 MiB | FIP | Firmware package: OP-TEE, U-Boot, their device trees |
| 6 | `fip-b` | 4 MiB | empty | Second bank, filled by a firmware update |
| 7 | `u-boot-env` | 512 KiB | empty | U-Boot saves its environment here (`saveenv`) |
| 8 | `bootfs` | 64 MiB | ext4 | Linux kernel, device tree, `extlinux.conf` |
| 9 | `vendorfs` | 250 MiB | ext4 | Vendor files such as GPU libraries, mounted at `/vendor` |
| 10 | `rootfs` | 4 GiB | ext4 | Linux root filesystem |
| 11 | `userfs` | 495.5 MiB | ext4 | User data, mounted at `/usr/local`. Uses the rest of the image |

The board boots through these partitions in order:

```
ROM code ──▶ TF-A BL2 (fsbla1/2) ──▶ FWU metadata ──▶ FIP (fip-a or fip-b) ──▶ OP-TEE ──▶ U-Boot ──▶ Linux kernel (bootfs) ──▶ rootfs
```

1. The ROM code inside the chip reads the GPT and loads TF-A BL2 from `fsbla1`, falling back to `fsbla2`.
2. TF-A BL2 sets up DDR, reads the FWU metadata to find out which bank is active, and loads the FIP from `fip-a` or `fip-b`.
3. The FIP contains OP-TEE (the secure-world OS) and U-Boot (the normal-world bootloader). TF-A starts OP-TEE, then hands over to U-Boot.
4. U-Boot finds `bootfs` by its "legacy BIOS bootable" flag, reads `extlinux.conf`, and starts the kernel.
5. The kernel mounts the root filesystem by its fixed partition UUID (see below).

Two copies of the metadata and two FIP banks make A/B firmware updates possible. An update writes the new FIP into the inactive bank and switches the metadata, so a failed update can fall back to the old bank. A fresh card only fills `fip-a`.

### What the script does, step by step

Each step below matches a block of the `DEBUG=1` output.

**1. Reads the layout.** `Number of line: 15` and the `READ:` lines. Only the 11 lines with `P`, `E` or `D` are kept.

**2. Creates an empty file of the full card size.**

```
dd if=/dev/zero of='...raw' bs=1024 count=0 seek=4915K
```

`count=0 seek=4915K` writes no data. It only sets the file size, so the file is sparse and takes almost no disk space until it is filled. `0 bytes copied` is therefore expected.

**3. Writes an empty GPT.**

```
sgdisk -og -a 1 '...raw'
```

`-o` clears any existing table, `-g` makes it GPT, `-a 1` turns off alignment so partitions start at the exact offsets from the `.tsv`.

**4. Creates each partition.** For each line, the script prints the offset, the image size, the partition size and the free space left, then runs a command like:

```
sgdisk -a 1 -n 5:2082:10273 -c 5:fip-a -t 5:19d5df83-... -u 5:4fd84c93-... '...raw'
```

- `-n 5:2082:10273`: partition 5 from sector 2082 to sector 10273. Sector = byte offset / 512, so `0x00104400` = 1065984 bytes = sector 2082.
- `-c 5:fip-a`: the partition name.
- `-t`: the partition type, as an `sgdisk` code (`8300` Linux filesystem, `8301` Linux reserved) or a full type GUID. FIP, FWU metadata and U-Boot environment have their own type GUIDs, which is how TF-A and U-Boot recognise them.
- `-u`: a fixed unique GUID. It is set on the metadata, FIP and rootfs partitions so the boot stages can find them by UUID. The rootfs always gets `e91c4e10-16e6-4c0e-bd0e-77becf4a3582`, which is what the kernel command line points to (`root=PARTUUID=...`).
- `-A 8:set:2`: sets attribute bit 2 ("legacy BIOS bootable") on `bootfs`. This is how U-Boot finds the partition to boot from.
- For `userfs`, the end sector is left empty (`-n 11:9051170:`), so it takes all the remaining space.

The first partition starts at `0x4400` (sector 34) because sectors 0 to 33 hold the protective MBR, the GPT header and the partition entries.

**5. Prints the table.** `sgdisk -p`, then `sgdisk -i` for the partitions that got a fixed GUID. `sgdisk` shows `FFFF` and `(Unknown)` for type GUIDs it has no name for. That is expected, not an error.

**6. Writes the binaries.** For every `P` partition:

```
dd if=.../fip/fip-...-sdcard.bin of='...raw' conv=fdatasync,notrunc seek=1 bs=1065984
```

This writes the file at the partition's offset in one step. With `bs` set to the offset and `seek=1`, `dd` skips exactly one block, which is the offset in bytes. `notrunc` keeps the rest of the image intact. `fip-b` and `u-boot-env` have the binary `none`, so nothing is written to them.

**7. Prints the flashing instructions.** These are the same commands as Steps 5 and 6 in Part 1.

### Messages you can ignore

- `Warning: The kernel is still using the old partition table ... run partprobe(8) or kpartx(8)`: `sgdisk` prints this after every change. It is only relevant for real disks. Here it is editing a file, so the kernel is not involved.
- `0+1 records in / 0+1 records out`: the file was smaller than one `dd` block, so `dd` wrote a partial block. This is normal with the offset trick described above.
- `DUMP Process for  partition` with an empty name, and the empty `DUMP` at the end: the script reaching the end of its partition list.

### Messages that mean a problem

- `[UNFILLED] ... (not present)` together with `THE FILE ... ARE NOT PRESENT`: a binary named in the `.tsv` is missing from the deploy directory, usually because the build failed or was cleaned. The card will probably not boot. Rebuild with `make build`.
- `[ERROR]: The rootfs and/or other partitions doesn't enter on a SDCARD size of ... MB`: the images do not fit in `SDCARD_SIZE`. Increase it, or leave it at the default.

### Checking the generated image without a card

You can inspect the raw file directly:

```bash
sgdisk -p FlashLayout_sdcard_stm32mp215f-dk-optee.raw
```

To look inside a filesystem partition, attach the file as a loop device with its partitions:

```bash
sudo losetup -fP --show FlashLayout_sdcard_stm32mp215f-dk-optee.raw   # prints e.g. /dev/loop0
sudo mount -o ro /dev/loop0p8 /mnt                                     # bootfs
ls /mnt
sudo umount /mnt && sudo losetup -d /dev/loop0
```
