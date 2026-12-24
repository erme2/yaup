# CI failure

Identify the failing check and its first causal error. Distinguish product defects, test defects, infrastructure failures, and flaky behavior. Propose a fix and wait for approval; do not weaken CI to make it pass.

If the job never started because GitHub Actions is out of credits (billing), it is not a test result: follow `playbooks/ci-billing.md` to run the same checks locally.
