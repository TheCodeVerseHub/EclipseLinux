# M4 — Installer drafts

## Add install-to-existing-partition and manual partitioning modes

- **Labels:** `enhancement`, `help wanted`
- **Roadmap milestone:** M4; gap I2 (M4.2)
- **Suggested priority:** High
- **Dependencies:** Non-interactive install mode for automated testing; fixed
  partition path handling (already landed).
- **Evidence:** `eclipse-installer` only supports whole-disk install using
  `wipefs -af` and a fresh GPT.
- **Scope:** Add partitioning modes while keeping automatic whole-disk install
  as the default. Add safety confirmations and validation so user partitions
  are not selected accidentally. Dual boot follows from this work.
- **Acceptance criteria:**
  - [ ] Mode selection is explicit and documented.
  - [ ] Manual/existing-partition flows reject invalid or in-use targets before
    writing.
  - [ ] Each mode completes in QEMU on a disposable disk and boots.
  - [ ] Unit tests cover partition path/fstab logic.
- **Testing:** QEMU with disposable qcow2 disks; unit tests; no host disks.

## Add swap partition or swapfile support

- **Labels:** `enhancement`, `help wanted`
- **Roadmap milestone:** M4; gap I3 (M4.3)
- **Suggested priority:** Medium
- **Dependencies:** Partitioning modes (I2) for a swap partition option; a
  swapfile option can be implemented independently on the rootfs.
- **Evidence:** `partition_disk()` creates at most two partitions (EFI/BIOS
  boot + root) and no swap is configured or written to fstab.
- **Scope:** Offer swap sizing from RAM (partition and/or swapfile), write the
  fstab entry, and document the choice.
- **Acceptance criteria:**
  - [ ] User can choose swap size or skip swap.
  - [ ] fstab contains a valid swap entry when enabled.
  - [ ] Installed system boots with swap active in QEMU (`swapon --show`).
  - [ ] fstab rendering has unit tests.
- **Testing:** QEMU install on disposable disk; `free`/`swapon` check.

## Add optional LUKS2 full-disk encryption

- **Labels:** `enhancement`, `help wanted`
- **Roadmap milestone:** M4; gap I4 (M4.4)
- **Suggested priority:** Medium
- **Dependencies:** **↑upstream** dynamod unlock story for initramfs/root; must
  be scoped with upstream before implementation. Not a routine beginner task.
- **Evidence:** No LUKS option exists in the wizard; initramfs and GRUB do not
  support an encrypted root unlock flow.
- **Scope:** Add optional LUKS2 root encryption with initramfs and GRUB changes
  after upstream agrees on the unlock mechanism.
- **Acceptance criteria:**
  - [ ] Upstream-compatible unlock flow documented and tested.
  - [ ] Optional encryption in installer; unencrypted path unchanged.
  - [ ] Installed encrypted disk boots in QEMU after passphrase entry.
  - [ ] Failure cleanup unmounts/closes mappings safely.
- **Testing:** QEMU with disposable disk; never host disks.

## Add keyboard layout and locale selection

- **Labels:** `enhancement`, `help wanted`
- **Roadmap milestone:** M4; gap I5 (M4.5)
- **Suggested priority:** High
- **Dependencies:** None; coordinate with rootfs locale stripping.
- **Evidence:** Wizard only offers timezone; `scripts/build-rootfs.sh` deletes
  all non-English locales from the shipped rootfs.
- **Scope:** Add keymap and locale selection in the installer; generate or keep
  the selected locale on the installed system while keeping the live ISO strip
  policy intentional.
- **Acceptance criteria:**
  - [ ] User selects keymap and locale.
  - [ ] Installed system retains/generates the selected locale and keymap
    configuration.
  - [ ] Non-English locale can be selected and verified in QEMU.
  - [ ] Live image size impact documented.
- **Testing:** QEMU install, check `/etc/locale.conf`/keymap and terminal input.

## Offer recovery options after a failed installation

- **Labels:** `enhancement`
- **Roadmap milestone:** M4; gap I6 (M4.6)
- **Suggested priority:** Medium
- **Dependencies:** Existing failure cleanup/log copy in
  `eclipse-installer/src/install.rs`; non-interactive mode helps test failure
  paths.
- **Evidence:** Failure now unmounts mounts and copies the log when the target
  rootfs exists, but the error screen only offers quit; there is no retry or
  rollback concept.
- **Scope:** On failure, present clear options to retry, exit, or keep the log;
  document rollback limits (whole-disk install cannot restore previous data).
- **Acceptance criteria:**
  - [ ] Error screen explains log location and cleanup state.
  - [ ] Retry re-runs safely after cleanup, or the UI explains why it cannot.
  - [ ] Tests cover failure-path cleanup decisions where practical.
- **Testing:** Simulate failure in QEMU disposable disk (for example invalid
  target or missing tool); verify mounts are gone.

## Retire or narrow the legacy shell installer

- **Labels:** `enhancement`, `documentation`
- **Roadmap milestone:** M4; gap I1 (M4.1)
- **Suggested priority:** Low
- **Dependencies:** Non-interactive Rust installer path and confidence that
  recovery does not need the dialog script; maintainer decision.
- **Evidence:** Both installers implement the same eleven stages and have
  drifted. This tree now makes the Rust installer the default and requires
  `ECLIPSE_ALLOW_SHELL_INSTALLER=1` for the shell fallback.
- **Scope:** Decide whether to delete `scripts/eclipse-install` or reduce it to
  a clearly documented minimal recovery-only path; update build scripts, docs,
  and CONTRIBUTING.
- **Acceptance criteria:**
  - [ ] Decision recorded in the issue/PR and docs.
  - [ ] Build flow and docs no longer imply the shell installer is a default.
  - [ ] Any removed behavior has a documented recovery path.
