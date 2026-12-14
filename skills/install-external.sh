#!/bin/bash
# Installs third-party skills for both Claude Code and Codex, pinned to a reviewed commit.
# Usage: skills/install-external.sh
# Each skill is checked out into vendor/skills/<name> (gitignored, too big to commit) and linked from
# ~/.claude/skills/<name> and ~/.codex/skills/<name>. A "claude-only" entry is not linked for Codex (and a
# link from an earlier run is removed). To update one, review the new commit, then change its pin.
set -euo pipefail
WORKSPACE="$(cd "$(dirname "$0")/.." && pwd)"
VENDOR="$WORKSPACE/vendor/skills"
mkdir -p "$VENDOR" "$HOME/.claude/skills" "$HOME/.codex/skills"

# name | repository | commit | folder inside the repository | optional "claude-only"
# claude-only: for skills that write to GitHub. Codex runs unattended (IRA, Athena) and has no way to
# deny one skill, so it must not find them at all.
SKILLS=(
  "design-taste-frontend|https://github.com/Leonxlnx/taste-skill.git|952435f63acece7d2fcb4b4d3c1786c1c43603e0|skills/taste-skill"
  "ponytail|https://github.com/DietrichGebert/ponytail.git|c01848810e995f356b91dfcf5d1d24fa8c5dda67|skills/ponytail"
  "ponytail-audit|https://github.com/DietrichGebert/ponytail.git|c01848810e995f356b91dfcf5d1d24fa8c5dda67|skills/ponytail-audit"
  "ponytail-review|https://github.com/DietrichGebert/ponytail.git|c01848810e995f356b91dfcf5d1d24fa8c5dda67|skills/ponytail-review"
  "ponytail-task-to-pr|https://github.com/DietrichGebert/ponytail.git|c01848810e995f356b91dfcf5d1d24fa8c5dda67|skills/ponytail-task-to-pr|claude-only"
)

for entry in "${SKILLS[@]}"; do
  IFS='|' read -r name repo commit folder scope <<< "$entry"
  checkout="$VENDOR/$name.git"
  if [ ! -d "$checkout/.git" ]; then
    git clone --quiet --filter=blob:none --no-checkout "$repo" "$checkout"
  fi
  git -C "$checkout" fetch --quiet origin "$commit"
  git -C "$checkout" sparse-checkout set "$folder"
  git -C "$checkout" checkout --quiet --detach "$commit"
  target="$checkout/$folder"
  [ -f "$target/SKILL.md" ] || { echo "no SKILL.md in $target" >&2; exit 1; }
  dirs=("$HOME/.claude/skills")
  if [ "$scope" = claude-only ]; then
    if [ -L "$HOME/.codex/skills/$name" ]; then rm "$HOME/.codex/skills/$name"; fi
  else
    dirs+=("$HOME/.codex/skills")
  fi
  for dir in "${dirs[@]}"; do
    link="$dir/$name"
    if [ -e "$link" ] && [ ! -L "$link" ]; then echo "skipped $link: a real folder is there" >&2; continue; fi
    ln -sfn "$target" "$link"
  done
  echo "installed $name at ${commit:0:7}"
done
