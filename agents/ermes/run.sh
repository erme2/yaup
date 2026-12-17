#!/bin/bash
# Ermes, the board agent, headless Codex (codex exec): unblocks tickets, re-prioritises and refills Next in line on the Sweegly board.
# Started by its launchd job (local.yaup.ermes) at 08:00, 12:00 and 18:00. Logs in ~/.ermes/logs.
set -u
HERE="$HOME/.ermes"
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
# Ermes uses her own GitHub token from the keychain. launchd runs in the login session, so the keychain is reachable (cron can't reach it).
if [ -z "${GH_TOKEN:-}" ]; then
  GH_TOKEN="$(/usr/bin/security find-generic-password -a sweegly -s codex-ermes-gh-token -w 2>/dev/null || true)"
  if [ -z "$GH_TOKEN" ]; then mkdir -p "$LOGS"; echo "$(date) no Ermes GitHub token in the keychain (codex-ermes-gh-token), skipping" >> "$LOGS/skipped.log"; exit 1; fi
  export GH_TOKEN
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


STARTED=$(date +%s)
RUN_NOTE="Your working folder is $HERE and the only place you can write to. The Yaup workspace is $WORKSPACE: read it and run its scripts with cd $WORKSPACE (nothing there can be changed). Run started at epoch $STARTED. End the last Slack message you send in this run with ' (took Xm Ys)', where the time is the output of date +%s minus $STARTED."
PROMPT="$(cat "$HERE/prompt.md")

$RUN_NOTE"
# ERMES_MESSAGE_ONLY=1 sends just the summary message to #sweegly: no board changes, no DMs, no starting line.
if [ "${ERMES_MESSAGE_ONLY:-0}" = "1" ]; then
  PROMPT="$PROMPT

## This run: message only

Skip steps 2a, 2, 3 and 4, the starting line, every DM and every board change. Read the board once, work out the summary message of Slack item 3 from the current state (the Ermes bullet says \`no changes (message-only run)\`), send only that one message to #sweegly, and report in one line."
fi

# The agent's only writable folder is its own ($HERE, for the sent.log it keeps); the Yaup workspace is readable but not writable.
# Network is on so gh and the Slack helper can reach their services. Slack goes through agents/lib/slack_post.py (Codex has no Slack connector).
codex exec \
  -C "$HERE" \
  -s workspace-write \
  -c 'sandbox_workspace_write.network_access=true' \
  --skip-git-repo-check \
  -o "$log.last" \
  "$PROMPT" > "$log" 2>&1
status=$?

echo "$(date) run finished (exit $status)" >> "$log"
exit "$status"
