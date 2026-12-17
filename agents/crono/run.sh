#!/bin/bash
# Crono, the morning board digest agent: sends the w-next snapshot and the blockers that need the owner.
# Started by its launchd job (local.yaup.crono) at 07:00 every day, headless Codex (codex exec). Logs in ~/.crono/logs.
set -u
HERE="$HOME/.crono"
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


STARTED=$(date +%s)
RUN_NOTE="Your working folder is $HERE and the only place you can write to. The Yaup workspace is $WORKSPACE: read it and run its scripts with cd $WORKSPACE (nothing there can be changed). Run started at epoch $STARTED. End the last Slack message you send in this run with ' (took Xm Ys)', where the time is the output of date +%s minus $STARTED."
PROMPT="$(cat "$HERE/prompt.md")

$RUN_NOTE"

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
