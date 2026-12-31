# Releasing 

Release artifacts are built and published by
[.github/workflows/release.yml](../.github/workflows/release.yml). This
document describes the current process; it does not record past releases.
Check GitHub Releases for published artifacts.

## Versioning

- [VERSION](../VERSION) is the single version string used by the Makefile,
  build scripts, image templates, and `/etc/eclipse-build-info`.
- Tags use the `v` prefix (for example `v0.2.0`).
- Release versions are validated by the workflow and may contain letters,
  digits, `.`, `_`, `+`, and `-` (maximum 64 characters).

## Before tagging

1. Update [VERSION](../VERSION) and add a [CHANGELOG.md](../CHANGELOG.md) entry.
2. Confirm the pins are intentional and verified:
   - `.dynamod-rev` — CI fetches and checks out this exact commit.
   - `.neomake-rev` — used by Nix, Docker, and CI.
   - `config/checksums.sha256` — every external download is verified.
3. Open a pull request and wait for the CI checks in
   [.github/workflows/ci.yml](../.github/workflows/ci.yml) to pass.
4. Run the bounded QEMU smoke test locally or in CI if the build or boot path
   changed:

   ```sh
   make iso
   make test-qemu-smoke
   ```

## Release workflow

The workflow runs on pushed `v*` tags and on manual `workflow_dispatch` with a
`version` input.

1. **Build job** (`contents: read`): checks out the repository, fetches the
   pinned dynamod revision, validates the version, installs host tools, Zig
   0.15.2, Rust with the musl target, and pinned neomake, then runs `make iso`.
   It generates `SHA256SUMS` and optionally signs it as `SHA256SUMS.asc`.
2. **Release job** (`contents: write`): downloads the build artifact, verifies
   `sha256sum -c SHA256SUMS`, and creates the GitHub Release with the ISO and
   checksum files.

Workflow hardening currently includes:

- actions pinned to full commit SHAs;
- `persist-credentials: false` on checkout;
- dispatch input passed through an environment variable and validated before
  use;
- separate read-only build and write-only release jobs;
- pinned dynamod and neomake revisions;
- bounded job timeouts and `concurrency` that does not cancel an in-progress
  release.

## Optional checksum signing

The `Sign checksums (optional)` step runs when the repository secret
`RELEASE_GPG_PRIVATE_KEY` is configured. If `RELEASE_GPG_PASSPHRASE` is also
set, it is used for a loopback GPG signing operation. Without the key secret,
the workflow logs a warning and publishes only `SHA256SUMS`.

To enable signing, configure the release key as `RELEASE_GPG_PRIVATE_KEY`
(ASCII-armored private key) and, if needed, `RELEASE_GPG_PASSPHRASE` in the
repository or organization secrets. Publish the corresponding public key so
users can verify `SHA256SUMS.asc`.

## Post-release verification

Download the ISO and checksum files, then verify:

```sh
sha256sum -c SHA256SUMS
# If SHA256SUMS.asc is attached:
gpg --verify SHA256SUMS.asc SHA256SUMS
```

Check `/etc/eclipse-build-info` on the image or after boot for the Eclipse
version, source commit, dynamod revision, Void date, rootfs SHA-256, and
installer kind.

## Known limitations

- There is no signed checksum unless release signing secrets are configured.
- There is no Eclipse package repository or upgrade path for dynamod yet
  (L1/L2, M5).
- Releases contain an x86_64 ISO only; ARM is roadmap work (P3/M7).
- Release notes are generated from commit subjects. Write clear commit
  subjects and keep the changelog current.

Organization release responsibilities are described in the
[maintainer guide](https://github.com/TheCodeVerseHub/.github/blob/main/MAINTAINER_GUIDE.md).
