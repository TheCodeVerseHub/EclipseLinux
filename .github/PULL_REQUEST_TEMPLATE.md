## Summary

Describe what this PR changes and why.

## Related

- Issue: #
- Roadmap gap / milestone: (for example `B2`, `M1`)

## Testing

Describe the commands you ran and their results. State clearly what you could
not run. Use disposable QEMU disks only; never run installer or partitioning
tests against a host disk.

- [ ] Shell scripts checked: `shellcheck scripts/build-rootfs.sh scripts/build-iso.sh scripts/test-qemu-smoke.sh scripts/eclipse-install scripts/eclipse-niri-session`
- [ ] Triage automation checked (if changed): `node --test .github/scripts/issue-triage.test.mjs`
- [ ] Installer checked (if changed): `cd eclipse-installer && cargo fmt --check && cargo clippy --all-targets --locked -- -D warnings && cargo test --locked`
- [ ] Build succeeded (if changed): `make iso` (requires pinned `dynamod/` and host tools)
- [ ] QEMU boot/install smoke checked (if changed): `make test-qemu-smoke` or a manual QEMU test on a disposable image
- [ ] Documentation links / Markdown checked (if docs changed)

Notes on test results and limits:

## AI disclosure

Per [AI_POLICY.md](../AI_POLICY.md), disclose substantive AI assistance: name the
tool, describe what it generated or materially changed, and explain how you
independently verified it. Write "None" if no substantive AI assistance was
used.

## Checklist

- [ ] I reviewed my own changes and can explain them.
- [ ] I updated docs / comments where needed.
- [ ] I did not include secrets, passwords, or private data.
- [ ] I verified claims and test results against the repository.
- [ ] I disclosed substantive AI assistance above, or stated none.
