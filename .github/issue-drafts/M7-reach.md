# M7 — Reach drafts

## Add aarch64 image support

- **Labels:** `enhancement`, `help wanted`
- **Roadmap milestone:** M7; gap P3 (M7.1)
- **Suggested priority:** Low
- **Dependencies:** **↑upstream** dynamod aarch64 support must be confirmed;
  currently only x86_64 rootfs selection and checksum pinning exist.
- **Evidence:** `scripts/build-rootfs.sh` and `scripts/build-iso.sh` assume
  x86_64 and BIOS+UEFI x86 GRUB modules.
- **Scope:** Parameterize architecture/rootfs selection, add aarch64 UEFI boot
  assembly, cross-build dynamod/installer, and validate with bounded QEMU
  aarch64 boot.
- **Acceptance criteria:**
  - [ ] aarch64 image boots to a console in QEMU under a bounded test.
  - [ ] x86_64 build behavior is unchanged.
  - [ ] Checksums and docs cover the new architecture.
- **Testing:** QEMU aarch64 boot; existing x86_64 CI checks.
- **Risks:** Upstream architecture work and hardware availability.

## Publish a hardware compatibility matrix

- **Labels:** `documentation`, `help wanted`
- **Roadmap milestone:** M7; gap M7.2
- **Suggested priority:** Medium
- **Dependencies:** Bounded smoke test and user report template.
- **Evidence:** No hardware compatibility data exists in the repository.
- **Scope:** Add a matrix driven by smoke tests where possible and by verified
  user reports otherwise, including date, image version, boot mode, and what
  worked.
- **Acceptance criteria:**
  - [ ] Matrix documents how each entry was tested.
  - [ ] Entries do not invent results; reports include evidence.
  - [ ] Linked from README/docs.
- **Testing:** Documentation review; validate entries against QEMU/hardware
  reports.

## Explore raw disk image installation media

- **Labels:** `enhancement`
- **Roadmap milestone:** M7; gap M7.4
- **Suggested priority:** Low
- **Dependencies:** aarch64/raw image design, boot smoke tooling; maintainer
  decision on supported targets.
- **Evidence:** Only the hybrid ISO is produced.
- **Scope:** Design and prototype a raw disk image for VMs (and later SBCs if
  scoped) with reproducible build steps.
- **Acceptance criteria:**
  - [ ] Prototype image boots in QEMU under a bounded test.
  - [ ] Build step documented and reproducible.
  - [ ] Does not replace the ISO release path.
- **Testing:** QEMU only; disposable images.
