# Imported skills

Skills copied or vendored from other projects. Each entry gives the original link, the licence and what Yaup changed. Where the licence allows, skills are adapted to Yaup's core rules (for example human-driven Git); the original credit stays in the skill.

## unslop

- Original: https://github.com/heydamir/unslop, by Damir Sokolovsky
- Licence: CC BY 4.0
- Where: `skills/unslop/` (copied at upstream commit `896748a`)
- Use: say `unslop` on a screen of a website in a registered checkout under `repos/`. The agent audits, proposes a direction in the plan, and edits only after the plan is approved.
- Modifications: listed in `skills/unslop/NOTICE.md`. In short: plan approval before edits, no Git, no package installs, no paid or external calls without approval, story video removed.
- Needs nothing installed. `scripts/snapshot.mjs` (unmodified) is optional and needs Playwright already present.

## design-taste-frontend

- Original: https://github.com/Leonxlnx/taste-skill (folder `skills/taste-skill`)
- Licence: not recorded here yet
- Where: vendored by `skills/install-external.sh` at a pinned commit, unmodified, not committed to this repository.

## ponytail

- Original: https://github.com/DietrichGebert/ponytail, by Dietrich Gebert
- Licence: MIT
- Where: vendored by `skills/install-external.sh` at pinned commit `c01848810e995f356b91dfcf5d1d24fa8c5dda67`, unmodified, not committed to this repository. Installed skills: `ponytail`, `ponytail-audit`, `ponytail-review`, `ponytail-task-to-pr`.
- Not installed: the hooks and the band UI (they write to `~/.config/ponytail/`).
- `ponytail-task-to-pr` is a deliberate exception to the human-driven Git rule: it pushes, opens PRs and resolves review threads on GitHub. It is kept for agent-development work. It has `disable-model-invocation: true`, so it runs only when a human types `/ponytail-task-to-pr`, and the unattended Efesto and Dioniso runners deny it (`Skill(ponytail-task-to-pr)`). It is installed for Claude only: Codex (IRA and Athena run it unattended) has no such block, so the installer does not link it into `~/.codex/skills`.
