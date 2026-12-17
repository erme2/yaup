# Yaup agents

The agents that run unattended on the owner's Mac, kept here so they can be reviewed, versioned and reinstalled. Efesto, Dioniso and Zeus run on Claude (`claude -p`); Ermes, Crono and Athena run on Codex (`codex exec`). Codex has no Slack connector, so Ermes and Crono post through `agents/lib/slack_post.py` and keep what they already sent in `~/.<name>/sent.log`.

| Agent | Role | Schedule (local time) | Folder |
|---|---|---|---|
| Efesto | Backend developer: REST API, database, data structures. Takes the next backend ticket in Next in line (pane, sweegly-data, deploy), then from the Omango board (project 17, `role: backend` only), and runs `just do` | every hour at :00 | `agents/efesto` |
| Dioniso | Frontend and design developer: UI, components, `.figcraft` design files. Takes the next frontend ticket, Omango board (project 17, `website/` only) first, then Sweegly's Next in line (Latte, sweegly, sweegly-home), and runs `just do` | every hour at :30 | `agents/dioniso` |
| Zeus | Deploys new tags of pane, latte and sweegly to dev | every hour at :10 | `agents/zeus` |
| Ermes | Unblocks, re-prioritises and refills Next in line for both developers | 08:00, 12:00 and 18:00 | `agents/ermes` |
| Crono | Morning digest: sends the w-next snapshot and the blockers that need the owner, with a prompt for each | every day at 07:00 | `agents/crono` |
| Athena | Runs IRA on open PRs in registered repos plus explicitly scoped Omango, approves clean PRs and requests changes for actionable findings as `sweegly`, never fixes | every 20 minutes from 09:00 through 21:00 local time, launchd job from `crontab.line`, run by Codex | `agents/athena` |

Apollo (PR merge and fix pass) lives in `bin/apollo` and `skills/apollo`. Athena's prompt and runner live in `agents/athena/`. She runs on Codex (`codex exec`); the installer schedules her like the others.

Efesto and Dioniso both use the `just do` skill. They share the checkouts under `repos/` but each has its own lock (`~/.efesto/run.lock`, `~/.dioniso/run.lock`), so they can run at the same time. Neither touches a repository where the other has an item In Progress. Apollo takes both locks while it merges. A ticket belongs to a developer by its `role:` label (`role: backend` or `role: frontend`), or else by its repository.

## Layout

Each agent folder has:
- `prompt.md`: the instructions it runs with;
- `run.sh`: the wrapper the launchd job starts. It takes a lock, runs `claude -p` (Efesto, Dioniso, Zeus) or `codex exec` (Ermes, Crono, Athena), and writes logs under `~/.<name>/logs`;
- `crontab.line`: the schedule, in crontab notation (minute, hour, then `* * *`; lists, ranges and `*/N` work; several lines are allowed).

Files contain placeholders (`__WORKSPACE__`, `__SLACK_OWNER_DM__`, `__SLACK_CHANNEL__`, `__HOME__`). `install.sh` fills them in from a local config.

Each agent runs from its own launchd job (`local.yaup.<name>`), written by `install.sh` from `crontab.line`. launchd runs in the logged-in session, so the jobs can use the Keychain logins that cron can't reach. The installer is macOS-only.

Mac notes: a run missed while the Mac sleeps starts when it wakes. `run.sh` sets its own PATH and logs to `~/.<name>/logs`.

## Install

1. Copy `agents/config.example.env` to `~/.config/yaup/agents.env` and fill it in. Keep that file out of the repo.
2. Preview the rendered files without installing:
   `AGENTS_DRY_RUN=1 AGENTS_OUT=/tmp/agents-preview agents/install.sh all`
3. Install one agent or all of them:
   `agents/install.sh efesto` or `agents/install.sh all`

The install copies the rendered prompt and runner into `~/.<name>` and replaces that agent's launchd job. It also removes the agent's old crontab block, if there is one.

## Changing an agent

Edit the file in its folder, open a PR, and run `install.sh` on each machine after the merge. Live runs read `~/.<name>/prompt.md` when they start, so a change applies from the next run.

## Notes

- Nothing here holds a secret. The agents use the owner's `gh` login. Ermes and Crono post to Slack through `agents/lib/slack_post.py`, which reads the bot token from `~/.config/yaup/slack-token` (chmod 600, outside the repo). See "Slack bot token" in `docs/agents-install-and-run.md` for setup.
- The repo is public, so keep personal IDs and paths out of these files. Put them in the local config.
- A run that finds the previous run still holding its lock exits without posting. The wrapper logs the skip in `logs/skipped.log`.
