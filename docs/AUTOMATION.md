# Automation: issue triage and project board

The triage workflow is `.github/workflows/issue-triage.yml` and the script is
`.github/scripts/issue-triage.mjs`. Tests live in
`.github/scripts/issue-triage.test.mjs`. The flow mirrors the CodeVerse Hub
triage bot used on other organization repositories.

## Issue labels

On a new issue the script adds a type label and a `Priority:` label when they
are missing. It only adds labels that exist in the repository. It reads the
issue title and body, including template prefixes such as `[Bug]:`, `[Feature]:`,
`bug:`, `docs:`, and `feat:`. Existing labels are never overwritten.

The repository has these triage labels:

- Type: `bug`, `enhancement`, `documentation`, `question`, `Feature`,
  `Refactor`, `UI Update`, `UX Update`, and `ui`.
- Priority: `Priority: Critical`, `Priority: High`, `Priority: Medium`, and
  `Priority: Low`.
- Participation: `good first issue` and `help wanted`.
- Status: `Status: Open`, `Status: In Progress`, `Status: Need Review`, and
  `Status: Blocked`.

Status labels on the issue itself:

| Event | Label change |
| --- | --- |
| Issue opened | Add `Status: Open` |
| Draft PR linked to the issue | Add `Status: In Progress`, remove other status labels |
| Ready-for-review PR linked (not draft) | Add `Status: Need Review`, remove other status labels |
| PR closed or merged, no other open PR | Reset status label based on assignment/open state |
| Issue closed | Remove managed status labels |
| `Status: Blocked` is present | Do not change anything |

`Status: Blocked` is manual. An organization member adds it by hand. The bot
never adds, removes, or overrides it.

## Project #6 statuses

The board Status field is matched case-insensitively, with aliases and small
typo tolerance (`In Progress`, `In review`/`In Review`/`Needs Review`, `Done`,
`Blocked`, `Ready`, `Triage`, `Open`). The expected Project #6 options are:

`Triage` -> `Open` -> `In Progress` -> `In review` -> `Done`, plus `Blocked`
(manual). `Ready` is optional. When `Triage` or `Ready` is missing, the script
falls back to `Open`. When `In review` is missing, it falls back to
`In Progress`.

The workflow logs a warning if an expected option is missing. It also skips
updates when the current board status is already `Blocked` (manual override),
and skips no-op writes. New issues are added to Project #6 when the workflow
has project access.

## Configuration

Repository variables:

- `PROJECT_NUMBER` = `6`.
- `PROJECT_OWNER` = `TheCodeVerseHub`.

Optional repository variables: `PROJECT_TITLE`. The workflow also uses `6` and
`TheCodeVerseHub` as defaults if these variables are unset.

Secrets for Projects v2 sync (the workflow token cannot write organization
projects):

- `APP_CLIENT_ID` and `APP_PRIVATE_KEY` for a GitHub App with Issues write,
  Pull requests read, and Organization Projects write, or
- `PROJECT_TOKEN` as a fallback token with the same access.

Without these secrets the workflow still updates labels and prints a warning.
The organization owner must configure the GitHub App or token secrets; this
repository does not create or reconfigure the GitHub App.

## Behavior details

- Fresh state is fetched before writing, so stale webhook events cannot
  overwrite newer issue/PR state.
- Linked issue discovery reads `closingIssuesReferences` and the PR title/body.
  Cross-repository references are ignored.
- Multiple linked PRs are evaluated together: any open ready PR means
  `In review`; only draft PRs mean `In Progress`.
- An open issue is never moved to `Done` just because a PR is merged. `Done`
  requires the issue to be closed.
- Network errors and HTTP 429/5xx responses are retried up to 3 times with a
  short backoff.
- `workflow_dispatch` accepts `issue_number` and `dry_run`. With `dry_run`
  true, the script logs planned changes and makes no label or board changes.

## Run locally

```bash
node --test .github/scripts/issue-triage.test.mjs
DRY_RUN=true GITHUB_REPOSITORY=TheCodeVerseHub/EclipseLinux \
  GITHUB_EVENT_NAME=workflow_dispatch \
  GITHUB_EVENT_PATH=event.json node .github/scripts/issue-triage.mjs
```
