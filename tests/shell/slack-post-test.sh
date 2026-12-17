#!/bin/sh
# Checks that agents/lib/slack_post.py puts the runner tag right after the icon. Run: sh tests/shell/slack-post-test.sh
WORKSPACE="$(cd "$(dirname "$0")/../.." && pwd)"
python3 -I - "$WORKSPACE/agents/lib" <<'PY'
import sys
sys.path.insert(0, sys.argv[1])
from slack_post import tag_runner

cases = [
    (":hammer: Efesto starting", "Claude", ":hammer: [Claude] Efesto starting"),
    (":hammer: [Claude] Efesto starting", "Claude", ":hammer: [Claude] Efesto starting"),
    (":envelope: Ermes update [Codex]", "Codex", ":envelope: [Codex] Ermes update"),
    (":envelope: Ermes [Codex] update", "Codex", ":envelope: [Codex] Ermes update"),
    (":envelope: [Claude] Ermes update", "Codex", ":envelope: [Codex] [Claude] Ermes update"),
    ("Apollo done", "Claude", "[Claude] Apollo done"),
    (":sunrise: Crono\nline [Codex] two", "Codex", ":sunrise: [Codex] Crono\nline [Codex] two"),
    (":sunrise:Crono", "Codex", ":sunrise: [Codex] Crono"),
    (":sunrise: Crono", "", ":sunrise: Crono"),
]
bad = 0
for text, runner, want in cases:
    got = tag_runner(text, runner)
    ok = got == want
    bad += not ok
    print(("ok   " if ok else "FAIL ") + repr(text) + " -> " + repr(got))
sys.exit(1 if bad else 0)
PY
