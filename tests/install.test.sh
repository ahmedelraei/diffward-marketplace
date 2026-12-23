#!/usr/bin/env bash
# Installs the plugin with each tool's own command into throwaway settings folders. Calls no model.
set -uo pipefail
R="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got '$2', want '$3'"; fail=1; fi; }
lim() { perl -e 'alarm shift; exec @ARGV' "$@"; }
want="$(ls "$R/plugins/astrolabe/skills" | sed 's/^/astrolabe:/' | tr '\n' ' ')"
mkdir "$T/repo" && git -C "$T/repo" init -q

if command -v codex >/dev/null; then
  mkdir "$T/codex"; export CODEX_HOME="$T/codex"
  lim 40 codex plugin marketplace add "$R" >/dev/null 2>&1
  lim 40 codex plugin add astrolabe@diffward >/dev/null 2>&1
  S="$(ls "$T"/codex/plugins/cache/diffward/astrolabe/*/scripts/sync.sh 2>/dev/null)"
  check "codex: installs this version" "$(basename "$(dirname "$(dirname "$S")")")" "$(jq -r .version "$R/plugins/astrolabe/.codex-plugin/plugin.json")"
  check "codex: the model sees every skill" \
    "$(cd "$T/repo" && lim 40 codex debug prompt-input hi 2>/dev/null | grep -oE '\- astrolabe:[a-z]+' | sed 's/- //' | sort -u | tr '\n' ' ')" "$want"
  check "codex: detected inside its sandbox" "$(cd "$T/repo" && lim 20 codex sandbox -c 'sandbox_mode="workspace-write"' -- bash "$S" host 2>/dev/null)" "codex"
  check "codex: roles come with it" "$(ls "$(dirname "$S")/../roles" | wc -l | tr -d ' ')" "3"
  unset CODEX_HOME
else echo "skip codex: not installed"; fi

if command -v agy >/dev/null; then
  lim 40 agy plugin validate --strict "$R/plugins/astrolabe" >"$T/v" 2>&1; check "antigravity: strict validation" "$?" "0"
  [ "$fail" = 0 ] || cat "$T/v"
  HOME="$T" lim 40 agy plugin install "$R/plugins/astrolabe" >/dev/null 2>&1
  D="$T/.gemini/config/plugins/astrolabe"
  check "antigravity: every skill installed" "$(ls "$D/skills" 2>/dev/null | sed 's/^/astrolabe:/' | tr '\n' ' ')" "$want"
  check "antigravity: detected from its folder" "$(cd "$T/repo" && bash "$D/scripts/sync.sh" host)" "antigravity"
else echo "skip antigravity: not installed"; fi

if command -v claude >/dev/null; then
  check "claude: agents keep their names" "$(claude plugin validate "$R/plugins/astrolabe" 2>/dev/null | grep -oE 'agents: .*' | sort | tr '\n' ' ')" \
    "agents: astrolabe:astrolabe-explorer agents: astrolabe:astrolabe-implementer agents: astrolabe:astrolabe-reviewer "
else echo "skip claude: not installed"; fi
exit $fail
