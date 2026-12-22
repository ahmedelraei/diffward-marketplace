---
name: verify
description: Verify the work on a GitHub issue's branch before shipping. It runs all configured checks, has a reviewer agent compare the diff with the spec's acceptance criteria (or the bug report), and for fixes proves the repro test failed before the fix and passes after it. Posts the result on the issue. Use when the user asks to verify, check, test or review an issue's work, or whether it is ready to ship.
argument-hint: "<#issue>"
---

# astrolabe: verify

First read `../../references/conventions.md` (relative to this skill's directory), unless its text is already in this conversation.

## 1. Load
1. `sync pull N`, then resolve the type and track. Read `spec.md`, `plan.md` and `state.json`.
2. Use `state.branch` if it is set; otherwise the current branch, provided it is not the base branch. Run `git fetch origin <base>`. The diff under review is `git diff origin/<base>...HEAD`.
3. The working tree must be clean: verification is recorded against a commit. If it is not clean, ask the user to commit the changes (or run `/astrolabe:implement`), and stop.
4. List open plan tasks (`sync tasks N open`). Verification still runs, but the result can be `pass` only when no tasks are open.

## 2. Checks
Run `sync check N`: every configured check, the whole suite rather than a narrow subset. Record each command, pass or fail, its duration and, for a failure, the key output lines.

## 3. Track-specific proof
- **fix track**, with `state.reproTest` set:
  1. HEAD: run `reproTest.cmd`. It must pass.
  2. Before the fix: `git switch --detach <reproTest.failedAt>`, run the same command (it must fail), then `git switch <branch>`. Always switch back, even when the command errors, and confirm with `git branch --show-current`.
  3. If either result is wrong, it is a blocking finding.
- **fix track**, manual repro (`types.requireReproTest.fix` is false): give the user the repro steps from the bug report and ask them to confirm the bug no longer happens. Record their answer as stated.
- **refactor:** `git diff origin/<base>...HEAD --stat` must show no modified existing test files. If any were modified, that is a blocking finding unless the spec allows it.
- **perf:** the before and after measurements from the plan's first and last tasks must both exist. Re-run the measurement on HEAD when it is cheap. A missed target is a blocking finding.

## 4. Review
Run the **`astrolabe-reviewer`** agent (registered as `astrolabe:astrolabe-reviewer`) on the model from `sync agent-model reviewer` (pass no model when it prints nothing). Give it:
- the base (`origin/<base>`), the issue number and title;
- the path of `spec.md`, which holds the acceptance criteria (feat) or the bug report (fix); for a fix also `state.rootCause` and the regression paths from T3;
- the path of the approved design, when there is one: `sync design N > "$(sync dir N)/design.md"`;
- the type, so it applies the refactor and fix rules.

Check each blocking finding before reporting it: open the lines around the cited `path:line` and confirm the failing scenario holds. Downgrade or drop the findings you cannot confirm, and say so.

## 5. Result
The result is `pass` only if every check is green, the track proof holds, no plan tasks are open, and no confirmed blocking finding remains. Anything else is `changes needed`.

1. Write a comment starting with `<!-- astrolabe:verify -->`:
   - `### Verification — <pass | changes needed> @ <short sha>`;
   - a checks table;
   - the track proof result;
   - the reviewer's acceptance table;
   - the confirmed findings, blocking ones first.

   Then post it with `sync comment N <file>`.
2. On `pass`: `sync state N set verified '"<HEAD sha>"'`. On `changes needed`: `sync state N set verified null`.
3. Report the result in a few lines. On `pass`, the next step is `/astrolabe:ship N`. On `changes needed`, list the blocking items and offer the fix route: small fixes go through `/astrolabe:implement N --task` after `/astrolabe:plan N` re-plans (it adds tasks, keeping ticked ones), and findings that question the spec go back to `/astrolabe:spec N`.

Never edit code in this skill. Verification reports; it does not repair.
