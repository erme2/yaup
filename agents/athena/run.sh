#!/bin/bash
# Athena, the independent PR reviewer: runs headless Codex (codex exec) in the Yaup workspace every 20 minutes from 09:00 through 21:00 local time.
# Started by its launchd job (local.yaup.athena). Logs in ~/.athena/logs. Reviews open pull requests and posts findings; never fixes.
set -u
HERE="$HOME/.athena"
WORKSPACE="__WORKSPACE__"
LOGS="$HERE/logs"
LOCK="$HERE/run.lock"
export AGENT_RUNNER=Codex
export PATH="$HOME/.local/bin:/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
# Node from nvm's default version when nvm is installed: Homebrew's node breaks when Homebrew upgrades a library it links.
if [ -s "$HOME/.nvm/nvm.sh" ]; then
  nvm_node=$(bash -c '. "$HOME/.nvm/nvm.sh" --no-use && nvm which default' 2>/dev/null)
  [ -x "$nvm_node" ] && export PATH="$(dirname "$nvm_node"):$PATH"
fi
mkdir -p "$LOGS"
stamp=$(date +%Y-%m-%d_%H%M)
log="$LOGS/$stamp.log"

# One run at a time.
. "$WORKSPACE/agents/lib/lock.sh" 2>/dev/null || { echo "$(date) $WORKSPACE not mounted, skipping" >> "$LOGS/skipped.log"; exit 0; }
if ! acquire_lock "$LOCK"; then
  echo "$(date) previous run still going, skipping" >> "$LOGS/skipped.log"
  exit 0
fi
trap 'release_lock "$LOCK"' EXIT

if [ ! -d "$WORKSPACE" ]; then
  echo "$(date) $WORKSPACE not mounted, skipping" >> "$LOGS/skipped.log"
  exit 0
fi
cd "$WORKSPACE" || exit 1

# GitHub's connected MCP integration cannot access every private repository.
# Give gh the owner's sweegly token from Keychain so private PRs are discoverable.
if ! GH_TOKEN="$(/usr/bin/security find-generic-password -a sweegly -s codex-ermes-gh-token -w 2>/dev/null)" || [ -z "$GH_TOKEN" ]; then
  echo "$(date) sweegly GitHub token unavailable from Keychain" >> "$LOGS/skipped.log"
  exit 1
fi
export GH_TOKEN

# Workspace-write so the review worktrees and the review comment can be written; network so gh can reach GitHub.
codex exec \
  -C "$WORKSPACE" \
  -s workspace-write \
  -c 'sandbox_workspace_write.network_access=true' \
  --skip-git-repo-check \
  -o "$log.last" \
  "$(cat "$HERE/prompt.md")" > "$log" 2>&1
status=$?

# Codex has no Slack connector. Post its final IRA report through the same bot
# helper Ermes uses, while keeping the full transcript in the local run log.
slack_status=0
if [ -s "$log.last" ]; then
  {
    printf ':envelope: *Athena IRA report*\n'
    cat "$log.last"
  } | python3 "$WORKSPACE/agents/lib/slack_post.py" channel >> "$log" 2>&1
  slack_status=$?
else
  echo "$(date) no final report to send to Slack" >> "$log"
  slack_status=1
fi

echo "$(date) run finished (Codex exit $status, Slack exit $slack_status)" >> "$log"
[ "$status" -ne 0 ] && exit "$status"
exit "$slack_status"
