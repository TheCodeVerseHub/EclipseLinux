# M3 — Security drafts

## Let NetworkManager own /etc/resolv.conf on installed systems

- **Labels:** `bug`, `help wanted`
- **Roadmap milestone:** M3; gap S2
- **Suggested priority:** Medium
- **Dependencies:** None for the installer change; verify desktop networking in
  QEMU.
- **Evidence:** `eclipse-installer/src/install.rs` and
  `scripts/eclipse-install` write `nameserver 8.8.8.8`, overriding
  NetworkManager configuration; the rootfs build also has a fallback resolver
  during chroot.
- **Scope:** Stop hardcoding a public resolver in the installed system. Let
  NetworkManager manage `/etc/resolv.conf` (for example via its own management
  or symlink), with a documented fallback only when NetworkManager is absent.
- **Acceptance criteria:**
  - [ ] Fresh install does not write a hardcoded `8.8.8.8` resolv.conf.
  - [ ] NetworkManager can manage DNS and networking in QEMU.
  - [ ] The live/chroot build-time resolver behavior is separated from the
    installed system.
  - [ ] Docs/tests updated; verify in QEMU without host network changes.
- **Testing:** Manual QEMU install + `resolvectl`/NetworkManager state; check
  `/etc/resolv.conf` target.

## Decide and document Secure Boot position

- **Labels:** `enhancement`, `documentation`, `help wanted`
- **Roadmap milestone:** M3 / M7; gap S3
- **Suggested priority:** Medium
- **Dependencies:** None to investigate; implementation depends on maintainer
  decision and signing infrastructure.
- **Evidence:** `scripts/build-iso.sh` uses unsigned `grub-mkstandalone`
  output, so the ISO does not boot on stock UEFI with Secure Boot enabled. No
  position is documented.
- **Scope:** Investigate shim + signed GRUB versus an unsigned-but-documented
  stance. Record the decision, threat model, and user instructions.
- **Acceptance criteria:**
  - [ ] Written decision in docs (and README link if user-facing).
  - [ ] If unsigned: clear instructions for disabling Secure Boot and the
    limitation documented in release notes.
  - [ ] If signed: implementation issue/plan with signing steps and
    verification.
- **Testing:** QEMU UEFI boot with Secure Boot enabled/disabled as applicable;
  document hardware/firmware used.

## Document the live environment root password threat model

- **Labels:** `documentation`, `good first issue`
- **Roadmap milestone:** M3; gap M3.6
- **Suggested priority:** Low
- **Dependencies:** None.
- **Evidence:** README and `scripts/build-rootfs.sh` mention the empty live
  root password, but there is no security-focused explanation of the threat
  model and safe usage.
- **Scope:** Add a short section to `SECURITY.md` or `docs/TROUBLESHOOTING.md`
  describing live-session exposure, network risks, and install-time account
  handling.
- **Acceptance criteria:**
  - [ ] Documents the empty live root password, why it exists, and what users
    should not do.
  - [ ] Links from README/SECURITY as appropriate.
