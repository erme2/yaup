#!/bin/bash
# Hands an IRA result off: findings go to Claude Code as C-F, a clean review goes to the owner on Slack.
# Usage: agents/lib/ira_followup.sh <file-with-IRA-final-message>   (or - for stdin)
# Reads the result lines the IRA skill ends with:
#   FINDINGS: <comment-url>   -> one headless Claude run per PR: "C-F <comment-urls>", in a worktree
#   CLEAN: <pr-url>           -> Slack DM to the owner with the PR link, to merge by hand
# Each line is handled once (~/.yaup/ira/handled), so a repeated result doesn't repeat the hand-off.
set -u
src="${1:?usage: ira_followup.sh <file|->}"
LIB="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE="$(cd "$LIB/../.." && pwd)"
STATE="$HOME/.yaup/ira"
HANDLED="$STATE/handled"
. "$LIB/lock.sh"
mkdir -p "$STATE"
touch "$HANDLED"
export PATH="$HOME/.local/bin:/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"

lines=$(cat "$src" | sed -nE 's#^[[:space:]]*(FINDINGS|CLEAN):[[:space:]]*(https://github\.com/[^[:space:]]*).*#\1 \2#p')
[ -n "$lines" ] || { echo "$(date) no IRA result lines found, nothing to hand off"; exit 0; }

new_lines=""
while read -r kind url; do
  [ -n "$kind" ] || continue
  if grep -qxF "$kind $url" "$HANDLED"; then echo "$(date) already handled: $kind $url"; continue; fi
  new_lines="$new_lines$kind $url"$'\n'
done <<< "$lines"

# Clean reviews: tell the owner the PR is ready to merge.
printf '%s' "$new_lines" | while read -r kind url; do
  [ "$kind" = "CLEAN" ] || continue
  if printf ':mag: IRA approved %s with no findings. Ready for you to merge.\n' "$url" | python3 "$LIB/slack_post.py" dm; then
    echo "CLEAN $url" >> "$HANDLED"; echo "$(date) owner notified: $url"
  else
    echo "$(date) Slack DM failed for $url"
  fi
done

# Findings: one C-F run per pull request, with all of that PR's comment links.
prs=$(printf '%s' "$new_lines" | awk '$1=="FINDINGS"{print $2}' | sed -n 's#^\(https://github.com/[^/]*/[^/]*/pull/[0-9]*\).*#\1#p' | sort -u)
for pr in $prs; do
  links=$(printf '%s' "$new_lines" | awk -v p="$pr" '$1=="FINDINGS" && index($2, p)==1 {print $2}' | tr '\n' ' ')
  repo=$(printf '%s' "$pr" | cut -d/ -f5); n=$(printf '%s' "$pr" | cut -d/ -f7)
  lock="$STATE/cf-$repo-$n.lock"
  if ! acquire_lock "$lock"; then echo "$(date) C-F already running on $pr, skipped"; continue; fi
  if [ -r "$HOME/.config/yaup/claude-token" ]; then export CLAUDE_CODE_OAUTH_TOKEN="$(cat "$HOME/.config/yaup/claude-token")"; fi
  echo "$(date) C-F on $pr: $links"
  head_before=$(gh pr view "$pr" --json headRefOid -q .headRefOid 2>/dev/null)
  (
    cd "$WORKSPACE" || exit 1
    claude -p "C-F $links

You run unattended, started by Codex's IRA review. Follow skills/c-f/SKILL.md with one change: never work in the shared checkout repos/<repo> (the owner works there). Fetch the PR head and work in a worktree at $WORKSPACE/worktrees/c-f/$repo-$n, following the worktree rules in skills/apollo/SKILL.md, and push with git push origin HEAD:<head-branch> (fast-forward only). Sign every PR reply with a last line '— Claude (C-F)'. Skip the C-F step that starts IRA: the script that started you does that. Your final message is a short report." \
      --model claude-sonnet-5-5 --effort medium \
      --allowedTools Read Edit Write Glob Grep \
        "Bash(git:*)" "Bash(gh:*)" "Bash(php:*)" "Bash(composer:*)" "Bash(vendor/bin/*)" "Bash(./bash/*)" "Bash(./scripts/*)" \
        "Bash(npm:*)" "Bash(npx:*)" "Bash(node:*)" "Bash(swift:*)" "Bash(python3:*)" "Bash(bash -n:*)" "Bash(shellcheck:*)" \
        "Bash(ls:*)" "Bash(cat:*)" "Bash(head:*)" "Bash(tail:*)" "Bash(grep:*)" "Bash(find:*)" "Bash(sed:*)" \
        "Bash(wc:*)" "Bash(sort:*)" "Bash(diff:*)" "Bash(jq:*)" "Bash(mkdir:*)" "Bash(cd:*)" "Bash(pwd)" "Bash(test:*)" "Skill" \
      --disallowedTools \
        "Bash(git checkout:*)" "Bash(git switch:*)" "Bash(git stash:*)" "Bash(git reset:*)" "Bash(git clean:*)" \
        "Bash(git restore:*)" "Bash(git pull:*)" "Bash(git rebase:*)" "Bash(git branch -D:*)" "Bash(git push --force:*)" \
        "Bash(git -C * checkout:*)" "Bash(git -C * switch:*)" "Bash(git -C * stash:*)" "Bash(git -C * reset:*)" \
        "Bash(git -C * clean:*)" "Bash(git -C * restore:*)" "Bash(git -C * pull:*)" "Bash(git -C * rebase:*)" \
        "Bash(git -C * push --force:*)" "Bash(gh pr merge:*)" "Bash(gh pr review:*)"
  )
  cf_status=$?
  echo "$(date) C-F finished on $pr (exit $cf_status)"
  # Mark the links handled only when the run succeeded; a failed run leaves them for the next hand-off to retry.
  if [ "$cf_status" -eq 0 ]; then
    for l in $links; do echo "FINDINGS $l" >> "$HANDLED"; done
  else
    echo "$(date) C-F failed on $pr, links left unhandled for retry: $links"
  fi
  release_lock "$lock"
  # C-F's last step: when it pushed new code, Codex reviews the updated PR (ira.sh caps the rounds).
  head_after=$(gh pr view "$pr" --json headRefOid -q .headRefOid 2>/dev/null)
  if [ -n "$head_after" ] && [ "$head_after" != "$head_before" ]; then
    echo "$(date) C-F pushed $head_after, starting a new IRA on $pr"
    # IRA_CHAIN=1: this is the next round of the same loop, so ira.sh keeps counting instead of starting over.
    IRA_CHAIN=1 nohup "$LIB/ira.sh" "$pr" > /dev/null 2>&1 < /dev/null &
  else
    echo "$(date) C-F pushed nothing on $pr, no new IRA"
  fi
done
