#!/bin/sh
# Checks agents/lib/lock.sh: a free lock is taken, a live owner keeps it, a dead owner loses it. Run: sh tests/shell/lock-test.sh
set -u
WORKSPACE="$(cd "$(dirname "$0")/../.." && pwd)"
. "$WORKSPACE/agents/lib/lock.sh"
tmp="$(mktemp -d)"; trap 'kill "$live" 2>/dev/null; rm -rf "$tmp"' EXIT
fail=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1 (got $3, want $2)"; fail=1; fi; }

acquire_lock "$tmp/free"; check "free lock is taken" 0 $?
check "pid is written" "$$" "$(cat "$tmp/free/pid")"
release_lock "$tmp/free"; check "release removes it" 1 "$([ -d "$tmp/free" ] && echo 0 || echo 1)"

sleep 30 & live=$!
mkdir "$tmp/busy"; echo "$live" > "$tmp/busy/pid"
acquire_lock "$tmp/busy"; check "live owner keeps the lock" 1 $?

sleep 0 & dead=$!; wait "$dead"
mkdir "$tmp/stale"; echo "$dead" > "$tmp/stale/pid"
acquire_lock "$tmp/stale"; check "dead owner loses the lock" 0 $?
check "new owner is us" "$$" "$(cat "$tmp/stale/pid")"

mkdir "$tmp/fresh"
acquire_lock "$tmp/fresh"; check "fresh lock without a pid counts as held" 1 $?
mkdir "$tmp/torn"; touch -t 200001010000 "$tmp/torn"
acquire_lock "$tmp/torn"; check "old lock without a pid is taken over" 0 $?
check "and it now has our pid" "$$" "$(cat "$tmp/torn/pid")"
exit "$fail"
