# Issue drafts

Actionable drafts for unresolved gaps in [ROADMAP.md](../../ROADMAP.md). These
are repository files, not live issues. Maintainers decide when to file them.

## Conventions used here

- Follow the organization
  [triage guide](https://github.com/TheCodeVerseHub/.github/blob/main/TRIAGE_GUIDE.md)
  and [label catalog](https://github.com/TheCodeVerseHub/.github/blob/main/standards/labels.yml).
- Drafts use labels that exist in this repository: `bug`,
  `enhancement`, `documentation`, `good first issue`, `help wanted`,
  `Feature`, `Refactor`, `Priority: *`, `Status: *`, `rust`, `docker`,
  `github_actions`, and `dependencies`. See
  [docs/AUTOMATION.md](../../docs/AUTOMATION.md) for the triage labels and
  workflow.
- GitHub milestones returned no entries when checked on 2026-12-31. Each draft
  names its roadmap milestone (`M1`–`M7`) and a suggested priority so
  maintainers can apply the matching labels and milestone before filing.
- Track roadmap work on the existing
  [Project #6](https://github.com/orgs/TheCodeVerseHub/projects/6) board. Do not
  create another board or reconfigure the GitHub App.
- Gaps already addressed in this tree are not repeated: B1–B7 (pins, checksums,
  Void date resolution, version single-sourcing, optional release signing),
  S1 (default-deny D-Bus), S4 (os-release URLs), S5 (passwordless warnings),
  S6 (zeroization/log redaction), I7 (partition paths), I6 cleanup, C1–C3,
  C4 initial smoke script, P2 duplicate CODEOWNERS entries.

## Index

| File | Unresolved gaps |
|------|-----------------|
| [M2-testing.md](M2-testing.md) | C5, M2.5 |
| [M3-security.md](M3-security.md) | S2, S3, M3.6 |
| [M4-installer.md](M4-installer.md) | I1, I2, I3, I4, I5, I6 (recovery UX) |
| [M5-lifecycle.md](M5-lifecycle.md) | L1, L2, L3 |
| [M6-defaults.md](M6-defaults.md) | D1–D8 |
| [M7-reach.md](M7-reach.md) | P3, M7.2, M7.4 |
| [governance.md](governance.md) | P1 |

Beginner-friendly drafts are marked with the `good first issue` label.
