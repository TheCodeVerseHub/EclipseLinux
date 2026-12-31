# Agent instructions

These instructions apply to AI coding agents working in
`TheCodeVerseHub/EclipseLinux`. Read the organization-wide
[agent instructions](https://github.com/TheCodeVerseHub/.github/blob/main/AGENTS.md)
and [AI policy](https://github.com/TheCodeVerseHub/.github/blob/main/AI_POLICY.md)
as well.

## Read first

- [ROADMAP.md](ROADMAP.md) — gap inventory and M1–M7 milestones. It is the source of truth.
- [ARCHITECTURE.md](ARCHITECTURE.md) — build, boot, installer, and service layout.
- [CONTRIBUTING.md](CONTRIBUTING.md) — where Eclipse-specific changes belong versus upstream dynamod.
- [AI_POLICY.md](AI_POLICY.md) — disclosure and verification rules.
- [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md), [docs/TESTING.md](docs/TESTING.md), and
  [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).

## Hard rules

- **Never run destructive disk operations against the host.** Do not run the
  installer, `parted`, `wipefs`, `mkfs`, or `dd` on host block devices. Use a
  disposable QEMU disk image (`.qcow2`) only.
- **Do not push, publish releases, create issues, or change GitHub App or
  project-board settings** unless a human explicitly asks. Project #6 is
  managed by maintainers; see
  [TRIAGE_GUIDE.md](https://github.com/TheCodeVerseHub/.github/blob/main/TRIAGE_GUIDE.md).
- **Do not touch `dynamod/` source as part of an Eclipse change.** It is a
  separate upstream repository, pinned by `.dynamod-rev`. Report upstream bugs
  instead of forking fixes here.
- **Do not fabricate results.** Report only commands you ran, their actual
  outcomes, and what you could not check. Never claim a build, boot, release,
  or CI run succeeded without evidence.
- **Keep credentials, passwords, private keys, and private reports out of
  commits, logs, prompts, and issues.**
- Preserve the existing architecture: Void Linux musl rootfs, dynamod PID 1,
  niri Wayland session, and the Rust/ratatui installer. The legacy shell
  installer is an explicit opt-in fallback only.

## Working conventions

- Do not implement major roadmap features (encryption, dual boot, package
  repositories, ARM support, and similar) in routine fixes; keep them as
  contributor opportunities described in
  [.github/issue-drafts/](.github/issue-drafts/).
- Keep versions single-sourced: `VERSION`, `.dynamod-rev`, `.neomake-rev`, and
  `config/checksums.sha256`. Update the manifest and docs when changing pins.
- Keep external downloads verified. Do not remove checksum checks or the
  default-deny D-Bus policy.
- When changing the Rust installer, add or update unit tests and run
  `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings`, and
  `cargo test` from `eclipse-installer/`.
- When changing scripts, run ShellCheck on all scripts listed in the PR
  template.
- When changing triage automation, run
  `node --test .github/scripts/issue-triage.test.mjs`. See
  [docs/AUTOMATION.md](docs/AUTOMATION.md).
- Follow the existing label spellings and triage conventions when drafting
  issues. Check the repository labels before adding new ones; see
  [standards/labels.yml](https://github.com/TheCodeVerseHub/.github/blob/main/standards/labels.yml).
- Disclose substantive AI assistance in the PR or issue text as required by
  [AI_POLICY.md](AI_POLICY.md).
