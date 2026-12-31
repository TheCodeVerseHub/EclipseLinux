# Changelog

All notable changes to Eclipse Linux are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions use the
value in [VERSION](VERSION).

This file starts with the current unreleased work. It does not reconstruct
earlier release history; see GitHub Releases and tags for published artifacts.

## [Unreleased]

### Added

- Single-source version and pin files: `VERSION`, `.dynamod-rev`,
  `.neomake-rev`, and `config/checksums.sha256`.
- SHA-256 verification for the Void rootfs tarball, Nerd Fonts archives, and
  the Bibata cursor theme; cached downloads are verified before use.
- Void rootfs date resolution against the mirror index with an explicit error
  list when the preferred date is unavailable.
- Build metadata at `/etc/eclipse-build-info` (version, source commit, dynamod
  revision, Void date and checksum, installer kind).
- Unit tests for partition paths, passwordless confirmation, fstab/GRUB
  rendering, shadow lock detection, and command-log redaction.
- Pull request CI with ShellCheck, Rust formatting, Clippy (`-D warnings`),
  unit tests, and a bounded QEMU boot smoke job.
- `scripts/test-qemu-smoke.sh` and `make test-qemu-smoke` for a headless,
  timeout-bounded boot check using `dynamodctl tree`.
- Documentation: `AGENTS.md`, `AI_POLICY.md`, `ARCHITECTURE.md`,
  `MAINTAINERS.md`, `docs/DEVELOPMENT.md`, `docs/TESTING.md`,
  `docs/RELEASING.md`, and `docs/TROUBLESHOOTING.md`.
- Issue triage automation from CodeVerse Hub: `.github/scripts/issue-triage.mjs`,
  its unit tests, `.github/workflows/issue-triage.yml`, triage labels, and
  Project #6 status sync documented in `docs/AUTOMATION.md`.
- Issue drafts and contributor opportunities under `.github/issue-drafts/`.

### Changed

- `make rootfs` now depends on `make installer`; a clean tree cannot silently
  ship the legacy shell installer. `ECLIPSE_ALLOW_SHELL_INSTALLER=1` is
  required to opt into `scripts/eclipse-install`.
- `os-release`, `motd`, and `issue` are rendered from templates using
  `ECLIPSE_VERSION` instead of hardcoding `0.1.0`.
- Neomake revision is read from `.neomake-rev` by Nix, Docker files, and CI.
- Release workflow pins GitHub Actions by commit SHA, validates dispatch
  versions, fetches the pinned dynamod revision, splits build and release job
  permissions, and can attach a GPG signature for `SHA256SUMS` when release
  signing secrets are configured.
- Issue forms and PR template include testing verification and AI disclosure;
  CODEOWNERS duplicates were fixed and unverified team access is flagged.
- Dependabot groups updates and applies existing repository labels.

### Fixed

- `os-release` URLs now point to `TheCodeVerseHub/EclipseLinux`.
- Partition paths use the Linux digit-suffix rule, covering `nvme`, `mmcblk`,
  `loop`, `md`, `dm`, `sd`, and `vd` devices in both installers.
- Failed Rust installer runs unmount target filesystems and copy the installer
  log to the target when possible.
- Installer logging sets the log file to mode `0600`, redacts password
  arguments, and suppresses sensitive stdin/stdout/stderr logging.
- Password inputs are zeroized after use and `InstallConfig` debug output is
  redacted.
- Passwordless root or user accounts now require explicit warnings and an
  extra confirmation before installation in both installers.

### Security

- Replaced the permissive D-Bus system configuration with a default-deny policy;
  per-interface rules are supplied by dynamod and packages in
  `/usr/share/dbus-1/system.d/`.

### Known limitations

- Secure Boot is not supported.
- Encryption, dual boot, swap, keyboard/locale selection, package
  repositories, and ARM support are not implemented; see `ROADMAP.md` and the
  issue drafts.
- The signed checksum attachment requires repository secrets to be configured;
  see `docs/RELEASING.md`.
