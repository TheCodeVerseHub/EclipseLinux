# Testing

Tests must never use host disks. Installer and disk tests use disposable QEMU
`.qcow2` images only. Report only checks you actually ran and their results.

## Automated checks

Pull request CI is defined in [.github/workflows/ci.yml](../.github/workflows/ci.yml):

1. **ShellCheck** over `scripts/build-rootfs.sh`, `scripts/build-iso.sh`,
   `scripts/test-qemu-smoke.sh`, `scripts/eclipse-install`, and
   `scripts/eclipse-niri-session`.
2. **Rust formatting, Clippy, and unit tests** in `eclipse-installer/` with
   warnings denied.
3. **Triage automation tests**: runs `node --test
   .github/scripts/issue-triage.test.mjs` for the issue and Project #6 sync
   script.
4. **Bounded QEMU smoke job**: fetches pinned dynamod, builds the ISO with
   `make iso`, and runs `scripts/test-qemu-smoke.sh` with a job timeout and an
   internal serial-console timeout.

Run the same local checks:

```sh
node --test .github/scripts/issue-triage.test.mjs

shellcheck \
  scripts/build-rootfs.sh \
  scripts/build-iso.sh \
  scripts/test-qemu-smoke.sh \
  scripts/eclipse-install \
  scripts/eclipse-niri-session

cd eclipse-installer
cargo fmt --check
cargo clippy --all-targets --locked -- -D warnings
cargo test --locked
```

If the musl target or `musl-gcc` is unavailable locally, use
`--target x86_64-unknown-linux-gnu` for a host-only compile/test check.

## Unit-test coverage

`cargo test` currently covers:

- partition path derivation for `nvme`, `mmcblk`, `loop`, `md`, `dm`, `sd`,
  and `vd` devices;
- passwordless account reporting and the extra confirmation state machine in
  the summary screen;
- `InstallConfig` debug output redaction;
- command argument redaction for password tools;
- shadow lock detection;
- fstab rendering with and without EFI;
- GRUB config rendering with `rdinit=` and `init=` for dynamod.

## Bounded QEMU smoke test

After `make iso`:

```sh
make test-qemu-smoke
# or explicitly:
scripts/test-qemu-smoke.sh build/eclipse-linux-<version>.iso
```

The script boots the ISO headlessly on serial, waits for a login prompt, logs
in as the live root account (empty password by design), runs `dynamodctl tree`,
and fails if:

- the total timeout expires (`QEMU_SMOKE_TIMEOUT`, default 420 seconds);
- `dynamodctl tree` does not return status 0;
- expected services (`dbus`, `seatd`, `NetworkManager`, `dynamod-logd`,
  `udev`, `agetty-ttyS0`) are missing from the tree; or
- the tree reports a `blocked` service.

Environment knobs:

- `QEMU_SMOKE_TIMEOUT` — total timeout in seconds (minimum 30).
- `QEMU_SMOKE_LOG` — serial transcript path (default
  `<iso-dir>/qemu-smoke.log`).
- `QEMU_BIN` — QEMU binary (default `qemu-system-x86_64`).

KVM is used when `/dev/kvm` is writable; otherwise QEMU uses software
emulation and will be slower. The script kills QEMU and removes temporary
files on exit.

## Manual QEMU tests

```sh
make test-qemu          # graphical live boot
make test-qemu-serial   # live serial console
make test-qemu-install  # live ISO with a blank 20G disposable qcow2 disk
make test-qemu-disk     # boot the installed disposable disk
make test-qemu-disk-serial
```

These interactive targets are for manual checks. The installer flow still has
no non-interactive mode, so installer automation is a roadmap gap (C5/M2).

## What is not covered yet

- A non-interactive install-to-qcow2 test (C5).
- A nightly boot test against a fresh dynamod checkout (M2.5).
- Hardware compatibility testing; there is no hardware matrix yet (M7.2).
- Secure Boot and desktop audio checks (see `ROADMAP.md`).
