# Agent Workflow Autonomy

Yaup workflow shortcuts are explicit delegation boundaries for registered Yaup repositories. They let agents perform routine GitHub and Git workflow steps without repeated confirmation while keeping high-risk actions manual.

This policy is tool-neutral. Agents may use the GitHub CLI, GitHub MCP tools, or another available GitHub integration when it provides the same scoped operation. Prefer narrow, auditable capabilities over broad shell or account-wide grants.

Autonomy applies only to repositories registered with this Yaup installation unless the human explicitly extends scope for a specific task.

The human has explicitly extended Athena's independent PR review scope to `erme2/omango`. This is review-only: Omango remains outside `config/repositories.yaml`, Yaup implementation workflows, and Apollo's merge/fix scope. Athena may inspect Omango PRs and post the non-blocking review comments specified in `agents/athena/prompt.md`; this does not authorize implementation, ticket work, approval, or merge actions there.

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
- Check CI and report status.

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

For Athena only, the explicitly configured PR review list includes `erme2/omango`, using `repos/omango` as the source for isolated review worktrees. This extension grants only the inspection and review-posting actions above; it does not register Omango or extend any implementation, ticket, or Apollo workflow.

## `L8P`

`L8P` authorizes the loop after a pull request exists:

- Run an IR-style review pass.
- Implement only fixes for actionable review findings on the existing PR branch.
- Run validation proportional to the fix.
- Commit and push fixup commits.
- Repeat until no actionable findings remain or a stopping condition is reached.

`L8P` does not authorize PR approval, merging, force pushing or rebasing published history, branch deletion, production access, secrets disclosure, or scope expansion.

## `apollo`

`apollo` is the scheduled pass started by `bin/apollo` every 15 minutes, at :02, :17, :32 and :47, over open pull requests in the registered repositories. It is the one place an agent may merge without a human at the keyboard, so the rules are narrow:

- Merge a pull request only when its review decision is `APPROVED` by someone other than the author, every required check has passed, and no independent-reviewer finding is still open. Merge with `--squash`.
- Fix open findings with the `C-F` steps: valid and in-scope fixes only, validated, pushed to the PR branch, and replied to on the PR. Anything else gets a PR comment with the reason.
- Skip drafts. Switch a clean registered checkout to the PR's head branch before acting; skip a dirty checkout and report it.

`apollo` does not authorize approving, dismissing reviews, resolving threads, enabling auto-merge, deleting branches, force pushing, closing issues, moving project items to `Done`, changing settings or secrets, deploying, or creating tickets.

## After Manual Merge

After a human manually merges or closes a pull request, agents may update linked Yaup project items to `Done` and verify issue closure when the merge or closure already performed that action. Branch deletion remains manual or automation-owned, preferably handled by GitHub Actions.

## Ask First

Ask before any operation not explicitly allowed above. The default for unspecified actions is manual confirmation.

Always ask before:

- Approving a pull request.
- Merging a pull request (except under the `apollo` rules above, for approved pull requests only).
- Force pushing or rewriting history.
- Deleting branches.
- Closing issues outside normal linked-PR merge closure.
- Running destructive filesystem commands.
- Accessing production systems.
- Reading, printing, moving, or disclosing secrets.
- Changing repository settings or branch protection.
- Installing dependencies globally.
