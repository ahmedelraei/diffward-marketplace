#!/usr/bin/env bash
# GitHub is the source of truth; .diffward/astrolabe/<issue>/ is a disposable cache.
# Every write goes to GitHub first, then the cache is refreshed from it.
# Kept bash 3.2 compatible for stock macOS.
set -euo pipefail

STAGE_LABELS="astrolabe:spec astrolabe:planned astrolabe:in-progress astrolabe:review"

die() { echo "astrolabe: $*" >&2; exit 1; }

need() { command -v "$1" >/dev/null 2>&1 || die "missing dependency: $1"; }

root() {
  if [ -n "${ASTROLABE_ROOT:-}" ]; then echo "$ASTROLABE_ROOT"; return; fi
  git rev-parse --show-toplevel 2>/dev/null || die "not inside a git repository"
}

gh_repo_args() {
  if [ -n "${ASTROLABE_REPO:-}" ]; then echo "-R $ASTROLABE_REPO"; fi
}

# Holds its own .gitignore, so the repository's never needs changing.
work_dir() {
  local r w
  r="$(root)"; w="$r/.diffward/astrolabe"
  if [ ! -d "$w" ] && [ -d "$r/.astrolabe" ]; then # location before 0.4.0
    mkdir -p "$r/.diffward"
    mv "$r/.astrolabe" "$w"
  fi
  mkdir -p "$w"
  [ -f "$w/.gitignore" ] || echo '*' > "$w/.gitignore"
  echo "$w"
}

issue_dir() {
  local d
  d="$(work_dir)/$1"
  mkdir -p "$d"
  echo "$d"
}

# --- pure file operations (no network; used by the commands below and by tests) ---

section_get() {
  local body="$1" name="$2"
  awk -v s="<!-- astrolabe:${name}:start -->" -v e="<!-- astrolabe:${name}:end -->" '
    { sub(/\r$/, ""); t = $0; gsub(/^[ \t]+|[ \t]+$/, "", t) }
    t == s { on = 1; next }
    t == e { on = 0; next }
    on { print }
  ' "$body"
}

# Replaces the marked section, or appends it if absent; text outside markers is untouched.
section_set() {
  local body="$1" name="$2" content="$3"
  awk -v s="<!-- astrolabe:${name}:start -->" -v e="<!-- astrolabe:${name}:end -->" -v repl="$content" '
    { sub(/\r$/, ""); t = $0; gsub(/^[ \t]+|[ \t]+$/, "", t) }
    t == s { print s; while ((getline l < repl) > 0) print l; skip = 1; found = 1; next }
    t == e { skip = 0; print e; next }
    !skip { print }
    END {
      if (skip) { print e }
      if (!found) { print ""; print s; while ((getline l < repl) > 0) print l; print e }
    }
  ' "$body"
}

tick_in() {
  local body="$1" task="$2"
  awk -v s="<!-- astrolabe:plan:start -->" -v e="<!-- astrolabe:plan:end -->" -v task="$task" '
    { sub(/\r$/, ""); t = $0; gsub(/^[ \t]+|[ \t]+$/, "", t) }
    t == s { on = 1 }
    t == e { on = 0 }
    on && !done && match($0, "^[ \t]*- \\[ \\] " task "([ \t]|$)") {
      sub(/- \[ \]/, "- [x]"); done = 1
    }
    { print }
    END { if (!done) exit 3 }
  ' "$body"
}

# Prints "<id>\t<open|done>\t<text>" per task line of a plan file.
tasks_in() {
  local plan="$1" filter="${2:-all}"
  awk -v f="$filter" '
    { sub(/\r$/, "") }
    match($0, /^[ \t]*- \[[ xX]\] T[0-9]+/) {
      st = ($0 ~ /^[ \t]*- \[ \]/) ? "open" : "done"
      line = $0; sub(/^[ \t]*- \[[ xX]\] /, "", line)
      id = line; sub(/[^A-Za-z0-9].*$/, "", id)
      text = substr(line, length(id) + 1); sub(/^[ \t]*(—|-|:)?[ \t]*/, "", text)
      if (f == "all" || f == st) print id "\t" st "\t" text
    }
  ' "$plan"
}

# Pure: split-section file + issues JSON file -> [{number,title,status,after}], in split order.
# Work already under way is "active"; "blocked" means a sibling it builds on is not closed yet.
children_from() {
  jq -n --rawfile split "$1" --slurpfile issues "$2" '
    def nums: [scan("#([0-9]+)")[0] | tonumber];
    ($issues[0] | map({key: (.number | tostring), value: .}) | from_entries) as $by
    | [$issues[0][] | select(.state == "CLOSED") | .number] as $closed
    | [ $split | split("\n")[]
        | capture("^\\s*(?:[0-9]+\\.|[-*])\\s+#(?<n>[0-9]+)(?<rest>.*)$")
        | (.n | tonumber) as $n
        | (if (.rest | contains("· after:")) then (.rest | split("· after:") | last | nums) else [] end) as $after
        | ($by[.n] // {}) as $i
        | [($i.labels // [])[].name] as $l
        | {
            number: $n,
            title: ($i.title // ""),
            after: $after,
            status: (
              if $i.state == "CLOSED" then "done"
              elif ($l | index("astrolabe:review")) or (($i.pr // "") != "") then "review"
              elif ($after - $closed) != [] then "blocked"
              elif ($l | index("astrolabe:planned")) or ($l | index("astrolabe:in-progress"))
                or $i.stage == "planned" or $i.stage == "in-progress" then "active"
              else "ready" end)
          } ]'
}

# Pure: PRs (gh pr list JSON) that belong to an issue, open and strongest link first.
prs_for() {
  jq --argjson n "$1" '
    [ .[]
      | . as $p
      | (if any(.closingIssuesReferences[]?; .number == $n) then "closes"
         elif (.headRefName | test("(^|[^0-9])\($n)([^0-9]|$)")) then "branch"
         elif ((.title + "\n" + (.body // "")) | test("#\($n)([^0-9]|$)")) then "mentions"
         else empty end) as $link
      | {number, title, url, author: .author.login, state, isDraft, base: .baseRefName,
         branch: .headRefName, sha: .headRefOid, fork: .isCrossRepository, link: $link} ]
    | sort_by([(if .state == "OPEN" then 0 else 1 end),
               ({closes: 0, branch: 1, mentions: 2}[.link]), -.number])
  ' "$2"
}

parent_in() {
  sed -nE 's/^[[:space:]]*<!-- astrolabe:parent #([0-9]+) -->.*$/\1/p' "$1" | head -1
}

# --- GitHub-backed commands ---

pull() {
  local n="$1" force="${2:-}" d cached remote
  d="$(issue_dir "$n")"
  if [ "$force" != "--force" ] && [ -f "$d/issue.json" ]; then
    cached="$(jq -r '.updatedAt' "$d/issue.json")"
    # shellcheck disable=SC2046
    remote="$(gh issue view "$n" $(gh_repo_args) --json updatedAt -q .updatedAt)"
    [ "$cached" = "$remote" ] && return 0
  fi
  # shellcheck disable=SC2046
  gh issue view "$n" $(gh_repo_args) \
    --json number,title,body,labels,state,updatedAt,url > "$d/issue.json.tmp" || {
    rm -f "$d/issue.json.tmp"
    # Wrong repo or issue number: leave no empty folders behind.
    rmdir "$d" 2>/dev/null || true
    d="$(dirname "$d")"
    if [ "$(ls -A "$d")" = .gitignore ]; then
      rm "$d/.gitignore"; rmdir "$d"; rmdir "$(dirname "$d")" 2>/dev/null || true
    fi
    return 1
  }
  mv "$d/issue.json.tmp" "$d/issue.json"
  jq -r '.body' "$d/issue.json" > "$d/body.md"
  section_get "$d/body.md" spec > "$d/spec.md"
  section_get "$d/body.md" plan > "$d/plan.md"
  [ -f "$d/state.json" ] || echo '{}' > "$d/state.json"
}

push_body() {
  local n="$1" file="$2"
  # shellcheck disable=SC2046
  gh issue edit "$n" $(gh_repo_args) --body-file "$file" >/dev/null
  pull "$n" --force
}

set_section() {
  local n="$1" name="$2" content="$3" d
  [ -f "$content" ] || die "content file not found: $content"
  pull "$n" --force
  d="$(issue_dir "$n")"
  section_set "$d/body.md" "$name" "$content" > "$d/body.next.md"
  push_body "$n" "$d/body.next.md"
  rm -f "$d/body.next.md"
}

tick() {
  local n="$1" task="$2" d
  pull "$n" --force
  d="$(issue_dir "$n")"
  tick_in "$d/body.md" "$task" > "$d/body.next.md" || {
    rm -f "$d/body.next.md"; die "no unticked task $task in plan of #$n"
  }
  push_body "$n" "$d/body.next.md"
  rm -f "$d/body.next.md"
}

comment() {
  local n="$1" file="$2"
  # shellcheck disable=SC2046
  gh issue comment "$n" $(gh_repo_args) --body-file "$file" >/dev/null
}

stage() {
  local n="$1" new="astrolabe:$2" l args=""
  case " $STAGE_LABELS " in *" $new "*) ;; *) die "unknown stage: $2" ;; esac
  for l in $STAGE_LABELS; do
    [ "$l" = "$new" ] || args="$args --remove-label $l"
  done
  # shellcheck disable=SC2046,SC2086
  gh issue edit "$n" $(gh_repo_args) --add-label "$new" $args >/dev/null
}

ensure_labels() {
  local l
  for l in $STAGE_LABELS; do
    # shellcheck disable=SC2046
    gh label create "$l" $(gh_repo_args) --color 5319e7 --force >/dev/null
  done
}

state() {
  local n="$1" op="$2" key="$3" d f
  d="$(issue_dir "$n")"; f="$d/state.json"
  [ -f "$f" ] || echo '{}' > "$f"
  case "$op" in
    get) jq -r --arg k "$key" '.[$k] // empty' "$f" ;;
    set) jq --arg k "$key" --argjson v "$4" '.[$k] = $v' "$f" > "$f.tmp" && mv "$f.tmp" "$f" ;;
    *) die "state: use get|set" ;;
  esac
}

# gh fills {owner}/{repo} in from the current repository.
api_repo() {
  if [ -n "${ASTROLABE_REPO:-}" ]; then echo "repos/$ASTROLABE_REPO"; else echo 'repos/{owner}/{repo}'; fi
}

parent_of() {
  pull "$1"
  parent_in "$(issue_dir "$1")/body.md"
}

# errexit is off inside $(...), so failures are returned by hand: a sub-issue that could
# not be fetched must never look ready.
children() {
  local n="$1" d w c st
  pull "$n" || return 1
  d="$(issue_dir "$n")"; w="$(work_dir)"
  section_get "$d/body.md" split > "$d/split.md"
  : > "$d/children.jsonl"
  for c in $(sed -nE 's/^[[:space:]]*([0-9]+\.|[-*])[[:space:]]+#([0-9]+).*$/\2/p' "$d/split.md"); do
    st="$w/$c/state.json"
    [ -f "$st" ] || st=/dev/null
    # shellcheck disable=SC2046
    gh issue view "$c" $(gh_repo_args) --json number,title,state,labels \
      | jq -c --slurpfile st "$st" '. + {pr: $st[0].pr, stage: $st[0].stage}' >> "$d/children.jsonl" \
      || { echo "astrolabe: could not read sub-issue #$c" >&2; return 1; }
  done
  jq -s . "$d/children.jsonl" > "$d/children.json"
  rm -f "$d/children.jsonl"
  children_from "$d/split.md" "$d/children.json"
}

# Safe to re-run: an existing sub-issue with the same title is returned instead of duplicated.
sub_create() {
  local parent="$1" title="$2" file="$3" label="${4:-}" d n url id
  [ -f "$file" ] || die "body file not found: $file"
  [ -z "$(parent_of "$parent")" ] || die "#$parent is itself a sub-issue; only one level is supported"
  n="$(ASTROLABE_TITLE="$title" gh api "$(api_repo)/issues/$parent/sub_issues" --paginate \
    --jq '.[] | select(.title == env.ASTROLABE_TITLE) | .number' | head -1)"
  if [ -n "$n" ]; then echo "$n"; return; fi
  d="$(issue_dir "$parent")"
  { echo "<!-- astrolabe:parent #$parent -->"; cat "$file"; } > "$d/sub.md"
  # shellcheck disable=SC2046
  url="$(gh issue create $(gh_repo_args) --title "$title" --body-file "$d/sub.md" ${label:+--label "$label"})"
  rm -f "$d/sub.md"
  n="${url##*/}"
  sub_link "$parent" "$n" || die "created #$n but could not link it; retry: sync.sh sub-link $parent $n"
  echo "$n"
}

sub_link() {
  local id
  id="$(gh api "$(api_repo)/issues/$2" --jq .id)" || return 1
  gh api -X POST "$(api_repo)/issues/$1/sub_issues" -F "sub_issue_id=$id" >/dev/null
}

PR_FIELDS=number,title,body,url,author,state,isDraft,baseRefName,headRefName,headRefOid,isCrossRepository,closingIssuesReferences

# Accepts an issue or a PR number, which share one sequence on GitHub.
review_target() {
  local n="$1" tmp
  tmp="$(mktemp)"
  # shellcheck disable=SC2046
  if gh pr view "$n" $(gh_repo_args) --json "$PR_FIELDS" > "$tmp" 2>/dev/null; then
    jq '{kind: "pr", issues: [.closingIssuesReferences[]?.number],
         mentions: ([(.title + "\n" + (.body // "") + "\n" + .headRefName) | scan("(?:#|(?:^|[/_-]))([0-9]+)")[0] | tonumber] | unique),
         pr: {number, title, url, author: .author.login, state, isDraft, base: .baseRefName,
              branch: .headRefName, sha: .headRefOid, fork: .isCrossRepository}}' "$tmp"
  else
    # shellcheck disable=SC2046
    gh pr list $(gh_repo_args) --state all --limit 300 --json "$PR_FIELDS" > "$tmp" \
      || { rm -f "$tmp"; die "could not list pull requests"; }
    jq -n --argjson n "$n" --argjson prs "$(prs_for "$n" "$tmp")" \
      --arg refs "$(git ls-remote --heads origin 2>/dev/null | sed 's#.*refs/heads/##')" '
      {kind: "issue", issue: $n, prs: $prs,
       branches: ([$refs | split("\n")[] | select(test("(^|[^0-9])\($n)([^0-9]|$)"))] - [$prs[].branch])}'
  fi
  rm -f "$tmp"
}

# comments.json: [{"path","line","body"}]; GitHub rejects lines outside the diff.
pr_review() {
  local pr="$1" event="$2" body="$3" comments="${4:-}" sha
  case "$event" in
    comment) event=COMMENT ;;
    request-changes) event=REQUEST_CHANGES ;;
    approve) event=APPROVE ;;
    *) die "pr-review: use comment|request-changes|approve" ;;
  esac
  [ -f "$body" ] || die "body file not found: $body"
  sha="${ASTROLABE_REVIEW_SHA:-}"
  [ -n "$sha" ] || die "set ASTROLABE_REVIEW_SHA to the commit that was reviewed"
  if [ -n "$comments" ]; then jq -e 'type == "array"' "$comments" >/dev/null || die "comments must be a JSON array"; fi
  jq -n --rawfile body "$body" --arg event "$event" --arg sha "$sha" \
    --slurpfile c "${comments:-/dev/null}" \
    '{body: $body, event: $event, commit_id: $sha,
      comments: [($c[0] // [])[] | {path, line, body, side: "RIGHT"}]}' \
    | gh api -X POST "$(api_repo)/pulls/$pr/reviews" --input - --jq .html_url
}

plugin_dir() { cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd; }

# Project .diffward/astrolabe.json is deep-merged over the plugin defaults; arrays replace.
config() {
  local defaults project
  defaults="$(plugin_dir)/templates/astrolabe.default.json"
  project="$(root)/.diffward/astrolabe.json"
  [ -f "$project" ] || project="$(root)/.claude/astrolabe.json" # location before 0.4.0
  if [ -f "$project" ]; then
    jq -s '.[0] * .[1]' "$defaults" "$project" | jq -r "${1:-.}"
  else
    jq -r "${1:-.}" "$defaults"
  fi
}

# Full output goes to a log; only the verdict and a failure's tail are printed.
# Runs nothing but the commands in the config, so allowing this script allows no others.
check() {
  local n="$1" d names name cmd log start code failed=0
  shift
  d="$(issue_dir "$n")"
  names="$(config '.checks | to_entries[] | select(.value != null) | .key')"
  if [ $# -gt 0 ]; then
    for name in "$@"; do
      echo "$names" | grep -qxF -- "$name" || die "no check named '$name' in the config"
    done
    names="$(printf '%s\n' "$@")"
  fi
  [ -n "$names" ] || { echo "no checks configured"; return 0; }
  while IFS= read -r name; do
    cmd="$(config ".checks[$(jq -n --arg k "$name" '$k')]")"
    log="$d/check-$(echo "$name" | tr -c 'A-Za-z0-9\n' '-').log"
    start=$SECONDS; code=0
    ( cd "$(root)" && bash -c "$cmd" ) > "$log" 2>&1 < /dev/null || code=$?
    if [ "$code" -eq 0 ]; then
      echo "pass  $name  $((SECONDS - start))s  $cmd"
    else
      failed=1
      echo "FAIL  $name  $((SECONDS - start))s  exit $code  $cmd"
      echo "      full log, $(grep -c '' "$log" || true) lines: $log"
      tail -n 40 "$log" | sed $'s/\x1b\\[[0-9;]*[A-Za-z]//g' | cut -c1-300
    fi
  done <<< "$names"
  return $failed
}

# Saves the newest report of a kind, own or the main issue's, and prints the file's path.
report() {
  local n="$1" kind="$2" d parent text
  case "$kind" in explore|root-cause|verify|review) ;; *) die "report: use explore|root-cause|verify|review" ;; esac
  pull "$n" || return 1
  d="$(issue_dir "$n")"
  # shellcheck disable=SC2046
  text="$(gh issue view "$n" $(gh_repo_args) --json comments \
    -q "[.comments[].body | select(startswith(\"<!-- astrolabe:$kind -->\"))] | last // empty")" || return 1
  if [ -n "$text" ]; then
    printf '%s\n' "$text" > "$d/$kind.md"
    echo "$d/$kind.md"
    return 0
  fi
  parent="$(parent_in "$d/body.md")"
  [ -z "$parent" ] || report "$parent" "$kind"
}

# Labels win over title prefixes; prints nothing when undecidable so the caller asks.
detect_type() {
  local n="$1" d cfg t
  d="$(issue_dir "$n")"
  [ -f "$d/issue.json" ] || die "issue #$n not pulled"
  cfg="$(config)"
  t="$(jq -r --argjson cfg "$cfg" '
    [.labels[].name | ascii_downcase | $cfg.types.labelMap[.] // empty] | first // empty
  ' "$d/issue.json")"
  if [ -z "$t" ]; then
    t="$(jq -r '.title | ascii_downcase
      | [capture("^\\s*\\[?(?<p>feat|feature|fix|bug|bugfix|hotfix|refactor|perf|chore|docs)\\]?\\s*(\\([^)]*\\))?\\s*[:\\]-]").p]
      | first // empty' "$d/issue.json")"
    case "$t" in
      feature) t=feat ;;
      bug|bugfix|hotfix) t=fix ;;
    esac
  fi
  echo "$t"
}

track_of() {
  config ".types.tracks[\"$1\"] // empty"
}

slug() {
  echo "$*" | tr '[:upper:]' '[:lower:]' \
    | sed -E 's/^\[?(feat|feature|fix|bug|bugfix|hotfix|refactor|perf|chore|docs)\]?(\([^)]*\))?[]:-]+//' \
    | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//' | cut -c1-40 | sed -E 's/-+$//'
}

# The coding tool running Astrolabe: installs land under each tool's own folder.
host() {
  local dir
  dir="$(plugin_dir)"
  if [ -n "${ASTROLABE_HOST:-}" ]; then
    case "$ASTROLABE_HOST" in
      claude-code|codex|antigravity) echo "$ASTROLABE_HOST"; return ;;
      *) die "ASTROLABE_HOST: use claude-code, codex or antigravity" ;;
    esac
  fi
  case "$dir/" in
    */.claude/*) echo claude-code; return ;;
    */.codex/*) echo codex; return ;;
    */.gemini/*|*/.agents/plugins/*) echo antigravity; return ;;
  esac
  if [ -n "${CODEX_HOME:-}" ]; then
    case "$dir/" in "${CODEX_HOME%/}"/*) echo codex; return ;; esac
  fi
  if [ -z "${CLAUDECODE:-}" ] && [ -n "${CODEX_SANDBOX:-}${CODEX_THREAD_ID:-}" ]; then echo codex; else echo claude-code; fi
}

# The flow command as the user has to type it in this tool.
flow_command() {
  case "$(host)" in
    codex) echo "\$astrolabe:flow $1" ;;
    antigravity) echo "/flow $1" ;; # its app lists plugin skills without the plugin name
    *) echo "/astrolabe:flow $1" ;;
  esac
}

# Prints the model to start an agent with, or nothing for "inherit".
# An agent's setting is either a model name or an object keyed by mode.
agent_model() {
  local agent="$1" mode="${2:-}" m h from=.agents
  h="$(host)" || return 1
  [ "$h" = claude-code ] || from=".hosts[\"$h\"].agents"
  m="$(config "$from[\"$agent\"] as \$a
    | if (\$a | type) == \"object\" then (\$a[\"$mode\"] // \$a.default // \"inherit\") else (\$a // \"inherit\") end")"
  case "$h:$m" in
    *:inherit|*:) ;;
    claude-code:sonnet|claude-code:opus|claude-code:haiku|claude-code:fable) echo "$m" ;;
    claude-code:*) die "agents.$agent${mode:+.$mode}: unknown model '$m' (use inherit, sonnet, opus, haiku or fable)" ;;
    antigravity:flash_lite|antigravity:flash|antigravity:pro) echo "$m" ;;
    antigravity:*) die "hosts.antigravity.agents.$agent${mode:+.$mode}: unknown model '$m' (use inherit, flash_lite, flash or pro)" ;;
    *) echo "$m" ;; # Codex model names change often; Codex rejects a wrong one itself
  esac
}

# Pure: facts JSON in, next stage out. Order mirrors the track tables in conventions.md.
next_from() {
  jq -r '
    def after_plan:
      if .openTasks > 0 then "implement"
      elif (.verified | not) then "verify"
      elif (.pr | not) or (.pushed | not) then "ship"
      else "done" end;
    if .closed then "done"
    elif (.track // "") == "" then "issue"
    elif (.children // []) != [] then
      if any(.children[]; .status == "active" or .status == "ready") then "sub-issue"
      elif all(.children[]; .status == "done") then "done"
      else "waiting" end
    elif .track == "light" then (if (.plan | not) then "plan" else after_plan end)
    elif .track == "fix" then
      if (.spec | not) then "spec"
      elif (.rootCause | not) then "root-cause"
      elif (.plan | not) then "plan"
      else after_plan end
    else
      if (.spec | not) then "spec"
      elif (.explore | not) and (.skipExplore | not) then "explore"
      elif (.plan | not) and (.design | not) and (.skipDesign | not) then "design"
      elif (.plan | not) then "plan"
      else after_plan end
    end
  ' "${1:--}"
}

# A sub-issue without its own design uses the main issue's.
design_of() {
  local n="$1" out parent
  pull "$n" || return 1
  out="$(section_get "$(issue_dir "$n")/body.md" design)"
  if [ -z "$out" ]; then
    parent="$(parent_in "$(issue_dir "$n")/body.md")"
    if [ -n "$parent" ]; then
      pull "$parent" || return 1
      out="$(section_get "$(issue_dir "$parent")/body.md" design)"
    fi
  fi
  [ -z "$out" ] || echo "$out"
}

facts() {
  local n="$1" skip="${2:-false}" d head up explore parent kids branch marker design
  pull "$n" || return 1
  d="$(issue_dir "$n")"
  # The issue's own branch, which need not be the one checked out.
  branch="$(jq -r '.branch // "HEAD"' "$d/state.json")"
  head="$(git rev-parse -q --verify "$branch" 2>/dev/null || echo none)"
  [ "$branch" = HEAD ] && branch=""
  up="$(git rev-parse -q --verify "$branch@{u}" 2>/dev/null || echo none)"
  marker='[.comments[].body | startswith("<!-- astrolabe:explore -->")] | any'
  # shellcheck disable=SC2046
  explore="$(gh issue view "$n" $(gh_repo_args) --json comments -q "$marker")"
  parent="$(parent_in "$d/body.md")"
  if [ "$explore" != true ] && [ -n "$parent" ]; then
    # shellcheck disable=SC2046
    explore="$(gh issue view "$parent" $(gh_repo_args) --json comments -q "$marker")"
  fi
  kids="$(children "$n")" || return 1
  design="$(design_of "$n")" || return 1
  jq -n \
    --slurpfile st "$d/state.json" \
    --rawfile spec "$d/spec.md" \
    --rawfile plan "$d/plan.md" \
    --arg head "$head" --arg up "$up" \
    --argjson explore "$explore" --argjson skip "$skip" \
    --arg design "$design" --argjson skipDesign "$(config '.design.enabled | not')" \
    --argjson kids "$kids" --arg parent "$parent" \
    --arg state "$(jq -r '.state // ""' "$d/issue.json")" \
    --argjson open "$(tasks_in "$d/plan.md" open | grep -c . || true)" '
    ($st[0]) as $s | {
      track: ($s.track // null),
      closed: ($state == "CLOSED"),
      parent: (if $parent == "" then null else ($parent | tonumber) end),
      children: $kids,
      spec: ($spec | test("\\S")),
      explore: $explore,
      skipExplore: $skip,
      design: ($design != ""),
      skipDesign: $skipDesign,
      rootCause: ($s.rootCause != null),
      plan: ($plan | test("\\S")),
      openTasks: $open,
      verified: (($s.verified // "") == $head),
      pr: (($s.pr // "") != ""),
      pushed: ($up == $head)
    }'
}

usage() {
  cat <<'EOF'
usage: sync.sh <command> [args]

  pull <issue> [--force]              refresh .diffward/astrolabe/<issue>/ if the issue changed
  show <issue> body|spec|plan         print cached content (pulls first)
  set-section <issue> <name> <file>   replace an astrolabe:<name> section in the issue body
  tick <issue> <task-id>              mark a plan task (e.g. T2) done on GitHub
  tasks <issue> [open|done|all]       list plan tasks as id<TAB>status<TAB>text
  next <issue> [skip-explore:true|false]  {next, resume, facts}: the stage flow should run next, and the command that resumes flow
  design <issue>                      approved design, own or the main issue's; empty if none
  children <issue>                    sub-issues with status done|review|active|ready|blocked
  parent <issue>                      parent issue number; empty if none
  sub-create <parent> <title> <body-file> [label]  create and link a sub-issue, print its number
  sub-link <parent> <issue>           link an existing issue as a sub-issue
  review-target <issue-or-pr>         the PRs and branches of an issue, or the issues of a PR
  pr-review <pr> <comment|request-changes|approve> <body-file> [comments-json]
                                      post a PR review; needs ASTROLABE_REVIEW_SHA
  report <issue> <explore|root-cause|verify|review>
                                      save the newest report to a file, print its path; empty if none
  check <issue> [name...]             run the configured checks; prints verdicts, logs the rest
  comment <issue> <file>              post a comment
  stage <issue> <spec|planned|in-progress|review>
  ensure-labels                       create the astrolabe:* stage labels
  state <issue> get <key>
  state <issue> set <key> <json>
  dir <issue>                         print the cache directory
  config [jq-filter]                  effective config (defaults + .diffward/astrolabe.json)
  detect-type <issue>                 feat|fix|... from labels or title; empty if unknown
  track <type>                        feat|fix|light
  slug <text>                         branch-safe slug
  agent-model <agent> [mode]          model for an agent; empty means inherit
  host                                claude-code, codex or antigravity

  section-get <body-file> <name>          offline helpers
  section-set <body-file> <name> <file>
  tick-in <body-file> <task-id>
  tasks-in <plan-file> [open|done|all]
  next-from <facts-json-file|->
  children-from <split-file> <issues-json-file>
  prs-for <issue> <prs-json-file>

env: ASTROLABE_REPO=owner/name  ASTROLABE_ROOT=/path/to/repo  ASTROLABE_HOST=<tool>
EOF
}

main() {
  local cmd="${1:-}"; [ $# -gt 0 ] && shift
  case "$cmd" in
    section-get) section_get "$@" ;;
    section-set) section_set "$@" ;;
    tick-in) tick_in "$@" ;;
    tasks-in) tasks_in "$@" ;;
    next-from) need jq; next_from "$@" ;;
    prs-for) need jq; prs_for "$@" ;;
    review-target) need gh; need jq; review_target "$@" ;;
    pr-review) need gh; need jq; pr_review "$@" ;;
    children-from) need jq; children_from "$@" ;;
    children) need gh; need jq; children "$@" ;;
    design) need gh; need jq; design_of "$@" ;;
    parent) need gh; need jq; parent_of "$@" ;;
    sub-create) need gh; need jq; sub_create "$@" ;;
    sub-link) need gh; sub_link "$@" ;;
    agent-model) need jq; agent_model "$@" ;;
    host) host ;;
    next)
      need gh; need jq
      f="$(facts "$1" "${2:-false}")"
      echo "$f" | jq --arg next "$(echo "$f" | next_from)" --arg resume "$(flow_command "$1")" \
        '{next: $next, resume: $resume, facts: .}' ;;
    tasks) need gh; need jq; pull "$1"; tasks_in "$(issue_dir "$1")/plan.md" "${2:-all}" ;;
    pull) need gh; need jq; pull "$@" ;;
    show)
      need gh; need jq; pull "$1"
      cat "$(issue_dir "$1")/${2:-body}.md" ;;
    set-section) need gh; need jq; set_section "$@" ;;
    tick) need gh; need jq; tick "$@" ;;
    report) need gh; need jq; report "$@" ;;
    check) need jq; check "$@" ;;
    comment) need gh; comment "$@" ;;
    stage) need gh; stage "$@" ;;
    ensure-labels) need gh; ensure_labels ;;
    state) need jq; state "$@" ;;
    dir) issue_dir "$1" ;;
    config) need jq; config "$@" ;;
    detect-type) need jq; detect_type "$@" ;;
    track) need jq; track_of "$@" ;;
    slug) slug "$@" ;;
    ""|-h|--help|help) usage ;;
    *) usage >&2; exit 2 ;;
  esac
}

main "$@"
