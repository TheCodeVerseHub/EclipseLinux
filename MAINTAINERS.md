# Maintainers

Eclipse Linux review ownership is defined by the repository
[CODEOWNERS](.github/CODEOWNERS) file and by organization teams. This page
describes review routes; it does not list individual maintainers or imply
mentoring commitments. Organization roles, appointments, and current membership
are maintained in the CodeVerse Hub organization:

- [Organization maintainers](https://github.com/TheCodeVerseHub/.github/blob/main/MAINTAINERS.md)
- [Governance](https://github.com/TheCodeVerseHub/.github/blob/main/GOVERNANCE.md)
- [Maintainer guide](https://github.com/TheCodeVerseHub/.github/blob/main/MAINTAINER_GUIDE.md)
- [Triage guide](https://github.com/TheCodeVerseHub/.github/blob/main/TRIAGE_GUIDE.md)
- [Code of Conduct](https://github.com/TheCodeVerseHub/.github/blob/main/CODE_OF_CONDUCT.md)
- [Security policy](SECURITY.md)

## Review routes

| Area | Published team route |
|------|----------------------|
| Default owner, build and runtime scripts, GitHub configuration | `@TheCodeVerseHub/eclipse-linux-maintainers` |
| Rust installer and scripts (secondary review route) | `@TheCodeVerseHub/eclipse-linux-contributors` |
| Documentation | `@TheCodeVerseHub/documentation` |
| Security policy and private vulnerability handling | `@TheCodeVerseHub/security` |

## Verification status

As of 2026-12-31, the four teams above exist in the `TheCodeVerseHub`
organization. Their effective repository access and review assignment could
not be verified from a repository-scoped token (organization owner access is
required). `CODEOWNERS` flags this explicitly; organization owners should
confirm team repository permissions before relying on CODEOWNERS enforcement.

Individual contributor, maintainer, and mentor assignments are not recorded in
this repository. Do not infer ownership, availability, or a GSoC mentoring
commitment from a team or `CODEOWNERS` entry.

## Responsibilities

- Maintainers review pull requests against the roadmap and acceptance criteria,
  check AI disclosure and verification, and keep tests and docs current.
- Maintainers triage issues using the organization
  [triage guide](https://github.com/TheCodeVerseHub/.github/blob/main/TRIAGE_GUIDE.md)
  and the repository's labels. The triage workflow and Project #6 sync are
  documented in [docs/AUTOMATION.md](docs/AUTOMATION.md). Work for the roadmap
  is tracked on [Project #6](https://github.com/orgs/TheCodeVerseHub/projects/6);
  this repository does not create another board.
- Release and security work follows the organization maintainer guide and
  [docs/RELEASING.md](docs/RELEASING.md). Security reports go through GitHub
  private vulnerability reporting as described in [SECURITY.md](SECURITY.md).
