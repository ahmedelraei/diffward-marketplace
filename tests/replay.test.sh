#!/usr/bin/env bash
set -euo pipefail
export PYTHONDONTWRITEBYTECODE=1
B="$(cd "$(dirname "$0")/.." && pwd)/benchmarks"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
python3 - "$B" "$T/session.jsonl" <<'PY'
import json, os, sys
sys.path.insert(0, sys.argv[1])
import replay as r

def step(i, context, tool=None, result=None, **args):
    blocks = [{"type": "tool_use", "id": f"t{i}", "name": tool, "input": args}] if tool else []
    out = [{"type": "assistant", "message": {"id": f"m{i}", "usage": {"cache_read_input_tokens": context}, "content": blocks}}] * 2
    if tool:
        out.append({"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": f"t{i}", "content": result or ""}]}})
    return out

rules, tests = "r" * 4000, "\n".join(["x" * 39] * 1040)
lines = [
    *step(0, 50_000, "Skill", skill="astrolabe:spec"),
    *step(1, 60_000, "Bash", rules, command="cat references/conventions.md"),
    *step(2, 70_000, "Bash", rules, command="cat references/conventions.md"),
    *step(3, 80_000, "Bash", tests, command="pnpm test"),
    *step(4, 100_000, "Skill", skill="astrolabe:implement"),
    *step(5, 110_000, "Bash", command="gh pr create"),
    *step(6, 120_000, "Skill", skill="astrolabe:plan"),
    *step(7, 130_000),
]
with open(sys.argv[2], "w") as f:
    f.write("\n".join(map(json.dumps, lines)) + "\nnot json\n")
calls = r.load(sys.argv[2])
recorded = [50, 60, 70, 80, 100, 110, 120, 130]
k = lambda sizes: [round(s / 1000) for s in sizes]
fail = 0
def check(name, got, want):
    global fail
    ok = got == want
    fail |= not ok
    print(f"ok   {name}" if ok else f"FAIL {name}: got {got}, want {want}")

check("each step counted once", len(calls), 8)
check("no changes gives the recording back", r.replay(calls), [c["context"] for c in calls])
check("fresh starts: after planning and after the PR", sorted(r.fresh_starts(calls)), [5, 7])
check("fresh sessions", k(r.replay(calls, fresh=True)), [50, 60, 70, 80, 100, 65, 75, 65])
check("second read of the rules is dropped", k(r.replay(calls, rules=True)), [50, 60, 70, 79, 99, 109, 119, 129])
check("checks keep their last 40 lines", k(r.replay(calls, checks=True)), [50, 60, 70, 80, 90, 100, 110, 120])
sys.exit(fail)
PY
python3 "$B/replay.py" "$T/session.jsonl" | grep -q '| All three |' && echo "ok   prints the table"
