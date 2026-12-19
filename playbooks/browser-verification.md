# Browser verification

Use this playbook when a change needs a real browser check: UI, navigation, sign-in, or anything that
goes through Pane and Latte together (`browser-ui-verification` in `config/yaup.yaml`).

## Use the disposable stack

Run browser tests on the disposable stack from `erme2/deploy`, never on the shared dev containers:

```sh
<deploy>/local/test-stack/browser-stack.sh test --pane-dir=<pane checkout> --latte-dir=<latte checkout>
```

- `test` builds the images from those folders with `--no-cache`, starts Pane, MariaDB and Latte, runs
  Latte's `npm run test:browser`, then removes its own containers and volumes. The images stay.
- `up`, `status` and `down` do the same steps separately. `down` removes only this stack.
- Any checkout or worktree works. Nothing is mounted from it, so the stack never writes to it.
- A lock (`~/.yaup/browser-stack.lock`) keeps two agents off the stack at the same time.

## Never touch the shared dev stack

Do not run `docker compose up`, `down`, `--force-recreate` or `rm` on the shared Pane or Latte
compose projects (`pane`, `latte`) to run tests, and do not repoint `laravel-app` at another database.
Those containers serve the owner's and other agents' work. If a test needs a different database, use the
disposable stack.

## Report

Record the command, the exit code and the test names that passed in the pull request. If the stack could
not start, say so: do not mark the browser check as passing.
