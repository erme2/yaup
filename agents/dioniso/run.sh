#!/bin/bash
# Dioniso, the hourly frontend agent for the Sweegly board: runs headless Claude Code in the Yaup workspace on one ticket.
# Started by its crontab line (see crontab.line, installed by agents/install.sh). Logs in ~/.dioniso/logs.
# Holds its own lock (~/.dioniso/run.lock), so a long run skips its own next slot. Efesto has its own lock: the prompts keep the two out of each other's repositories.
set -u
HERE="$HOME/.dioniso"
WORKSPACE="__WORKSPACE__"
LOGS="$HERE/logs"
LOCK="$HERE/run.lock"
mkdir -p "$HERE"
export AGENT_RUNNER=Claude
export PATH="$HOME/.local/bin:/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
# Shell guard: a git wrapper first on PATH refuses commands that switch or discard work in the
# shared checkouts under repos/, including inside compound commands (cd ... && git checkout),
# which the command allowlist cannot match.
mkdir -p "$HERE/bin"
sed "s#__WORKSPACE__#$WORKSPACE#g" > "$HERE/bin/git" <<'GITSHIM'
#!/bin/bash
# Refuses checkout, switch, stash, reset, clean, restore, pull and rebase in the shared checkouts.
real=""
for candidate in /usr/bin/git /opt/homebrew/bin/git /usr/local/bin/git; do
  if [ -x "$candidate" ]; then real="$candidate"; break; fi
done
[ -n "$real" ] || { echo "git shim: no git found" >&2; exit 127; }
args=("$@")
n=${#args[@]}
dir="$PWD"
sub=""
config_args=()
i=0
# Skip git's global options wherever they come before the subcommand; -C moves the directory.
while [ $i -lt $n ]; do
  a="${args[$i]}"
  case "$a" in
    -C) i=$((i+1)); next="${args[$i]-}"; case "$next" in /*) dir="$next" ;; *) dir="$dir/$next" ;; esac ;;
    -C?*) next="${a#-C}"; case "$next" in /*) dir="$next" ;; *) dir="$dir/$next" ;; esac ;;
    --work-tree) i=$((i+1)); dir="${args[$i]-}" ;;
    --work-tree=*) dir="${a#--work-tree=}" ;;
    --git-dir) i=$((i+1)); g="${args[$i]-}"; dir="${g%/.git}" ;;
    --git-dir=*) g="${a#--git-dir=}"; dir="${g%/.git}" ;;
    -c) i=$((i+1)); config_args+=("-c" "${args[$i]-}") ;;
    -c?*) config_args+=("-c" "${a#-c}") ;;
    --config-env) i=$((i+1)); config_args+=("--config-env" "${args[$i]-}") ;;
    --config-env=*) config_args+=("$a") ;;
    --namespace|--exec-path|--super-prefix) i=$((i+1)) ;;
    -*) ;;
    *) sub="$a"; break ;;
  esac
  i=$((i+1))
done
# Resolve a Git alias (alias.co = checkout) to the command it runs; a shell alias (!...) is treated as mutating.
eff="$sub"
if [ -n "$sub" ]; then
  alias_val=$(cd "$dir" 2>/dev/null && "$real" "${config_args[@]}" config --get "alias.$sub" 2>/dev/null) || alias_val=""
  if [ -n "$alias_val" ]; then
    case "$alias_val" in
      !*) eff="!shell" ;;
      -*) eff="!shell" ;;
      *) eff="${alias_val%% *}" ;;
    esac
  fi
fi
case "$eff" in
  checkout|switch|stash|reset|clean|restore|pull|rebase|!shell)
    abs=$(cd "$dir" 2>/dev/null && pwd -P) || abs="$dir"
    case "$abs" in
      __WORKSPACE__/repos/*)
        echo "git shim: '$sub' is not allowed in the shared checkout $abs; work in your own worktree (see Worktrees)." >&2
        exit 1 ;;
    esac ;;
esac
exec "$real" "$@"
GITSHIM
chmod +x "$HERE/bin/git"
export PATH="$HERE/bin:$PATH"
# Node from nvm's default version when nvm is installed: Homebrew's node breaks when Homebrew upgrades a library it links.
if [ -s "$HOME/.nvm/nvm.sh" ]; then
  nvm_node=$(bash -c '. "$HOME/.nvm/nvm.sh" --no-use && nvm which default' 2>/dev/null)
  [ -x "$nvm_node" ] && export PATH="$(dirname "$nvm_node"):$PATH"
fi
# Claude login under cron: the long-lived token from setup-token, in a 600 file outside the repo.
if [ -r "$HOME/.config/yaup/claude-token" ]; then export CLAUDE_CODE_OAUTH_TOKEN="$(cat "$HOME/.config/yaup/claude-token")"; fi
mkdir -p "$LOGS"
stamp=$(date +%Y-%m-%d_%H%M)
log="$LOGS/$stamp.log"

notify() { /usr/bin/osascript -e "display notification \"${2//\"/\'}\" with title \"Dioniso\" subtitle \"${1//\"/\'}\"" >/dev/null 2>&1 || true; }

# One Dioniso run at a time: a long ticket can take more than an hour.
. "$WORKSPACE/agents/lib/lock.sh" 2>/dev/null || { echo "$(date) $WORKSPACE not mounted, skipping" >> "$LOGS/skipped.log"; exit 0; }
if ! acquire_lock "$LOCK"; then
  echo "$(date) previous run still holds the lock, skipping" >> "$LOGS/skipped.log"
  exit 0
fi
trap 'release_lock "$LOCK"' EXIT

if [ ! -d "$WORKSPACE/repos" ]; then
  echo "$(date) $WORKSPACE not mounted, skipping" >> "$LOGS/skipped.log"
  exit 0
fi
cd "$WORKSPACE" || exit 1

ALLOWED=(
  Read Edit Write Glob Grep
  "Bash(git:*)" "Bash(gh:*)" "Bash(php:*)" "Bash(composer:*)" "Bash(vendor/bin/*)" "Bash(./bash/*)"
  "Bash(npm:*)" "Bash(npx:*)" "Bash(swift:*)" "Bash(node:*)" "Bash(python3:*)" "Bash(docker:*)" "Bash(bin/yaup:*)"
  "Bash(ls:*)" "Bash(cat:*)" "Bash(head:*)" "Bash(tail:*)" "Bash(grep:*)" "Bash(find:*)" "Bash(sed:*)"
  "Bash(wc:*)" "Bash(sort:*)" "Bash(diff:*)" "Bash(jq:*)" "Bash(mkdir:*)" "Bash(cp:*)" "Bash(mv:*)"
  "Bash(touch:*)" "Bash(echo:*)" "Bash(printf:*)" "Bash(test:*)" "Bash(cd:*)" "Bash(pwd)" "Bash(date:*)"
  "Bash(export:*)" "Bash(sleep:*)" "Bash(figcraft-cli:*)"
  "Bash(local/test-stack/browser-stack.sh:*)" "Bash(./local/test-stack/browser-stack.sh:*)" "Bash(repos/deploy/local/test-stack/browser-stack.sh:*)"
  "Skill"
  "mcp__claude_ai_Slack__slack_send_message"
  "mcp__claude_ai_Figma__whoami" "mcp__claude_ai_Figma__get_figma_skill" "mcp__claude_ai_Figma__create_session" "mcp__claude_ai_Figma__search_design_system" "mcp__claude_ai_Figma__get_libraries" "mcp__claude_ai_Figma__get_design_context" "mcp__claude_ai_Figma__get_screenshot" "mcp__claude_ai_Figma__get_metadata" "mcp__claude_ai_Figma__get_variable_defs" "mcp__claude_ai_Figma__get_code_connect_map" "mcp__claude_ai_Figma__use_figma" "mcp__claude_ai_Figma__get_comments"
)

# Never switch, reset or stash in the shared checkouts under repos/: the owner works there.
DENIED=(
  "Skill(ponytail-task-to-pr)"
  "Bash(git checkout:*)" "Bash(git switch:*)" "Bash(git stash:*)" "Bash(git reset:*)" "Bash(git clean:*)"
  "Bash(git restore:*)" "Bash(git pull:*)" "Bash(git rebase:*)" "Bash(git branch -D:*)" "Bash(git push --force:*)"
  "Bash(git -C * checkout:*)" "Bash(git -C * switch:*)" "Bash(git -C * stash:*)" "Bash(git -C * reset:*)"
  "Bash(git -C * clean:*)" "Bash(git -C * restore:*)" "Bash(git -C * pull:*)" "Bash(git -C * rebase:*)"
  "Bash(git -C * push --force:*)"
)
STARTED=$(date +%s)
RUN_NOTE="Run started at epoch $STARTED. End the last Slack message you send in this run with ' (took Xm Ys)', where the time is the output of date +%s minus $STARTED."
claude -p "$(cat "$HERE/prompt.md")

$RUN_NOTE" \
  --model claude-sonnet-5-5 --effort medium \
  --allowedTools "${ALLOWED[@]}" \
  --disallowedTools "${DENIED[@]}" \
  --output-format json > "$log.json" 2> "$log"
status=$?

report=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("result",""))' "$log.json" 2>/dev/null)
printf '%s\n' "$report" >> "$log"
first=$(printf '%s\n' "$report" | head -1 | cut -c1-200)

# Independent review: when the run opened or updated a PR, hand it to Codex (IRA) in the background,
# so the review starts now instead of at Athena's next pass. ira.sh then hands findings to Claude (C-F)
# or tells the owner the PR is ready to merge. Detached, so this run's lock is released.
pr_link=$(printf '%s\n' "$first" | sed -n 's#^PR:[[:space:]]*\(https://github.com/[^[:space:]]*/pull/[0-9]*\).*#\1#p')
if [ -n "$pr_link" ]; then
  echo "$(date) starting Codex IRA on $pr_link (logs in ~/.yaup/ira)" >> "$log"
  nohup "$WORKSPACE/agents/lib/ira.sh" "$pr_link" > /dev/null 2>&1 < /dev/null &
  disown
fi

if [ $status -ne 0 ] || [ -z "$first" ]; then
  notify "Run failed" "Exit $status. See $log"
else
  case "$first" in
    PR:*) notify "PR opened" "$first" ;;
    NEEDS\ INPUT:*) notify "Needs your answer" "$first" ;;
    STOPPED:*) notify "Stopped" "$first" ;;
    *) notify "Run finished" "$first" ;;
  esac
fi
