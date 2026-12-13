#!/bin/bash
# Runs a Codex IRA review on one pull request, then hands the result off (see ira_followup.sh).
# Usage: agents/lib/ira.sh <pr-url>
# Started in the background by the Efesto and Dioniso runners and by the just-do skill. Logs in ~/.yaup/ira/.
set -u
pr="${1:?usage: ira.sh <pr-url>}"
LIB="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE="$(cd "$LIB/../.." && pwd)"
LOGS="$HOME/.yaup/ira"
mkdir -p "$LOGS"
export PATH="$HOME/.local/bin:/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
log="$LOGS/$(date +%Y-%m-%d_%H%M%S)-$(printf '%s' "$pr" | sed 's#https://github.com/##; s#[^A-Za-z0-9]#-#g').log"

command -v codex >/dev/null 2>&1 || { echo "$(date) codex not found, IRA skipped for $pr" >> "$log"; exit 1; }
if ! GH_TOKEN="$(/usr/bin/security find-generic-password -a sweegly -s codex-ermes-gh-token -w 2>/dev/null)" || [ -z "$GH_TOKEN" ]; then
  echo "$(date) GitHub token unavailable from Keychain, IRA skipped for $pr" >> "$log"
  exit 1
fi
export GH_TOKEN

# At most MAX_ROUNDS reviews in one automatic IRA/C-F loop, so the two can't loop on each other forever.
# ira_followup.sh sets IRA_CHAIN=1 when it starts the next round; any other start (an agent's runner,
# just do, a C-F you asked for) begins a fresh loop and resets the count.
MAX_ROUNDS="${IRA_MAX_ROUNDS:-3}"
key=$(printf '%s' "$pr" | sed 's#https://github.com/##; s#[^A-Za-z0-9]#-#g')
rounds_file="$LOGS/rounds-$key"
if [ "${IRA_CHAIN:-0}" = 1 ]; then rounds=$(cat "$rounds_file" 2>/dev/null || echo 0); else rounds=0; fi
if [ "$rounds" -ge "$MAX_ROUNDS" ]; then
  echo "$(date) $pr already had $rounds IRA rounds in this automatic loop, stopping and telling the owner" >> "$log"
  printf ':mag: IRA and C-F went %s rounds on %s and it still has findings. Over to you.\n' "$rounds" "$pr" | python3 "$LIB/slack_post.py" dm >> "$log" 2>&1
  exit 0
fi
echo $((rounds + 1)) > "$rounds_file"
echo "$(date) IRA round $((rounds + 1)) on $pr" >> "$log"
# Review-only: Codex can write only in a disposable folder, never in the Yaup workspace or its checkouts.
# It can still read the workspace, and needs network for gh and git fetch.
scratch="$(mktemp -d /private/tmp/yaup-ira.XXXXXX)"
codex exec -C "$scratch" -s workspace-write \
  -c 'sandbox_workspace_write.network_access=true' --skip-git-repo-check \
  -o "$log.last" "IRA $pr

The Yaup workspace is $WORKSPACE: read its AGENTS.md and docs/agent-workflow-autonomy.md. It is read-only for you; do not try to write there.
Your writable folder is $scratch. Check out the PR there, for example: git clone --shared $WORKSPACE/repos/<repo> $scratch/<repo>, then fetch and check out the PR head inside that clone. Never run git worktree add on a checkout under $WORKSPACE." >> "$log" 2>&1 < /dev/null
status=$?
rm -rf "$scratch"
echo "$(date) IRA finished (exit $status)" >> "$log"

# The hand-off runs here, outside Codex's sandbox: Claude and the Slack helper need files outside the workspace.
[ -s "$log.last" ] && "$LIB/ira_followup.sh" "$log.last" >> "$log" 2>&1
exit "$status"
