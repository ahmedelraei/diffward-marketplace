---
name: ship
description: Ship the work for a GitHub issue. Puts the work on the issue's branch, commits what is left with a conventional message, runs the configured checks, pushes and opens (or updates) a pull request whose body comes from the spec, plan and root cause, and links the issue so that merging closes it. Use when the user asks to ship, open a PR, push or submit the work on an issue.
argument-hint: "<#issue> [--draft]"
---

# astrolabe: ship

First read `../../references/conventions.md` (relative to this skill's directory), unless its text is already in this conversation.

## 1. Load
1. `sync pull N`, then resolve the type and track. Read `spec.md`, `plan.md` and `state.json`.
2. Get the base branch from `sync config .baseBranch`, the branch name from the config pattern, and the current branch from `git branch --show-current`.

## 2. Get the work onto the issue branch
- **On the issue branch** (`state.branch` or the name the pattern gives): continue.
- **On the base branch:**
  - with no local commits ahead of `origin/<base>` (`git rev-list --count origin/<base>..HEAD` is 0): `git switch -c <branch>`. Uncommitted changes move with it.
  - with local commits ahead: stop. Explain that the commits are on the base branch and ask the user how to move them. Do not reset anything yourself.
- **On some other branch:** ask whether to ship from it as it is or to stop.

Save the branch with `sync state N set branch '"<branch>"'`.

## 3. Commit what is left
If `git status --porcelain` shows changes:
1. Show them grouped by file. Leave out anything that looks unrelated, generated or secret (`.env*`, keys, build output) and say so.
2. Ask before committing. Commit with `<type>(<scope>): <summary> (#N)`, split into one commit per plan task when the changes clearly map to tasks.

If there are no commits ahead of the base branch, there is nothing to ship: say so and stop.

## 4. Pre-flight
1. **Plan:** list any unticked tasks. If there are some, ask whether to ship anyway, which suggests opening the PR as a draft.
2. **Checks:** if `state.verified` is not the current `HEAD` sha, run `sync check N`. A failing check stops the ship: report the failing output (trimmed) and stop.
3. **Fix track:** confirm the repro test from T1 exists in the diff (`git diff origin/<base>...HEAD --stat`) unless `types.requireReproTest.fix` is false.
4. If `git fetch origin <base>` shows that the base branch has moved and `git merge-tree` reports conflicts, stop and tell the user. Do not rebase on your own.

## 5. PR content
Fill `$PLUGIN/templates/<track>/pr-body.md` (the light track uses the feat template):
- **Title:** `<type>(<scope>): <issue title in imperative form>`.
- **feat and light:** What = the spec's goal in one or two sentences; How = the approach and main decisions from the approved design (`sync design N`), with its most useful diagram, or the plan tasks summarised when there is no design; Acceptance criteria = the spec's criteria, checked only where a check or test proves them.
- **fix:** Root cause = `state.rootCause` (`file:line` and the summary); Fix = what changed and why it is minimal; Regression test = the test from T1.
- Write it from the spec, the plan, the design and `git log --oneline`, not by re-reading the diff.
- **Verification:** the checks run and their results; no claims beyond what actually ran.
- The issue reference is `Closes #N` for feat and light, and `Fixes #N` for fix.
- For a sub-issue (`sync parent N` prints a number), add `Part of #<parent>` on its own line. Never write `Closes` or `Fixes` for the main issue: merging one part must not close it.

## 6. Push and open
1. Gate `before-pr`: write the full PR in the chat (title, whole body, base and head branches, draft or not) and wait for a yes (conventions: Asking for approval). Even when the gate is turned off, opening a PR needs the user's yes the first time in a session.
2. `git push -u origin <branch>`. Never force. If the push is rejected, stop and report.
3. If a PR already exists for the branch (`gh pr view <branch> --json url,state`), update it with `gh pr edit --title … --body-file …`. Otherwise run `gh pr create --base <base> --head <branch> --title … --body-file … [--draft]`.
4. `sync state N set pr '"<url>"'`, `sync state N set stage '"review"'` and `sync stage N review` when labels are on.

Report the PR URL, whether it is a draft, the checks that ran, and anything left out of the commit. Never merge the PR.
