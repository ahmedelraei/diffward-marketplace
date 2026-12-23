---
name: init
description: Set up Astrolabe in the current repository. Checks git, gh and jq, detects the base branch and the lint/typecheck/test commands, writes .diffward/astrolabe.json, and creates the stage labels. Use when the user asks to set up or configure Astrolabe, or when another Astrolabe skill finds no .diffward/astrolabe.json.
argument-hint: "[--force]"
---

# astrolabe: init

First read `../../references/conventions.md` (relative to this skill's directory), unless its text is already in this conversation.

## 1. Preconditions
- `git rev-parse --show-toplevel` succeeds. Otherwise stop: Astrolabe works inside a git repository.
- `gh auth status` succeeds and `gh repo view --json nameWithOwner` resolves a GitHub repo. Otherwise tell the user to run `gh auth login`, or to add a GitHub remote, and stop.
- `jq --version` succeeds.
- If `.diffward/astrolabe.json` (or the older `.claude/astrolabe.json`) exists and `--force` was not passed, show the effective config (`sync config`) and ask what to change instead of rewriting it.

## 2. Detect
- **Base branch:** `gh repo view --json defaultBranchRef -q .defaultBranchRef.name`.
- **Checks:** look at the files the repo actually has and take only commands that exist:
  - `package.json` scripts named `lint`, `typecheck` / `type-check` / `tsc`, `test`. Use the package manager from the lockfile: `pnpm-lock.yaml` → `pnpm`, `yarn.lock` → `yarn`, `bun.lockb` / `bun.lock` → `bun`, otherwise `npm run`. If there is no typecheck script but a `tsconfig.json` exists, use `<pm> exec tsc --noEmit`.
  - `Makefile` targets `lint`, `typecheck`, `test`.
  - `pyproject.toml`: `ruff check .`, `mypy .` (or `pyright`) and `pytest` when they are configured or installed.
  - `go.mod`: `go vet ./...` and `go test ./...`. `Cargo.toml`: `cargo clippy` and `cargo test`.
  - Leave a check `null` rather than invent one.
- **Type labels:** `gh label list --json name -q '.[].name'`. Map existing labels to types where the meaning is clear (e.g. `defect` → `fix`, `type: feature` → `feat`) and add them to `types.labelMap`.

## 3. Confirm
Show the proposed `.diffward/astrolabe.json`. Only include keys that differ from the plugin defaults (`sync config` without a project file prints the defaults), plus `checks` and `baseBranch`. Ask about:
- `storage`: `github` (default), `local` or `both`, and `paths` if the user picks local or both.
- `branch` pattern and `commits` style if they want something other than `{type}/{issue}-{slug}` with Conventional Commits.
- Gates per track if they want fewer or more stops.
- Design (`design`): features get a design with diagrams, which the user approves before the plan. `approve: false` publishes it without asking; `enabled: false` skips it.
- Splitting (`split`): large features are offered as sub-issues when a plan needs more than `maxTasks` tasks (default 8). `enabled: false` turns the offer off.
- Token use: features stop after the plan so that building starts in a fresh, cheaper session (`flow.pauseAfterPlan`), and one agent does up to three related tasks (`implement.tasksPerAgent`). Keep the defaults unless the user asks.
- Agent models (`agents`): by default every agent inherits the session's model, except impact mapping, which runs on `sonnet`. In Codex and Antigravity every agent inherits by default, and `hosts.<name>.agents` changes that. Offer a cheaper model only where it is safe (impact mapping), and keep root cause and review on `inherit` unless the user asks otherwise.

## 4. Write
After the user confirms:
1. Write `.diffward/astrolabe.json`.
2. If the older `.claude/astrolabe.json` exists, carry its settings over and remove it, and tell the user. Also remove an `.astrolabe/` line from `.gitignore` if there is one: the working copy in `.diffward/astrolabe/` ignores itself.
3. If `labels` is true, ask before creating labels in the repo, then run `sync ensure-labels`.
4. Run any configured check once, briefly, to confirm the command exists (stop at the first one that fails to start; a failing test suite is fine, a "command not found" is not).

Finish with a short summary: the repo, the base branch, the checks, the storage mode, and the next step: `/astrolabe:issue <number>` or `/astrolabe:issue "<idea>"`.
