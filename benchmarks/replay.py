#!/usr/bin/env python3
"""Replays a recorded Claude Code session under the Astrolabe 0.6.0 token rules.

Usage: replay.py <session.jsonl>    (sessions live in ~/.claude/projects/<project>/)

Reads token counts and sizes only, and prints no content. This is an estimate, not a live
run: see README.md in this directory.
"""
import glob
import json
import re
import sys

RESUME = 15_000  # rules, stage instructions and issue files a fresh session loads again
CHARS_PER_TOKEN = 4  # on the high side for code, so savings are understated
CHECKS = re.compile(r"\b(jest|vitest|pytest|npm|pnpm|yarn|tsc|eslint|ruff|go test|mypy|cargo)\b")
READ_KEYS = ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens")


def text_of(content):
    return content if isinstance(content, str) else json.dumps(content or "")


def load(path):
    """One entry per model call: context size, plus what its tool calls returned."""
    calls, by_id, tools = [], {}, {}
    for line in open(path, errors="ignore"):
        try:
            entry = json.loads(line)
        except ValueError:
            continue
        message = entry.get("message")
        if entry.get("subtype") == "compact_boundary" and calls:
            calls[-1]["compacted"] = True
        if not isinstance(message, dict):
            continue
        content = message.get("content")
        if entry.get("type") == "assistant" and message.get("usage"):
            if message.get("id") not in by_id:
                by_id[message.get("id")] = call = {"skills": [], "pr": False, "results": [], "compacted": False}
                calls.append(call)
            by_id[message["id"]]["context"] = sum(message["usage"].get(k) or 0 for k in READ_KEYS)
        if entry.get("type") == "user" and calls:
            typed = content if isinstance(content, str) else " ".join(
                b.get("text", "") for b in content or [] if isinstance(b, dict))
            if "<command-name>/astrolabe:flow" in typed:
                calls[-1]["skills"].append("flow")
        for block in content if isinstance(content, list) else []:
            if not isinstance(block, dict) or not calls:
                continue
            if block.get("type") == "tool_use":
                args = block.get("input") or {}
                command = str(args.get("command", ""))
                if block["name"] == "Skill" and str(args.get("skill", "")).startswith("astrolabe:"):
                    calls[-1]["skills"].append(args["skill"].split(":")[1])
                calls[-1]["pr"] |= "gh pr create" in command
                if "conventions.md" in command + str(args.get("file_path", "")):
                    tools[block["id"]] = "rules"
                elif block["name"] == "Bash" and CHECKS.search(command):
                    tools[block["id"]] = "checks"
            elif block.get("type") == "tool_result" and block.get("tool_use_id") in tools:
                calls[-1]["results"].append((tools[block["tool_use_id"]], text_of(block.get("content"))))
    return calls


def fresh_starts(calls):
    """Where 0.6.0 ends a session: when building starts after planning, and after a PR."""
    starts, planned, pr_open = set(), False, False
    for i, call in enumerate(calls):
        for skill in call["skills"]:
            if skill in ("spec", "explore", "design"):
                planned = True
            if (skill == "implement" and planned) or (skill in ("flow", "plan") and pr_open):
                starts.add(i + 1)
                planned = pr_open = False
        pr_open |= call["pr"]
    return starts


def replay(calls, fresh=False, checks=False, rules=False):
    starts = fresh_starts(calls) if fresh else set()
    first = calls[0]["context"]
    size, saved, rules_loaded, contexts = first, 0, False, []
    for i, call in enumerate(calls):
        if i:
            growth = call["context"] - calls[i - 1]["context"] - saved
            if i in starts:
                size, rules_loaded = first + RESUME, True
            elif calls[i - 1]["compacted"] and growth < 0:
                size, rules_loaded = min(size, call["context"]), False
            else:
                size += growth
        contexts.append(size)
        saved = 0
        for kind, text in call["results"]:
            if kind == "rules":
                if rules and rules_loaded:
                    saved += len(text) // CHARS_PER_TOKEN
                rules_loaded = True
            elif checks:
                kept = "\n".join(text.replace("\\n", "\n").splitlines()[-40:])
                saved += max(0, len(text) - len(kept)) // CHARS_PER_TOKEN
    return contexts


def agents(path):
    total = 0
    for f in glob.glob(path[: -len(".jsonl")] + "/subagents/**/*.jsonl", recursive=True):
        total += sum(c["context"] for c in load(f))
    return total


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    calls = load(sys.argv[1])
    if not calls:
        sys.exit("no model calls found in this file")
    in_agents = agents(sys.argv[1])
    before = replay(calls)
    print(f"{len(calls)} steps, {len(fresh_starts(calls))} fresh starts, {in_agents / 1e6:.1f}M tokens in agents\n")
    print("| Replay | Tokens read, main session | Tokens read, whole run | Largest context |\n|---|---|---|---|")
    for name, options in (
        ("As recorded", {}),
        ("Shared rules loaded once", {"rules": True}),
        ("Quiet checks", {"checks": True}),
        ("Fresh sessions", {"fresh": True}),
        ("All three", {"rules": True, "checks": True, "fresh": True}),
    ):
        after = replay(calls, **options)
        main_change = sum(after) / sum(before) - 1
        all_change = (sum(after) + in_agents) / (sum(before) + in_agents) - 1
        print(f"| {name} | {sum(after) / 1e6:.1f}M ({main_change:.0%}) "
              f"| {(sum(after) + in_agents) / 1e6:.1f}M ({all_change:.0%}) | {max(after) // 1000}k |")


if __name__ == "__main__":
    main()
