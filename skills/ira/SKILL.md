---
name: ira
description: Perform an independent review of a pull request and approve it only when the review finds no actionable issues.
---

# IRA

Use this skill when the user says `IRA <pull-request>`, `IRA <ticket>`, or asks for the IRA review flow.

IRA follows the independent review workflow in the `ir` skill, with one change: when the review finds no actionable issues, approve the pull request. The user invoking IRA authorizes normal PR inspection and review submission, including approval in the clean-review case.

## Workflow

1. Identify the PR or, when given a ticket, find related open PRs across Yaup repositories.
2. Inspect the PR title, body, linked issue, branch, base, diff, surrounding code, tests, documentation, CI/check status, and prior comments/reviews.
3. Run focused validation when it materially improves confidence, and broader validation when risk or scope justifies it.
4. If there are actionable findings, post them on the PR with clear file/line context and do not approve. Do not implement fixes. Use a review action that communicates the findings; use `REQUEST_CHANGES` when changes are needed to address them, otherwise `COMMENT`.
5. When CI failed, check why. If GitHub did not start it for billing, run the PR's CI locally and post the Local CI record (`playbooks/ci-billing.md`) before deciding; a failing local step is an actionable finding, and a step that could not run is reported.
6. If there are no actionable findings and the checks passed (on GitHub, or locally per step 5), submit an `APPROVE` review that names the Local CI record when there is one, and clearly state that there are no findings.
7. If GitHub blocks a formal review action, post the same result as a PR comment and report that limitation.

## Boundaries

Do not implement fixes, merge, close the PR or issue, force-push, delete branches, or mark project items done. Approval is authorized only after completing the review and finding no actionable issues.

For Yaup-managed repositories, follow `docs/agent-workflow-autonomy.md` for the allowed autonomous actions and ask-first boundaries. Use `/private/tmp` for scratch files and isolated review worktrees when useful; do not modify implementation work during an IRA pass.

## Result lines and hand-off

End your final message with one result line per pull request you reviewed, each on its own line and nothing else on it:

- `FINDINGS: <comment-url>` when you posted actionable findings: the URL of the review or comment that holds them (for a review, `https://github.com/<owner>/<repo>/pull/<n>#pullrequestreview-<id>`). One line per comment if you posted several.
- `CLEAN: <pr-url>` when you approved with no findings.

`agents/lib/ira.sh` (which the developer agents and `just do` use to start IRA) reads these lines once you finish and hands off outside your sandbox. Findings go to Claude Code as `C-F <comment-urls>`, which checks and fixes them on the PR branch. A clean PR goes to the owner as a Slack DM with the PR link, to merge by hand. You don't run Claude or post to Slack yourself. If you were started some other way (for example interactively), tell the user to run `agents/lib/ira_followup.sh` with your final message to do the hand-off.
