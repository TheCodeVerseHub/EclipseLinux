# M2 — Testing drafts

## Add non-interactive install mode for automated QEMU installs

- **Labels:** `enhancement`, `rust`, `help wanted`
- **Roadmap milestone:** M2 (also M4); gap C5 / M2.4
- **Suggested priority:** High
- **Dependencies:** Existing Rust installer and bounded QEMU smoke script; best
  done after or alongside a testable install config format.
- **Evidence:** `eclipse-installer/` has no flag/config-file mode, so CI cannot
  exercise partitioning, GRUB install, and initramfs assembly automatically.
- **Scope:** Accept configuration from a file or flags (disk, boot mode,
  filesystem, hostname, accounts, timezone, passwords via secure input or
  test-only secrets). Validate input and reject unsafe targets. Keep the
  interactive TUI as the default.
- **Acceptance criteria:**
  - [ ] Documented non-interactive configuration format and flags.
  - [ ] Refuses missing/invalid disk or partition values before writing.
  - [ ] CI or a documented local test installs to a disposable qcow2 with no
    prompts, then boots the installed disk under a bounded timeout.
  - [ ] Unit tests cover config parsing/validation and failure cleanup.
  - [ ] Installer log and password handling keep the existing redaction,
    zeroization, and mode `0600` guarantees.
- **Testing:** `cargo test` in `eclipse-installer/`; QEMU test on a disposable
  `.qcow2` only; never host disks.

## Add nightly QEMU smoke run against a fresh dynamod checkout

- **Labels:** `enhancement`
- **Roadmap milestone:** M2; gap M2.5
- **Suggested priority:** Medium
- **Dependencies:** `scripts/test-qemu-smoke.sh` and `ci.yml` smoke job; an
  explicit opt-in for overriding `.dynamod-rev` in scheduled runs.
- **Evidence:** Normal builds pin dynamod, so upstream drift is only found when
  a person bumps `.dynamod-rev`. There is no scheduled workflow.
- **Scope:** Add a scheduled/manual workflow that builds against upstream
  `main` (or a chosen ref) in an isolated job, records the revision, and runs
  the bounded smoke test. Never replace the pinned release build path.
- **Acceptance criteria:**
  - [ ] Scheduled workflow fails clearly when boot or service readiness breaks.
  - [ ] Revision is printed/recorded and the job has a bounded timeout.
  - [ ] Pinned PR/release builds remain unchanged.
- **Testing:** `workflow_dispatch` run of the new workflow; inspect uploaded
  serial log on failure.
