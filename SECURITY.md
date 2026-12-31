# Security Policy

## Reporting a Vulnerability

Please do **not** open public GitHub issues for security vulnerabilities.

Instead, use GitHub's private vulnerability reporting for this repository:
https://github.com/TheCodeVerseHub/EclipseLinux/security/advisories/new

If you can’t use GitHub advisories, contact the security team via the organization’s listed security contact.

If you can’t use GitHub advisories, follow the organization
[security policy](https://github.com/TheCodeVerseHub/.github/blob/main/SECURITY.md)
or the [support guide](https://github.com/TheCodeVerseHub/.github/blob/main/SUPPORT.md).
Do not open public GitHub issues for vulnerabilities or exposed secrets.

## Supported Versions

Security fixes are typically applied to the latest `main` branch and the most recent release.

## Current security baseline


- The system D-Bus policy is default-deny; wildcard `own`, `send_destination`,
  and `eavesdrop` rules must not be restored. Per-interface rules come from
  `/usr/share/dbus-1/system.d/`.
- External build downloads are verified against `config/checksums.sha256`.
- Installer logs are mode `0600` and redact sensitive command input/output;
  password material is zeroized and debug output is redacted.
- Passwordless root or user accounts require explicit warnings and an extra
  confirmation.
- The live environment uses an empty root password by design; see
  [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).
- Known gaps such as Secure Boot support, NetworkManager-owned DNS, and the
  lack of a signed release checksum unless release signing secrets are
  configured are tracked in [ROADMAP.md](ROADMAP.md) and
  [.github/issue-drafts/](.github/issue-drafts/).

Follow the [AI policy](AI_POLICY.md) when using AI tools on security reports;
never paste credentials, private keys, or private reports into them.
