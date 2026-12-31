# Architecture

Eclipse Linux builds a live hybrid ISO (BIOS + UEFI) and a TUI installer on
top of a Void Linux musl rootfs. dynamod is PID 1 in the live initramfs, in the
live system, and on installed systems; niri provides the Wayland desktop.
`ROADMAP.md` records known gaps and planned milestones; this document describes
what the tree does today.

## Repository components


| Path | Role |
|------|------|
| `Makefile` | Main entrypoints: `dynamod-fetch`, `dynamod`, `installer`, `rootfs`, `iso`, QEMU targets |
| `VERSION` | Single source for the Eclipse version string |
| `.dynamod-rev` | Pinned dynamod commit consumed by Make, scripts, Docker, and CI |
| `.neomake-rev` | Pinned neomake revision consumed by Nix, Docker, and CI |
| `config/checksums.sha256` | Pinned SHA-256 values for Void rootfs, fonts, and cursor theme |
| `scripts/build-rootfs.sh` | Builds `build/rootfs`: verified downloads, xbps chroot, dynamod install, branding |
| `scripts/build-iso.sh` | Builds `build/eclipse-linux-<version>.iso` with GRUB and initramfs |
| `scripts/eclipse-install` | Legacy dialog installer; explicit recovery fallback only |
| `scripts/eclipse-niri-session` | Starts niri with a session D-Bus and seatd backend |
| `scripts/test-qemu-smoke.sh` | Bounded headless QEMU boot smoke test |
| `eclipse-installer/` | Rust/ratatui TUI installer (default installer) |
| `config/*.in` | Versioned templates for `os-release`, `motd`, `issue` |
| `config/skel/` | Desktop dotfiles copied to `/etc/skel` and `/root` |
| `dynamod/` | Upstream init system checkout; not tracked in this repository |

## Build pipeline

```
make iso
  ├─ dynamod      verify pinned .dynamod-rev, run `neomake run all` in dynamod/
  ├─ installer    cargo build --target x86_64-unknown-linux-musl --release --locked
  ├─ rootfs       build-rootfs.sh (sudo; chroot + mounts)
  └─ iso          build-iso.sh (sudo; squashfs + GRUB + xorriso)
```

### Rootfs (`scripts/build-rootfs.sh`)

1. Checks root, host tools, the pinned dynamod checkout, and the `.dynamod-rev`
   match.
2. Resolves `VOID_DATE` against the Void mirror index. `20250202` is the
   preferred date; if it is gone the script fails and lists available dates.
3. Downloads the Void x86_64 musl rootfs, Nerd Fonts (`v3.4.0`), and Bibata
   cursor theme (`v2.0.7`) through `config/checksums.sha256` verification.
   Cached files are verified again before use.
4. Extracts the rootfs, bind-mounts `/proc`, `/dev`, `/sys`, and installs
   packages with `xbps-install` in a chroot.
5. Installs dynamod binaries (`/sbin/dynamod-init`, `/usr/lib/dynamod/*`,
   `/usr/bin/dynamodctl`), supervisors, service units, and D-Bus policy files.
6. Writes Eclipse service overrides: `remount-root-rw`, `dbus`, `agetty-tty1`,
   `agetty-ttyS0`, `NetworkManager`, and `seatd`.
7. Writes a default-deny `/etc/dbus-1/system.conf`. Service-specific D-Bus
   rules come from `/usr/share/dbus-1/system.d/` (shipped by dynamod and
   packages such as NetworkManager).
8. Installs the Rust installer binary. If it is missing, the build fails unless
   `ECLIPSE_ALLOW_SHELL_INSTALLER=1` is set, which installs the legacy shell
   script explicitly.
9. Renders `os-release`, `motd`, and `issue` from templates using
   `ECLIPSE_VERSION`, and writes `/etc/eclipse-build-info` with the source
   commit, dynamod revision, Void date, rootfs SHA-256, and installer kind.
10. Applies branding, dotfiles, optional firmware stripping, locale trimming,
    and man/info removal.

### ISO (`scripts/build-iso.sh`)

- Finds the kernel in the rootfs and creates a minimal initramfs containing
  `dynamod-init`, busybox helpers, kmod with its musl libraries, and the kernel
  module tree.
- Packs the rootfs to SquashFS and copies `config/grub-live.cfg` plus kernel
  and initramfs into the ISO tree.
- Builds GRUB BIOS (`i386-pc`) and UEFI (`x86_64-efi` via
  `grub-mkstandalone`) boot artifacts.
- Assembles the ISO in two `xorriso` passes. The first pass finds the squashfs
  LBA; `dynamod.squash_pread=<LBA>:<BYTES>` is patched into the GRUB config and
  the ISO is rebuilt and the LBA re-verified. This avoids iso9660 VFS hangs on
  QEMU's emulated ATAPI CD-ROM.

## Boot flow

### Live ISO

`config/grub-live.cfg` boots the kernel with:

```
rdinit=/sbin/dynamod-init dynamod.live=1
dynamod.media=/dev/sr0 dynamod.squashfs=/live/root.squashfs rootwait
```

`dynamod-init` locates the ISO media, preads the squashfs into tmpfs, mounts it
through a loop device, stacks an overlayfs, and `switch_root`s into the live
root. Services then start under dynamod supervisors.

### Installed system

The installer writes three GRUB entries (normal, serial console, recovery)
using both `rdinit=/sbin/dynamod-init` and `init=/sbin/dynamod-init` so dynamod
is PID 1 on both sides of the pivot. The installed initramfs is assembled by
the installer with `dynamod-init`, busybox, kmod/libraries, and the kernel
module tree, matching the live initramfs approach.

## Services and session

Supervisors come from dynamod: `root` (one-for-one), `early-boot`
(one-for-all), and `desktop` (one-for-one). Eclipse adds or overrides:

| Unit | Reason |
|------|--------|
| `remount-root-rw` | Treat overlayfs `/` as read-write already; plain remount exits 32 on overlay |
| `dbus` | Create `/run/dbus` before starting `dbus-daemon --system` |
| `agetty-tty1` | Use Void's util-linux `agetty`; order after `udev-coldplug` |
| `agetty-ttyS0` | Serial getty used by QEMU smoke/serial tests |
| `NetworkManager` | Desktop networking after `dbus` and `udev-coldplug` |
| `seatd` | libseat provider for niri with `SEATD_VTBOUND=0` under QEMU/virtio |

`/etc/profile.d/eclipse-wayland.sh` exports `LIBSEAT_BACKEND=seatd`.
`dynamod-logind` still owns `login1` on the system bus. `greetd` and `tuigreet`
are currently installed and configured but not started; this is a known
roadmap gap (D2).

## Installer architecture

`eclipse-installer/` is a Rust/ratatui TUI. `InstallConfig` carries wizard
values; the wizard runs installation on a background thread and polls progress
over an `mpsc` channel. The install stages are: partition disk, format
partitions, mount target, rsync rootfs, generate fstab, configure system,
create accounts and passwords, install GRUB, write grub.cfg, build initramfs,
and cleanup.

- Partition paths use a digit-suffix rule: names ending in a digit get `p`
  (`/dev/nvme0n1p1`, `/dev/mmcblk0p1`), others do not (`/dev/sda1`).
- Password inputs are zeroized on drop, `InstallConfig` debug output is
  redacted, the installer log is mode `0600`, and sensitive chroot commands
  (`chpasswd`, `openssl passwd`) never log stdin or output.
- Passwordless root or user accounts require explicit warnings and an extra
  confirmation on the summary screen.
- On failure, mounts are cleaned up and the installer log is copied to the
  target `/var/log/eclipse-install.log` when the target rootfs exists.

The legacy `scripts/eclipse-install` dialog script remains only as an explicit
fallback. It shares the same eleven stages but has drifted; retiring it is a
roadmap item (I1/M4).

## Version and dependency pinning

- `VERSION` feeds the Makefile, rootfs/ISO scripts, and image templates.
- `.dynamod-rev` pins the upstream init system. `make dynamod-fetch` checks out
  that revision; builds verify the checkout matches.
- `.neomake-rev` pins the build orchestrator used by Nix, Docker, and CI.
- `config/checksums.sha256` pins external downloads; `VOID_SHA256` can override
  the Void tarball checksum for an explicitly requested date.
- `config/os-release.in` points users at `TheCodeVerseHub/EclipseLinux`.

## Out of scope for the current architecture

Replacing dynamod or adding a second init, a graphical installer, and a
general-purpose package ecosystem are explicitly out of scope in `ROADMAP.md`.
Encryption, dual boot, package repositories, and ARM support are planned
roadmap work, not implemented features.
