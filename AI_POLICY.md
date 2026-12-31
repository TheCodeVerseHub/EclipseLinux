# AI assistance policy

Eclipse Linux follows the [CodeVerse Hub AI assistance policy](https://github.com/TheCodeVerseHub/.github/blob/main/AI_POLICY.md).
This page summarizes how it applies to this repository. The organization policy
takes precedence if the two differ.


## Disclosure

- Disclose substantive AI assistance in pull requests, issues, and proposal
  drafts. Name the tool, identify what it generated or materially changed, and
  explain how you independently checked the result.
- Routine spelling or formatting correction does not need disclosure.
- The submitting human remains responsible for the change. You must be able to
  explain it and respond to review questions.

## Verification and evidence

- Read and understand every change before submitting it. Check facts, paths,
  commands, upstream sources, and edge cases against the repository.
- Run the checks that apply to your change and report their actual results.
  State clearly what you did not run or could not verify.
- Do not submit fabricated build logs, test results, release notes, citations,
  contributors, mentors, or compatibility claims.
- Do not claim that an issue, workflow, or build succeeded unless you observed
  the result.

## Privacy, secrets, and provenance

- Keep credentials, passwords, private keys, personal data, and private reports
  out of AI tools unless the organization has explicitly authorized that use.
- Never commit secrets or paste sensitive installer logs. Installer logs redact
  sensitive command output; keep it that way.
- Verify the provenance and license of borrowed code and assets, and preserve
  required notices.

## Scope of AI use here

AI assistance may help with code, tests, documentation, issue drafts, and
review preparation. It must not be used to:

- run destructive disk operations against a host machine,
- publish releases or push changes without human approval,
- invent contributor, maintainer, mentor, or GSoC commitments, or
- bypass the review and testing requirements in
  [CONTRIBUTING.md](CONTRIBUTING.md).

Maintainers may ask for clarification, verification, or a narrower diff, and may
close submissions that do not meet these rules. Repeated abuse is handled under
the organization [Code of Conduct](https://github.com/TheCodeVerseHub/.github/blob/main/CODE_OF_CONDUCT.md).
