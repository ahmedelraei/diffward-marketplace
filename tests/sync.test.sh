#!/usr/bin/env bash
set -euo pipefail
S="$(cd "$(dirname "$0")/.." && pwd)/plugins/astrolabe/scripts/sync.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail=0
unset CODEX_HOME CODEX_SANDBOX CODEX_THREAD_ID ASTROLABE_HOST
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1"; diff <(echo "$3") <(echo "$2") || true; fail=1; fi; }

printf 'Human text\n\nmore\n' > "$T/body.md"
printf -- '- [ ] T1 — a\n- [ ] T2 — b\n' > "$T/plan.md"
printf 'new spec\n' > "$T/spec.md"

"$S" section-set "$T/body.md" plan "$T/plan.md" > "$T/b1.md"
check "append when absent" "$("$S" section-get "$T/b1.md" plan)" "$(cat "$T/plan.md")"
check "human text kept" "$(head -1 "$T/b1.md")" "Human text"

"$S" section-set "$T/b1.md" spec "$T/spec.md" > "$T/b2.md"
printf 'spec v2\n' > "$T/spec2.md"
"$S" section-set "$T/b2.md" spec "$T/spec2.md" > "$T/b3.md"
check "replace existing" "$("$S" section-get "$T/b3.md" spec)" "spec v2"
check "other section intact" "$("$S" section-get "$T/b3.md" plan)" "$(cat "$T/plan.md")"
check "markers not duplicated" "$(grep -c 'astrolabe:spec:start' "$T/b3.md")" "1"

"$S" tick-in "$T/b3.md" T2 > "$T/b4.md"
check "tick T2" "$("$S" section-get "$T/b4.md" plan)" "$(printf -- '- [ ] T1 — a\n- [x] T2 — b')"
if "$S" tick-in "$T/b4.md" T2 > /dev/null 2>&1; then check "tick twice fails" yes no; else echo "ok   tick twice fails"; fi
if "$S" tick-in "$T/b4.md" T9 > /dev/null 2>&1; then check "unknown task fails" yes no; else echo "ok   unknown task fails"; fi

printf -- '- [ ] T1 outside plan\n' > "$T/out.md"
cat "$T/b3.md" >> "$T/out.md"
"$S" tick-in "$T/out.md" T1 > "$T/b5.md"
check "tick only inside plan" "$(head -1 "$T/b5.md")" "- [ ] T1 outside plan"

printf 'x\r\n<!-- astrolabe:spec:start -->\r\nold\r\n<!-- astrolabe:spec:end -->\r\n' > "$T/crlf.md"
check "CRLF bodies" "$("$S" section-get "$T/crlf.md" spec)" "old"

export ASTROLABE_ROOT="$T"
"$S" state 7 set track '"fix"'
"$S" state 7 set done '["T1"]'
check "state get" "$("$S" state 7 get track)" "fix"
check "cache dir" "$("$S" dir 7)" "$T/.diffward/astrolabe/7"

mkdir -p "$T/.diffward/astrolabe/8" "$T/.diffward/astrolabe/9" "$T/.diffward/astrolabe/10"
echo '{"title":"Login breaks on Safari","labels":[{"name":"Bug"}],"updatedAt":"x","body":""}' > "$T/.diffward/astrolabe/8/issue.json"
echo '{"title":"fix(auth): token not refreshed","labels":[],"updatedAt":"x","body":""}' > "$T/.diffward/astrolabe/9/issue.json"
echo '{"title":"Add CSV export","labels":[],"updatedAt":"x","body":""}' > "$T/.diffward/astrolabe/10/issue.json"
check "type from label" "$("$S" detect-type 8)" "fix"
check "type from title prefix" "$("$S" detect-type 9)" "fix"
check "type unknown is empty" "$("$S" detect-type 10)" ""
check "track of refactor" "$("$S" track refactor)" "feat"
check "track of docs" "$("$S" track docs)" "light"
echo '{"baseBranch":"develop","types":{"labelMap":{"defect":"fix"}}}' > "$T/.diffward/astrolabe.json"
check "config override" "$("$S" config .baseBranch)" "develop"
check "config deep merge keeps defaults" "$("$S" config .types.labelMap.bug)" "fix"
echo '{"title":"Crash","labels":[{"name":"defect"}],"updatedAt":"x","body":""}' > "$T/.diffward/astrolabe/10/issue.json"
check "project labelMap used" "$("$S" detect-type 10)" "fix"
check "slug" "$("$S" slug 'fix(auth): Token NOT refreshed on Safari!!')" "token-not-refreshed-on-safari"
check "slug truncates" "$("$S" slug 'Add a very long feature title that keeps going and going')" "add-a-very-long-feature-title-that-keeps"

printf -- '- [x] T1 — add test · done when: fails\n- [ ] T2 — fix it · done when: passes\n- [ ] T10 — regress\n' > "$T/p.md"
check "tasks open" "$("$S" tasks-in "$T/p.md" open | cut -f1 | tr '\n' ' ')" "T2 T10 "
check "tasks done" "$("$S" tasks-in "$T/p.md" done | cut -f1)" "T1"
check "task text" "$("$S" tasks-in "$T/p.md" all | sed -n 2p | cut -f3)" "fix it · done when: passes"

base='{"spec":true,"explore":true,"design":true,"skipDesign":false,"skipExplore":false,"rootCause":true,"plan":true,"openTasks":0,"verified":true,"pr":true,"pushed":true}'
nx() { jq -cn --argjson b "$base" --argjson o "$1" '$b + $o' | "$S" next-from; }
check "next: no track" "$(nx '{"track":null}')" "issue"
check "next: feat needs spec" "$(nx '{"track":"feat","spec":false}')" "spec"
check "next: feat explore" "$(nx '{"track":"feat","explore":false}')" "explore"
check "next: feat skip explore" "$(nx '{"track":"feat","explore":false,"skipExplore":true,"plan":false}')" "plan"
check "next: feat design" "$(nx '{"track":"feat","design":false,"plan":false}')" "design"
check "next: explore before design" "$(nx '{"track":"feat","explore":false,"design":false,"plan":false}')" "explore"
check "next: design turned off" "$(nx '{"track":"feat","design":false,"skipDesign":true,"plan":false}')" "plan"
check "next: planned issue not sent back to design" "$(nx '{"track":"feat","design":false,"openTasks":1}')" "implement"
check "next: fix has no design stage" "$(nx '{"track":"fix","design":false,"plan":false}')" "plan"
check "next: fix root cause" "$(nx '{"track":"fix","rootCause":false,"explore":false}')" "root-cause"
check "next: fix ignores explore" "$(nx '{"track":"fix","explore":false}')" "done"
check "next: open tasks" "$(nx '{"track":"fix","openTasks":2}')" "implement"
check "next: verify" "$(nx '{"track":"feat","verified":false}')" "verify"
check "next: ship unpushed" "$(nx '{"track":"feat","pushed":false}')" "ship"
check "next: ship no pr" "$(nx '{"track":"light","pr":false}')" "ship"
check "next: light skips spec" "$(nx '{"track":"light","spec":false,"plan":false}')" "plan"
check "next: done" "$(nx '{"track":"feat"}')" "done"

rm -f "$T/.diffward/astrolabe.json"
check "model: impact default" "$("$S" agent-model explorer impact)" "sonnet"
check "model: root cause inherits" "$("$S" agent-model explorer rootCause)" ""
check "model: reviewer inherits" "$("$S" agent-model reviewer)" ""
echo '{"agents":{"reviewer":"opus","explorer":{"default":"haiku"}}}' > "$T/.diffward/astrolabe.json"
check "model: override string" "$("$S" agent-model reviewer)" "opus"
check "model: mode falls back to default" "$("$S" agent-model explorer other)" "haiku"
echo '{"agents":{"reviewer":"gpt-9"}}' > "$T/.diffward/astrolabe.json"
if "$S" agent-model reviewer >/dev/null 2>&1; then check "model: rejects unknown" yes no; else echo "ok   model: rejects unknown"; fi
rm -f "$T/.diffward/astrolabe.json"

# facts collection with a stub gh and a real git repo
mkdir -p "$T/bin" "$T/repo/.diffward/astrolabe/5"
cat > "$T/bin/gh" <<'GH'
#!/usr/bin/env bash
case "$*" in
  *comments*) echo false ;;
  *updatedAt*) echo x ;;
esac
GH
chmod +x "$T/bin/gh"
( cd "$T/repo" && git init -q && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init )
echo '{"title":"t","labels":[],"updatedAt":"x","body":""}' > "$T/repo/.diffward/astrolabe/5/issue.json"
printf 'goal\n' > "$T/repo/.diffward/astrolabe/5/spec.md"
: > "$T/repo/.diffward/astrolabe/5/body.md"
printf -- '- [ ] T1 — a\n' > "$T/repo/.diffward/astrolabe/5/plan.md"
echo '{"track":"feat"}' > "$T/repo/.diffward/astrolabe/5/state.json"
out="$(cd "$T/repo" && ASTROLABE_ROOT="$T/repo" PATH="$T/bin:$PATH" "$S" next 5)"
check "next: facts says explore" "$(echo "$out" | jq -r .next)" "explore"
check "facts: open tasks" "$(echo "$out" | jq -r .facts.openTasks)" "1"
out="$(cd "$T/repo" && ASTROLABE_ROOT="$T/repo" PATH="$T/bin:$PATH" "$S" next 5 true)"
check "next: skip explore -> implement" "$(echo "$out" | jq -r .next)" "implement"
for h in claude-code:/astrolabe:flow codex:\$astrolabe:flow antigravity:/flow; do
  check "next: resume command in ${h%%:*}" "$(cd "$T/repo" && ASTROLABE_HOST="${h%%:*}" ASTROLABE_ROOT="$T/repo" PATH="$T/bin:$PATH" "$S" next 5 | jq -r .resume)" "${h#*:} 5"
done

# sub-issues
cat > "$T/split.md" <<'MD'
### Sub-issues

1. #11 — Seed types
2. #12 — Assign API, see #99 · after: #11
3. #13 — UI · after: #11, #12
4. #14 — Docs
5. #15 — Export
MD
cat > "$T/kids.json" <<'J'
[{"number":11,"title":"Seed types","state":"CLOSED","labels":[]},
 {"number":12,"title":"Assign API","state":"OPEN","labels":[]},
 {"number":13,"title":"UI","state":"OPEN","labels":[]},
 {"number":14,"title":"Docs","state":"OPEN","labels":[{"name":"astrolabe:review"}]},
 {"number":15,"title":"Export","state":"OPEN","labels":[],"stage":"in-progress"}]
J
kids="$("$S" children-from "$T/split.md" "$T/kids.json")"
check "children: statuses" "$(echo "$kids" | jq -r 'map("\(.number):\(.status)") | join(" ")')" \
  "11:done 12:ready 13:blocked 14:review 15:active"
check "children: title refs are not dependencies" "$(echo "$kids" | jq -c '.[1].after')" "[11]"
check "next: open sub-issues" "$(nx '{"track":"feat","plan":false,"children":[{"status":"done"},{"status":"ready"}]}')" "sub-issue"
check "next: sub-issues in review" "$(nx '{"track":"feat","children":[{"status":"review"},{"status":"blocked"}]}')" "waiting"
check "next: all sub-issues closed" "$(nx '{"track":"feat","plan":false,"children":[{"status":"done"}]}')" "done"
check "next: closed issue" "$(nx '{"track":"feat","closed":true,"pushed":false}')" "done"

# end to end against a fake gh that stores issues as files
export GHS="$T/gh"; mkdir -p "$GHS" "$T/repo2" "$T/bin2"
cat > "$T/bin2/gh" <<'GH'
#!/usr/bin/env bash
set -e
opt() { local want="$1"; shift; while [ $# -gt 0 ]; do [ "$1" = "$want" ] && { echo "$2"; return; }; shift; done; }
case "$1 $2" in
  "issue view")
    q="$(opt -q "$@")"
    if [ -n "$q" ]; then jq -r "$q" "$GHS/$3.json"; else jq . "$GHS/$3.json"; fi ;;
  "issue edit")
    f="$(opt --body-file "$@")"
    jq --rawfile b "$f" '.body = $b | .updatedAt += "+"' "$GHS/$3.json" > "$GHS/t" && mv "$GHS/t" "$GHS/$3.json" ;;
  "issue create")
    n=$(( $(ls "$GHS" | grep -c '^[0-9]*\.json$') + 1 ))
    jq -n --argjson n $n --arg t "$(opt --title "$@")" --arg l "$(opt --label "$@")" --rawfile b "$(opt --body-file "$@")" \
      '{number:$n,id:($n*1000),title:$t,body:$b,labels:[{name:$l}],state:"OPEN",updatedAt:"0",comments:[]}' > "$GHS/$n.json"
    echo "https://github.com/o/r/issues/$n" ;;
  "api -X") case "$4" in 'repos/{owner}/{repo}/issues/'*/sub_issues) echo "$3 $6" >> "$GHS/links" ;; *) exit 1 ;; esac ;;
  "api "*sub_issues)
    cut -d= -f2 "$GHS/links" 2>/dev/null | while read -r id; do cat "$GHS/$((id/1000)).json"; done \
      | jq -s . | jq -r "$(opt --jq "$@")" ;;
  "api "*) jq -r "$(opt --jq "$@")" "$GHS/${2##*/}.json" ;;
esac
GH
chmod +x "$T/bin2/gh"
echo '{"number":1,"id":1000,"title":"Big","body":"Human words\n","labels":[],"state":"OPEN","updatedAt":"0","comments":[{"body":"<!-- astrolabe:explore -->\nx"}]}' > "$GHS/1.json"
( cd "$T/repo2" && git init -q && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init )
s2() { ( cd "$T/repo2" && ASTROLABE_ROOT="$T/repo2" PATH="$T/bin2:$PATH" "$S" "$@" ); }
printf '<!-- astrolabe:spec:start -->\nchild spec\n<!-- astrolabe:spec:end -->\n' > "$T/child.md"
check "sub-create returns number" "$(s2 sub-create 1 'Part "A"' "$T/child.md" enhancement)" "2"
check "sub-create re-run does not duplicate" "$(s2 sub-create 1 'Part "A"' "$T/child.md" enhancement)" "2"
check "sub-create second" "$(s2 sub-create 1 'Part B' "$T/child.md" enhancement)" "3"
check "links use the database id" "$(head -1 "$GHS/links")" "POST sub_issue_id=2000"
check "parent marker" "$(s2 parent 2)" "1"
if s2 sub-create 2 nested "$T/child.md" >/dev/null 2>&1; then check "no nested split" yes no; else echo "ok   no nested split"; fi
printf '1. #2 — Part "A"\n2. #3 — Part B · after: #2\n' > "$T/sec.md"
s2 set-section 1 split "$T/sec.md"
s2 state 1 set track '"feat"'; s2 state 2 set track '"feat"'
check "human text survives split" "$(jq -r .body "$GHS/1.json" | head -1)" "Human words"
check "next: parent goes to sub-issue" "$(s2 next 1 | jq -r .next)" "sub-issue"
check "next: child inherits spec and explore" "$(s2 next 2 | jq -r .next)" "design"
printf 'main design\n' > "$T/des.md"; s2 set-section 1 design "$T/des.md"
check "design: child uses the main issue's" "$(s2 design 2)" "main design"
check "next: child inherits design" "$(s2 next 2 | jq -r .next)" "plan"
printf 'own design\n' > "$T/des.md"; s2 set-section 2 design "$T/des.md"
check "design: own one wins" "$(s2 design 2)" "own design"

mv "$GHS/3.json" "$T/3.bak"
if s2 next 1 >/dev/null 2>&1; then check "unreadable sub-issue is an error" yes no; else echo "ok   unreadable sub-issue is an error"; fi
mv "$T/3.bak" "$GHS/3.json"

mkdir "$T/repo3"
if ( cd "$T/repo3" && ASTROLABE_ROOT="$T/repo3" PATH="$T/bin2:$PATH" "$S" pull 404 ) >/dev/null 2>&1; then
  check "pull of a missing issue fails" yes no; else echo "ok   pull of a missing issue fails"; fi
check "failed pull leaves nothing behind" "$(ls -A "$T/repo3")" ""

# an issue's facts come from its own branch, not the checked-out one
( cd "$T/repo2" && git branch feat/2 && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m other )
s2 state 2 set branch '"feat/2"'
s2 state 2 set verified "\"$(git -C "$T/repo2" rev-parse feat/2)\""
check "facts: verified uses issue branch" "$(s2 next 2 | jq -r .facts.verified)" "true"

# finding the work for an issue
cat > "$T/prs.json" <<'J'
[{"number":70,"title":"Docs","body":"see #66","author":{"login":"ali"},"state":"OPEN","isDraft":false,"baseRefName":"main","headRefName":"docs","headRefOid":"a","isCrossRepository":false,"closingIssuesReferences":[]},
 {"number":71,"title":"WASL","body":"","author":{"login":"sara"},"state":"OPEN","isDraft":false,"baseRefName":"main","headRefName":"wasl","headRefOid":"b","isCrossRepository":true,"closingIssuesReferences":[{"number":66}]},
 {"number":60,"title":"Old","body":null,"author":{"login":"sara"},"state":"CLOSED","isDraft":false,"baseRefName":"main","headRefName":"feat/66-old","headRefOid":"c","isCrossRepository":false,"closingIssuesReferences":[]},
 {"number":72,"title":"Other #660","body":"#166","author":{"login":"omar"},"state":"OPEN","isDraft":false,"baseRefName":"main","headRefName":"feat/661-x","headRefOid":"d","isCrossRepository":false,"closingIssuesReferences":[]}]
J
check "review: PRs of an issue, best first" "$("$S" prs-for 66 "$T/prs.json" | jq -r 'map("\(.number):\(.link)") | join(" ")')" "71:closes 70:mentions 60:branch"
mkdir -p "$T/bin3"
cat > "$T/bin3/gh" <<'GH'
#!/usr/bin/env bash
case "$1 $2" in
  "pr view") [ "$3" = 71 ] && jq '.[1]' "$PRS" ;;
  "pr list") cat "$PRS" ;;
  "api -X") cat > "$PRS.posted"; echo "https://github.com/o/r/pull/71#review" ;;
esac
GH
chmod +x "$T/bin3/gh"
s3() { ( cd "$T/repo2" && PRS="$T/prs.json" PATH="$T/bin3:$PATH" "$S" "$@" ); }
check "review: number is a PR" "$(s3 review-target 71 | jq -c '[.kind,.issues,.pr.author,.pr.fork]')" '["pr",[66],"sara",true]'
check "review: number is an issue" "$(s3 review-target 66 | jq -c '[.kind,(.prs|length)]')" '["issue",3]'
printf 'Nice work.\n' > "$T/rev.md"; echo '[{"path":"a.ts","line":3,"body":"null here"}]' > "$T/inline.json"
check "review: posts and links" "$(ASTROLABE_REVIEW_SHA=b s3 pr-review 71 comment "$T/rev.md" "$T/inline.json")" "https://github.com/o/r/pull/71#review"
check "review: payload" "$(jq -c '[.event,.commit_id,.comments[0].line,.comments[0].side]' "$T/prs.json.posted")" '["COMMENT","b",3,"RIGHT"]'
ASTROLABE_REVIEW_SHA=b s3 pr-review 71 comment "$T/rev.md" >/dev/null
check "review: no inline comments" "$(jq -c .comments "$T/prs.json.posted")" "[]"
rm "$T/prs.json.posted"
s3 pr-review 71 comment "$T/rev.md" >/dev/null 2>&1 || true
ASTROLABE_REVIEW_SHA=b s3 pr-review 71 merge "$T/rev.md" >/dev/null 2>&1 || true
check "review: bad calls post nothing" "$(ls "$T/prs.json.posted" 2>/dev/null)" ""

# quiet checks
mkdir -p "$T/chk/sub"; git -C "$T/chk" init -q; mkdir -p "$T/chk/.diffward"
cat > "$T/chk/.diffward/astrolabe.json" <<'J'
{"checks":{"lint":"echo all good","typecheck":null,"test":"for i in $(seq 1 200); do echo line $i; done; printf '\\033[31mboom \"x\"\\033[0m\\n'; exit 3","unit tests":"pwd; cat"}}
J
sc() { ( cd "$T/chk/sub" && unset ASTROLABE_ROOT && "$S" "$@" ); }
code=0; out="$(sc check 5)" || code=$?
check "check: fails when one fails" "$code" "1"
check "check: runs every check" "$(echo "$out" | grep -cE '^(pass|FAIL)  ')" "3"
check "check: passing output is not printed" "$(echo "$out" | grep -c '^all good')" "0"
check "check: shows the end of a failure" "$(echo "$out" | grep -E '^(line|boom)' | sed -n '1p;$p' | tr '\n' '|')" 'line 162|boom "x"|'
check "check: keeps the full log" "$(grep -c '' "$T/chk/.diffward/astrolabe/5/check-test.log")" "201"
check "check: runs at the repository root" "$(basename "$(cat "$T/chk/.diffward/astrolabe/5/check-unit-tests.log")")" "chk"
code=0; out="$(sc check 5 lint)" || code=$?
check "check: one by name" "$code:$(echo "$out" | wc -l | tr -d ' ')" "0:1"
if sc check 5 'echo hi' >/dev/null 2>&1; then check "check: refuses commands not in the config" yes no; else echo "ok   check: refuses commands not in the config"; fi
if sc check 5 typecheck >/dev/null 2>&1; then check "check: a null check is not runnable" yes no; else echo "ok   check: a null check is not runnable"; fi
echo '{}' > "$T/chk/.diffward/astrolabe.json"
check "check: none configured" "$(sc check 5)" "no checks configured"

# reports
jq '.comments = [{"body":"<!-- astrolabe:explore -->\nold"},{"body":"human"},{"body":"<!-- astrolabe:explore -->\nnew \"q\"\nend"}]' "$GHS/1.json" > "$GHS/t" && mv "$GHS/t" "$GHS/1.json"
check "report: newest one wins" "$(sed 1d "$(s2 report 1 explore)")" "$(printf 'new "q"\nend')"
check "report: sub-issue uses the main issue's" "$(s2 report 2 explore)" "$T/repo2/.diffward/astrolabe/1/explore.md"
check "report: empty when there is none" "$(s2 report 1 verify)" ""
if s2 report 1 ../x >/dev/null 2>&1; then check "report: rejects unknown kinds" yes no; else echo "ok   report: rejects unknown kinds"; fi
check "session settings" "$(s2 config '"\(.flow.pauseAfterPlan) \(.implement.tasksPerAgent)"')" "true 3"

# working copy location
check "working copy is invisible to git" "$(git -C "$T/repo2" status --porcelain)" ""
OLD="$T/old"; mkdir -p "$OLD/.astrolabe/66" "$OLD/.claude"; git -C "$OLD" init -q
echo '{"stage":"spec"}' > "$OLD/.astrolabe/66/state.json"
echo '{"baseBranch":"develop"}' > "$OLD/.claude/astrolabe.json"
so() { ASTROLABE_ROOT="$OLD" "$S" "$@"; }
check "old progress is carried over" "$(so state 66 get stage)" "spec"
check "old folder is gone" "$(ls -d "$OLD/.astrolabe" 2>/dev/null)" ""
check "old config still read" "$(so config .baseBranch)" "develop"
echo '{"baseBranch":"main"}' > "$OLD/.diffward/astrolabe.json"
check "new config wins" "$(so config .baseBranch)" "main"
check "only the config shows in git" "$(git -C "$OLD" status --porcelain -uall | grep diffward)" "?? .diffward/astrolabe.json"

P="$(cd "$(dirname "$0")/.." && pwd)/plugins/astrolabe"
check "no description is cut off by a YAML comment" \
  "$(grep -lE '^description: [^"].* #' "$P"/skills/*/SKILL.md "$P"/roles/*.md || true)" ""

check "every skill loads the conventions once" \
  "$(grep -L 'conventions.md` (relative to this skill.s directory), unless its text is already' "$P"/skills/*/SKILL.md || true)" ""
used="$(grep -ohE '`sync [a-z-]+' "$P"/skills/*/SKILL.md "$P"/references/*.md | sed 's/`sync //' | sort -u)"
known="$("$S" help | sed -nE 's/^  ([a-z-]+)( .*)?$/\1/p' | sort -u; echo help)"
check "every sync command in the docs exists" "$(comm -23 <(echo "$used") <(echo "$known" | sort -u) | tr '\n' ' ')" ""

# other coding tools
at() { mkdir -p "$T/$1"; cp -R "$P/scripts" "$P/templates" "$T/$1/"; echo "$T/$1/scripts/sync.sh"; }
cx="$(at home/.codex/plugins/cache/diffward/astrolabe/1)"; ag="$(at home/.gemini/config/plugins/astrolabe)"; cl="$(at home/.claude/plugins/cache/diffward/astrolabe/1)"
check "host: from the install folder" "$("$cx" host) $("$ag" host) $("$cl" host)" "codex antigravity claude-code"
check "host: workspace plugin in Antigravity" "$("$(at proj/.agents/plugins/astrolabe)" host)" "antigravity"
check "host: custom CODEX_HOME" "$(CODEX_HOME="$T/mycodex/" "$(at mycodex/plugins/astrolabe)" host)" "codex"
check "host: Codex sandbox, unknown folder" "$(env -u CLAUDECODE CODEX_SANDBOX=seatbelt "$S" host)" "codex"
check "host: Claude Code from a clone" "$(CLAUDECODE=1 CODEX_HOME=/x CODEX_SANDBOX=seatbelt "$S" host)" "claude-code"
check "host: can be set by hand" "$(ASTROLABE_HOST=antigravity "$cx" host)" "antigravity"
if ASTROLABE_HOST=vim "$S" host >/dev/null 2>&1; then check "host: rejects unknown" yes no; else echo "ok   host: rejects unknown"; fi
rm -f "$T/.diffward/astrolabe.json"
check "model: Claude names never reach other tools" "$("$cx" agent-model explorer impact)$("$ag" agent-model explorer impact)" ""
echo '{"agents":{"reviewer":"opus"},"hosts":{"codex":{"agents":{"explorer":{"impact":"gpt-x"}}},"antigravity":{"agents":{"reviewer":"pro","explorer":"sonnet"}}}}' > "$T/.diffward/astrolabe.json"
check "model: set per tool" "$("$cx" agent-model explorer impact) $("$ag" agent-model reviewer) $("$cl" agent-model reviewer)" "gpt-x pro opus"
if "$ag" agent-model explorer >/dev/null 2>&1; then check "model: Antigravity rejects Claude names" yes no; else echo "ok   model: Antigravity rejects Claude names"; fi
rm -f "$T/.diffward/astrolabe.json"
R="$P/../.."
check "one version everywhere" "$(jq -r '.version // empty, .metadata.version // empty, (.plugins[]?.version // empty)' "$P"/.*-plugin/plugin.json "$R/.claude-plugin/marketplace.json" | sort -u | wc -l | tr -d ' ')" "1"
check "Claude Code registers every role" "$(jq -r '.agents[]' "$P/.claude-plugin/plugin.json" | sort)" "$(cd "$P" && ls ./roles/*.md)"
check "files named in the manifests exist" "$(cd "$P" && for f in $(jq -r '.skills // empty, .logo // empty, .interface.logo // empty, .interface.composerIcon // empty' .codex-plugin/plugin.json .antigravity-plugin/plugin.json); do [ -e "$f" ] || echo "$f"; done)" ""
sub="$(sed -n '/^## Permissions/,/^## Agents/p' "$P/references/hosts/codex.md" | grep -oE '`[a-z-]+`' | tr -d '`' | sort -u)"
need_net="$(sed -n '/^main()/,$p' "$S" | grep -oE '^    [a-z-]+\) need gh' | sed -E 's/ *([a-z-]+)\).*/\1/'; echo next; echo show)"
check "Codex guide lists every command that needs the network" "$(comm -23 <(echo "$need_net" | sort -u) <(echo "$sub") | tr '\n' ' ')" ""

exit $fail
