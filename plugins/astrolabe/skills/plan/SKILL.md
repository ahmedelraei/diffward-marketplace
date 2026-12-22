---
name: plan
description: Turn a GitHub issue's spec into an ordered checklist of commit-sized tasks and store it in the issue body. For bugs (fix track) it first finds and records the root cause, then plans failing test → minimal fix → regression check. For chores and docs it writes a single-task plan. Use when the user asks to plan, break down, or find the root cause of an issue.
argument-hint: "<#issue> [--type feat|fix|refactor|perf|chore|docs]"
---

# astrolabe: plan

First read `../../references/conventions.md` (relative to this skill's directory), unless its text is already in this conversation.

## 1. Load
1. `sync pull N`, then resolve the type and track.
2. Read `spec.md`, `plan.md`, `state.json` and the newest report (the file `sync report N explore` or `sync report N root-cause` prints). For later decisions, read only the comments people wrote: `gh issue view N --json comments -q '.comments[] | select(.body | startswith("<!-- astrolabe:") | not) | "\(.author.login): \(.body)"'`.
3. feat and fix tracks need a spec. If `spec.md` is empty, say so and offer to run `/astrolabe:spec N` first.
4. If `sync children N` is not empty, this issue is already split: do not plan it. Point to its sub-issues.
5. If `sync parent N` prints a number, this is a sub-issue. Also read the main issue's spec; `sync report N explore` already falls back to its report. Plan only this slice.
6. feat track: read the approved design (`sync design N`). If there is none and `sync config .design.enabled` is `true`, offer `/astrolabe:design N` first. The plan carries out the design. If a task would have to depart from it, take that back to the user instead of planning around it.
7. Settle open questions first. If the spec has unanswered questions or "Assumed" points (specs written by older versions can), or the explore report does, ask the user and update the spec with `sync set-section N spec <file>` before planning.

## 2. Root cause (fix track only)
If `state.rootCause` is set and the bug report has not changed since, show the recorded cause and go on.

Otherwise, run the root-cause investigation exactly as `/astrolabe:explore` does in `root-cause` mode (`../explore/SKILL.md`, sections 2 and 3). That covers the `astrolabe-explorer` agent, spot-checking its claims, the `after-root-cause` gate, the `<!-- astrolabe:root-cause -->` comment and `state.rootCause`. If no confirmed cause comes out of it, stop here: do not plan a fix for a guessed cause.

**Choosing the fix:** if there is more than one reasonable way to fix it, or the fix changes an API, stored data or how components talk to each other, ask the user which way to go before planning, with the trade-offs and a recommendation. When the structure or flow changes, show a small drawn before-and-after diagram with the question (see `/astrolabe:design`, section 4). A plain one-place fix needs neither.

## 3. Plan
Write the tasks into a temp file from `$PLUGIN/templates/<track>/plan.md` (the light track uses the feat template).

- Task lines are always `- [ ] T<n> — <task> · done when: <check>`; `sync tick` depends on this format.
- One task is one commit and leaves the build green. The tests for a change belong in the same task as the change.
- Order tasks so that each one builds only on the ones before it. Name the files or modules each task touches.
- Where the order allows it, keep tasks in the same files or module next to each other: `implement` gives neighbours to one agent. Do not cut one small change into several tasks.
- **feat track:** use the spec's acceptance criteria, the approved design and the explore report. Cover every acceptance criterion with at least one task, and write the AC id into the task (`(AC2)`). Then do the size check below.
  - `perf`: T1 measures the baseline unless the spec already has it; the last task measures again.
  - **Size check** (skip it when `sync config .split.enabled` is false, or for a sub-issue): if the draft needs more than `split.maxTasks` tasks, or holds parts that could be merged and used separately, do not publish it. Tell the user why it is large, name the likely slices in a line each, and ask: split into sub-issues (recommended), or keep one plan? This is a short choice, so a question dialog is fine. On split, continue with `/astrolabe:split N` and write no plan. For a sub-issue that is still too large, say so and suggest adding a sibling.
- **fix track:** keep the fixed shape:
  - T1 adds a test that reproduces the bug. It must fail on the current code.
  - T2 is the minimal fix at the root cause. Add no refactors or unrelated cleanups; note them as follow-ups instead.
  - T3 is the regression check over the blast-radius paths.
  - If `types.requireReproTest.fix` is false and the bug cannot be tested automatically, T1 becomes "Document manual repro steps" with the steps written into the task, and `verify` asks for manual confirmation.
- **light track:** a single task, unless the change clearly needs more.

**Re-planning:** when a plan already exists, keep the ticked tasks exactly as they are and keep task ids stable. Rewrite only the unticked tasks, and give new tasks the next free id.

## 4. Write
1. Gate `after-plan`: when the gate is configured for this track, write the full plan in the chat and wait for a yes (conventions: Asking for approval).
2. `sync set-section N plan <file>`.
3. Mirror to `<paths.plans>/N-<slug>.md` when `storage` is `local` or `both`.
4. `sync stage N planned` (when labels are on) and `sync state N set stage '"planned"'`.

Report the number of tasks, the root cause for a fix, and the next step: `/astrolabe:implement N`.
