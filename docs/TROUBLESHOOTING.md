# Troubleshooting 

## Build failures

### Checksum mismatch

`scripts/build-rootfs.sh` verifies the Void rootfs, Nerd Fonts, and Bibata
cursor theme against `config/checksums.sha256`.

- Check which file and expected/actual hashes were printed.
- Remove the corrupted cached file from `build/.cache/` and retry.
- If an upstream release changed, verify the new source and update
  `config/checksums.sha256` deliberately. Do not disable verification.

### Preferred Void rootfs date is unavailable

The script resolves dates from the mirror index. If `20250202` is gone, the
error lists available dates.

- Set `VOID_DATE=<YYYYMMDD>` for an available date.
- Add its checksum to `config/checksums.sha256`, or set `VOID_SHA256=<sha256>`
  for an explicit build.

### dynamod revision mismatch

`make dynamod` and the build scripts check `dynamod/` against `.dynamod-rev`.

```sh
make dynamod-fetch
make dynamod
```

If you deliberately build from a non-git `dynamod/` tree, set
`ECLIPSE_ALLOW_UNVERIFIED_DYNAMOD=1`. Do not use that for releases.

### Rust installer binary is missing

`make rootfs` now depends on `make installer`. To use the legacy shell
fallback on purpose:

```sh
ECLIPSE_ALLOW_SHELL_INSTALLER=1 make rootfs
```

The default build must not silently ship the shell script.

### Checksum of `SHA256SUMS.asc`

If a release has no `SHA256SUMS.asc`, the optional signing secret
`RELEASE_GPG_PRIVATE_KEY` was not configured. See
[RELEASING.md](RELEASING.md).

## Boot problems

Use the serial console to capture PID 1 and service output:

```sh
make test-qemu-serial       # live ISO
make test-qemu-disk-serial  # installed disk
```

Inside the booted system:

```sh
dynamodctl tree              # service tree; look for blocked or failed services
dynamodctl status <service>  # exit codes and restart counts
cat /var/log/dynamod/*       # service logs
```

- If the service manager crash-loops, PID 1 drops to an interactive shell on
  `/dev/console`. Force that with `dynamod.emergency=1` on the kernel command
  line or `kill -USR2 1` from a running system.
- For live-boot failures, select the GRUB entry `Eclipse Linux (live, verbose)`,
  which adds `earlyprintk=ttyS0`.
- If `build-iso.sh` warns that it could not determine the squashfs LBA, the
  `dynamod.squash_pread` bypass was not applied and live boot may hang on
  emulated ATAPI.
- The bounded smoke test (`make test-qemu-smoke`) prints a failure reason and
  the tail of the serial log. Increase `QEMU_SMOKE_TIMEOUT` on slow emulation
  hosts; check that `/dev/kvm` is writable for acceleration.

### D-Bus policy

The system bus uses a default-deny configuration at
`/etc/dbus-1/system.conf`. Per-interface rules come from
`/usr/share/dbus-1/system.d/` (dynamod mimic daemons, NetworkManager, and
packages). If a desktop service is denied, inspect those policy files and D-Bus
logs. Do not restore wildcard `own`, `send_destination`, or `eavesdrop` rules.

## Installer problems

- The Rust installer log is `/tmp/eclipse-install.log` with mode `0600`.
  Sensitive command stdin/stdout/stderr and password arguments are redacted by
  design.
- On failure, the installer unmounts target filesystems and tries to copy the
  log to `/var/log/eclipse-install.log` on the target. Mounts are cleaned up on
  error and signal.
- Passwordless root or user accounts trigger warnings and require an extra
  confirmation. This is intentional; see `ROADMAP.md` (S5).
- Partition paths handle `nvme`, `mmcblk`, `loop`, `md`, `dm`, `sd`, and `vd`
  devices. Report any device naming that still fails, with the exact `/dev`
  path.
- Never run installer tests against host disks. Use `make test-qemu-install`
  and its disposable `build/test-disk.qcow2`.

## Live environment security note

The live environment has an **empty root password** by design. Do not expose a
live session on an untrusted network. The installed system uses the values you
set in the installer; passwordless accounts require explicit confirmation.

## Known issues

Some issues are intentionally left as roadmap work and contributor
opportunities rather than troubleshooting items:

- desktop audio is not started out of the box (D1);
- `greetd`/`tuigreet` are installed but not started (D2);
- `/etc/resolv.conf` is written as `8.8.8.8` during install (S2);
- Secure Boot is not supported (S3);
- there is no non-interactive installer mode yet (C5).

See [ROADMAP.md](../ROADMAP.md) and
[.github/issue-drafts/](../.github/issue-drafts/) for details.
