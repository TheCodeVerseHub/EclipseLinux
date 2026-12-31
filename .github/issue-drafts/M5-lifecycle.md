# M5 — Lifecycle drafts

## Package dynamod as an xbps package

- **Labels:** `enhancement`, `help wanted`
- **Roadmap milestone:** M5; gap L1 (M5.1)
- **Suggested priority:** High
- **Dependencies:** Tracked service unit files (L3) for overrides; upstream
  `dynamod/dist/void/template` is a starting point, not a finished package.
- **Evidence:** `scripts/build-rootfs.sh` copies dynamod binaries with
  `install -Dm755`; installed systems have no upgrade path for their init.
- **Scope:** Produce a repository-quality xbps template for dynamod and build
  it in CI; keep Eclipse-specific overrides separate from upstream package
  contents.
- **Acceptance criteria:**
  - [ ] Template builds with xbps-src and installs the expected binaries,
    supervisors, service files, and D-Bus policies.
  - [ ] CI builds the package and verifies file layout.
  - [ ] Rootfs can consume the package without duplicating binary copies.
- **Testing:** xbps-src package build; install in a test rootfs/QEMU.

## Create an Eclipse xbps repository and upgrade path

- **Labels:** `enhancement`, `help wanted`
- **Roadmap milestone:** M5; gap L2 (M5.2, M5.3, M5.5)
- **Suggested priority:** High
- **Dependencies:** L1 dynamod package and Eclipse config/installer packaging;
  repository hosting and signing infrastructure (unconfirmed).
- **Evidence:** No `/etc/xbps.d/` entry is written, and there is no
  `eclipse-upgrade` guidance for replacing PID 1 on a running system.
- **Scope:** Package Eclipse installer/configs, stand up a signed xbps
  repository, configure rootfs to see it, and document the upgrade and reboot
  procedure.
- **Acceptance criteria:**
  - [ ] Installed system can run `xbps-install -Su` and receive Eclipse
    updates, including dynamod.
  - [ ] Repository metadata is signed and verification is documented.
  - [ ] Upgrade instructions explain PID 1 replacement/reboot behavior.
  - [ ] Tested on a disposable QEMU install.
- **Testing:** QEMU install, upgrade, and reboot; verify package versions.

## Move service unit files out of build-rootfs heredocs

- **Labels:** `enhancement`, `good first issue`
- **Roadmap milestone:** M5; gap L3 (M5.4)
- **Suggested priority:** Medium
- **Dependencies:** None; helpful before packaging.
- **Evidence:** `scripts/build-rootfs.sh` writes service units as heredocs
  (`remount-root-rw`, `dbus`, `agetty-tty1`, `agetty-ttyS0`,
  `NetworkManager`, `seatd`), so they cannot be reviewed as ordinary config
  files.
- **Scope:** Move Eclipse-owned unit files to tracked files (for example under
  `config/dynamod/services/`) and install them by copy. Keep rationale comments
  with each override.
- **Acceptance criteria:**
  - [ ] Service units are tracked files installed by the build script.
  - [ ] File contents and permissions match current behavior.
  - [ ] Build and bounded QEMU smoke test still pass.
  - [ ] Docs/architecture updated.
- **Testing:** `make iso`; `make test-qemu-smoke` or manual serial boot; review
  `dynamodctl tree`.
