# Development

## Before you start

Read [README.md](../README.md), [CONTRIBUTING.md](../CONTRIBUTING.md),
[ARCHITECTURE.md](../ARCHITECTURE.md), and the organization
[contributing guide](https://github.com/TheCodeVerseHub/.github/blob/main/CONTRIBUTING.md).
Substantive AI assistance must be disclosed under [AI_POLICY.md](../AI_POLICY.md).

Never run installer or partitioning commands against host disks. Use disposable
QEMU disk images only.

## Setup

Host dependencies are listed in the README (squashfs-tools, xorriso, GRUB
modules, mtools, cpio, gzip, xz, tar, unzip, wget or curl, and QEMU for tests).
The build also requires Zig 0.15.2, a Rust toolchain with the
`x86_64-unknown-linux-musl` target, and neomake.

### Fetch the pinned dynamod checkout

The upstream init system is pinned in [.dynamod-rev](../.dynamod-rev):

```sh
make dynamod-fetch
make dynamod
```

`make dynamod` verifies that `dynamod/` is a git checkout at the pinned
revision before running `neomake run all`. Use `make dynamod-fetch` to update
the checkout to the pin. The revision is recorded in `/etc/eclipse-build-info`
during rootfs builds.

For development builds from a non-git `dynamod/` tree, set
`ECLIPSE_ALLOW_UNVERIFIED_DYNAMOD=1`; this bypasses revision verification and
is not suitable for releases.

## Build flow

```sh
make dynamod-fetch    # check out the pinned dynamod revision
make installer        # Rust installer, musl target, --locked
make rootfs           # depends on dynamod + installer; uses sudo internally
make iso              # builds build/eclipse-linux-<version>.iso
```

- `VERSION` is the single version source. Override for a local build with
  `ECLIPSE_VERSION=0.2.0 make iso`; the same value reaches the ISO filename,
  `os-release`, `motd`, `issue`, and build metadata.
- `make rootfs` requires the Rust installer binary. The legacy shell fallback
  is opt-in only: `ECLIPSE_ALLOW_SHELL_INSTALLER=1 make rootfs`.
- `VOID_DATE` is resolved against the Void mirror index. `20250202` is the
  preferred date; if it disappears, the build fails and lists available dates.
  Set `VOID_DATE` and either update `config/checksums.sha256` or provide
  `VOID_SHA256`.
- External downloads (Void rootfs, Nerd Fonts, Bibata cursor theme) are checked
  against `config/checksums.sha256`; a mismatch fails the build.
- `ECLIPSE_STRIP_FIRMWARE=1` removes firmware for a smaller VM-oriented image.

Container and Nix options:

```sh
docker compose run --rm build              # same make iso flow in a container
nix-shell                                  # Zig, Rust target, neomake, ISO tools
```

Docker builds read `.neomake-rev` and `.dynamod-rev`. Clone the pinned dynamod
revision before `docker build`; if `.git` is absent, the Dockerfile warns that
the pin cannot be verified.

## Where to make a change

| Area | Location |
|------|----------|
| Build orchestration | `Makefile`, `scripts/build-rootfs.sh`, `scripts/build-iso.sh` |
| Live boot config | `config/grub-live.cfg`, `scripts/build-iso.sh` |
| Installer | `eclipse-installer/` (default), `scripts/eclipse-install` (legacy fallback) |
| Desktop defaults | `config/skel/` |
| Branding/version templates | `config/os-release.in`, `config/issue.in`, `config/motd.in` |
| Pins and checksums | `VERSION`, `.dynamod-rev`, `.neomake-rev`, `config/checksums.sha256` |
| Upstream dynamod behavior | upstream repository; do not patch `dynamod/` in this repo |

See [CONTRIBUTING.md](../CONTRIBUTING.md) for how to decide whether a change
belongs in Eclipse or upstream dynamod.

## Script rules

- Scripts are POSIX `sh`. Avoid bashisms unless the shebang is changed and all
  callers are updated.
- Quote variables, fail fast, and print actionable errors.
- Keep sensitive values out of logs. The installer log is mode `0600` and
  sensitive commands redact stdin/output.
- Do not restore wildcard D-Bus policy or remove checksum verification.

## Rust installer checks

Run from `eclipse-installer/`:

```sh
cargo fmt --check
cargo clippy --all-targets --locked -- -D warnings
cargo test --locked
```

`.cargo/config.toml` selects `x86_64-unknown-linux-musl`. If that target or
`musl-gcc` is not installed locally, install the target/tools or run the checks
with `--target x86_64-unknown-linux-gnu` for a host-only compile check. CI
installs `musl-tools` and the musl target.

## Documentation and community

- Link organization-wide policies instead of copying them.
- Do not invent contributors, maintainers, mentors, release history, or
  capabilities. Mark unknowns as unconfirmed.
- Follow the organization
  [triage guide](https://github.com/TheCodeVerseHub/.github/blob/main/TRIAGE_GUIDE.md),
  existing repository labels, and Project #6. See [docs/AUTOMATION.md](AUTOMATION.md)
  for the triage script, labels, and workflow.
- Use [docs/TESTING.md](TESTING.md) for test commands and
  [docs/TROUBLESHOOTING.md](TROUBLESHOOTING.md) for common failures.
