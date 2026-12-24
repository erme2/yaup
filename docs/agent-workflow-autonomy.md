# Agent Workflow Autonomy

Yaup workflow shortcuts are explicit delegation boundaries for registered Yaup repositories. They let agents perform routine GitHub and Git workflow steps without repeated confirmation while keeping high-risk actions manual.

This policy is tool-neutral. Agents may use the GitHub CLI, GitHub MCP tools, or another available GitHub integration when it provides the same scoped operation. Prefer narrow, auditable capabilities over broad shell or account-wide grants.

Autonomy applies only to repositories registered with this Yaup installation unless the human explicitly extends scope for a specific task.

`erme2/omango` is registered in `config/repositories.yaml` (since the owner onboarded Omango tickets for Efesto and Dioniso), so the shortcuts in this policy, including `C-F` started by the IRA hand-off, apply to it like any other registered repository.

## Always Allowed After Shortcut Invocation

After a human invokes `jump on`, `R4R`, `IR`, `L8P`, or `C-F` for a Yaup ticket or pull request, agents may inspect related GitHub and Git state without asking again:

- Read issues, pull requests, comments, reviews, labels, milestones, project items, workflow runs, and check results.
- Fetch remote refs and inspect branch, commit, and diff state.
- Use `/private/tmp` for scratch artifacts and isolated review worktrees when the workflow permits review worktrees.
- Add missing labels, project entries, or milestones when doing so is necessary to complete the invoked workflow.

## `jump on`

`jump on` authorizes local implementation in the main registered checkout only:

- Assign the issue to the human owner when possible.
- Move the project item to `In progress`.
- Update the main checkout to latest `main` when that can be done without overwriting unrelated work.
- Create and switch to a ticket branch from `main`.
- Implement the scoped change locally.
- Run appropriate validation.

`jump on` does not authorize commits, pushes, pull requests, PR approvals, merges, issue closure, force pushes, branch deletion, destructive filesystem commands, or worktree use. If the main registered checkout is unavailable or unsafe, ask before using a worktree or any other deviation.

## `R4R`

`R4R` means the human has reviewed local ticket work and authorizes publication for review:

- Stage only files that belong to the current ticket.
- Commit intended changes.
- Push the ticket branch.
- Create or update pull requests.
- Link the issue and include summary, validation, risks, and follow-up notes.
- Move the project item to `In review`.
- Check CI and report status. If GitHub did not run it for billing, run the PR's CI locally and post the Local CI record (`playbooks/ci-billing.md`).

`R4R` does not authorize PR approval, merging, force pushing, branch deletion, destructive filesystem commands, production access, secrets disclosure, repository settings changes, branch-protection changes, global dependency installation, or unrelated publication.

## `C-F`

`C-F` authorizes checking the named PR comments and fixing the valid ones:

- Read the named comments and check each claim against the current code.
- Fix only comments that are valid and in scope, on the existing PR branch, with validation proportional to the fix.
- Commit and push fixup commits to the PR branch.
- Reply on the PR to every named comment: fixed (with the commit), deferred (with the reason and where it is going), or not valid (with the evidence).

`C-F` does not authorize resolving threads, PR approval, merging, force pushing or rebasing published history, branch deletion, issue closure, creating tickets unless asked, or scope expansion.

## `just do`

`just do <ticket>` runs `jump on` and then `R4R` in one go, without the human review stop. It authorizes the `jump on` actions and the `R4R` actions, and nothing else. It stops before committing or opening the PR when validation fails, when the ticket is blocked, or when the change needs a decision or falls outside the ticket's scope.

`just do` does not authorize PR approval, merging, enabling auto-merge, resolving threads, closing issues, moving items to `Done`, force pushing, branch deletion, settings or secrets changes, production access, or creating tickets.

## `IR`

`IR` authorizes independent review and posting the result:

- Inspect the pull request, linked issue, diff, surrounding code, tests, CI, prior comments, and prior reviews.
- Use an isolated review worktree under `/private/tmp` when useful.
- Run focused or broader validation when it materially improves confidence.
- Post the review result to the pull request, including a clean "no findings" result.

`IR` does not authorize implementing fixes, PR approvals, merging, force pushing, branch deletion, issue closure, or marking project items done. If GitHub blocks a formal review action, post the same result as a comment.

Athena's configured PR review list includes `erme2/omango`, using `repos/omango` as the source for isolated review worktrees.

## `IRA`

An explicit `IRA <pr-or-ticket>` invocation authorizes an independent IR-style review **and** a formal approval of the named PR if it is clean. This applies to any repository in the request that the independent reviewer can normally review; it does not grant GitHub access. A separate confirmation is not needed for that approval. Plain `IR` remains review only: approval is human-owned.

Approval requires a non-draft open PR, a reviewer other than its author, no unresolved actionable findings, and passing relevant validation on the exact current head against the current base. Use passing CI or appropriate local checks. When CI fails, check why: if GitHub did not start the job for billing, run the PR's CI locally as `playbooks/ci-billing.md` describes, post the Local CI record, and decide the approval on that result (the approval names the record). A genuine test failure is not an infrastructure non-run. Verify the formal approval is recorded on the tested commit. If the approval is rejected, report the reason and use the permitted comment handoff, not another identity or path to bypass the restriction.

The owner separately authorizes **Athena's scheduled runs** to do the same formal clean review on every repository in Athena's configured review list, without a separate IRA invocation. This grants no repository access, settings change, merge, or deployment permission. No other agent or unattended workflow inherits this authorization.

## Scheduled merges by Efesto and Dioniso

The owner separately authorizes Efesto and Dioniso to merge their own agent-labelled PRs within their configured repositories after Athena (`sweegly`) formally approves the exact current head against the current base. Require an open non-draft conflict-free PR, no pending changes-requested review or unresolved actionable discussion, and satisfied required checks and GitHub protections. Re-check the current head/base before merging, use the normal merge-commit action with an expected head, and confirm the resulting merge. Do not enable auto-merge, delete branches, use an admin override, or bypass a blocked check, including a billing-only check that GitHub still requires. A comment or stale approval is not enough. Athena does not merge; other agents do not inherit this authorization.

## `L8P`

`L8P` authorizes the loop after a pull request exists:

- Run an IR-style review pass.
- Implement only fixes for actionable review findings on the existing PR branch.
- Run validation proportional to the fix.
- Commit and push fixup commits.
- Repeat until no actionable findings remain or a stopping condition is reached.

`L8P` does not authorize PR approval, merging, force pushing or rebasing published history, branch deletion, production access, secrets disclosure, or scope expansion.

## After Manual Merge

After a human manually merges or closes a pull request, agents may update linked Yaup project items to `Done` and verify issue closure when the merge or closure already performed that action. Branch deletion remains manual or automation-owned, preferably handled by GitHub Actions.

## Ask First

Ask before any operation not explicitly allowed above. The default for unspecified actions is manual confirmation.

Always ask before:

- Approving a pull request outside explicit IRA or Athena's owner-authorized scheduled scope above.
- Merging a pull request outside the authorized scheduled Efesto or Dioniso workflow above.
- Force pushing or rewriting history.
- Deleting branches.
- Closing issues outside normal linked-PR merge closure.
- Running destructive filesystem commands.
- Accessing production systems.
- Reading, printing, moving, or disclosing secrets.
- Changing repository settings or branch protection.
- Installing dependencies globally.
