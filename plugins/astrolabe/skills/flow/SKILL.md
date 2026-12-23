---
name: flow
description: Run the whole Astrolabe pipeline for a GitHub issue, from issue to pull request, choosing the stages by the issue's track. Features go spec → explore → design → plan → implement → verify → ship. Fixes go bug report → root cause → plan → implement → verify → ship. Chores and docs go plan → implement → verify → ship. A large feature is split into sub-issues, and flow works through them, one pull request each. It stops at the configured approval gates and resumes from wherever the issue stands. Use when the user asks to take an issue end to end, work on an issue, fix a bug from an issue, or continue an Astrolabe issue.
argument-hint: "<#issue | \"idea or bug description\"> [--type …] [--until <stage>] [--from <stage>] [--skip-explore] [--no-pause] [--draft] [--all]"
---

# astrolabe: flow

First read `../../references/conventions.md` (relative to this skill's directory), unless its text is already in this conversation.

`flow` decides which stage runs next and hands it to that stage's skill. It does no stage work itself. Each stage skill keeps its own rules, gates and safety checks; `flow` never weakens them.

## 1. Start
- With free text instead of an issue number, run `/astrolabe:issue "<text>"` first. It drafts the issue and asks before creating it. Continue with the new number.
- With `--type`, pass it on to the first stage that resolves the type.
- If `.diffward/astrolabe.json` is missing, suggest `/astrolabe:init` once, then go on with the defaults.

## 2. Decide the next stage
Run `sync next N [true|false]`, passing `true` when `--skip-explore` was given. It prints `{next, resume, facts}`. `resume` is the command the user types to run `flow` on this issue in the current tool. The decision in `next` is final unless the user asked for something else:

| `next` | Run |
|---|---|
| `issue` | `/astrolabe:issue N` (resolves the type and track) |
| `spec` | `/astrolabe:spec N` |
| `explore` | `/astrolabe:explore N` |
| `root-cause` | `/astrolabe:explore N --mode root-cause` |
| `design` | `/astrolabe:design N` |
| `plan` | `/astrolabe:plan N` |
| `implement` | `/astrolabe:implement N` |
| `verify` | `/astrolabe:verify N` |
| `ship` | `/astrolabe:ship N` (add `--draft` if given) |
| `sub-issue` | Work on the next sub-issue: section 4 |
| `waiting` | Every open sub-issue is in review or blocked: section 4 |
| `done` | Report the PR and stop. For a split issue: section 4 |

- `--from <stage>` re-runs that stage once even though it is complete, for example after the spec changed. After it, go back to `sync next`.
- `--until <stage>` stops after that stage finishes (e.g. `--until plan` to review the plan before any code is written).
- `--no-pause` skips the stop for a fresh session (section 3).
- `--all` keeps going through the sub-issues that are ready instead of stopping after one (section 4).
- Before the first stage, tell the user in one line where the issue stands and which stages are left, e.g. `#42 fix · root cause → plan → implement → verify → ship`.

## 3. Loop
Invoke the stage's skill (the Skill tool, `astrolabe:<name>`, with the issue number and options as arguments), then run `sync next N` again. Repeat until `done`, until `--until` is reached, or until a stop condition below.

**Stop, and do not continue to the next stage, when:**
- the user declines or wants changes at a gate. Apply their changes inside the same stage, or stop if they want to stop;
- a stage reports that it stopped: a blocker, a failed check, a missing tool, a question only the user can answer;
- `verify` returns `changes needed`. Show the blocking findings and offer the routes `verify` suggests. Do not re-plan or re-implement on your own;
- `sync next` returns the same stage twice in a row, which means the stage did not complete. Report it rather than looping.

**Pause for a fresh session** when all of these hold:
- the plan, or the split into sub-issues, was just published;
- the track is `feat`, and this session also ran `spec`, `explore` or `design` for the issue;
- `sync config .flow.pauseAfterPlan` is `true`, and `--no-pause` was not given.

By then the conversation is full of questions and drafts that building does not need, and every later step would re-read them. Everything that matters is on GitHub. Stop, and say so in two lines: the plan is saved, and building is cheaper in a new session (or after `/clear`) with the `resume` command. If the user would rather go on here, go on.

When `flow` stops before `done`, end with the exact command that resumes: `resume` from the last `sync next N`, copied as printed, plus any options still in effect.

## 4. Sub-issues
`plan` may split a large feature (`/astrolabe:split`). From then on `sync next N` works from the sub-issues in `facts.children`, each with a status: `done` (closed), `review` (PR open), `active` (started), `ready`, or `blocked` (waits for a sibling to be merged).

- **`sub-issue`:** show the list with statuses in a few lines. Take the first `active` one, otherwise the first `ready` one, and run this whole flow on it: its own `sync next`, stages, gates, branch and PR. Its spec was approved in the split and it inherits the main issue's design, so it starts at `plan`. `--draft` carries over. `--until` applies to the sub-issue.
- **After its PR is open, stop** and report what can start next, with the command to run in a new session. With `--all`, run `sync next N` again and go on while it returns `sub-issue`.
- **`waiting`:** list the PRs to merge and what each one unblocks, then stop. Never merge them, and never start a blocked sub-issue on top of an unmerged branch.
- **`done`:** every sub-issue is closed. Go through the main issue's acceptance criteria one by one, and say which sub-issue delivered each. Name any that were closed without being delivered. If all are met, tell the user the main issue can be closed. Do not close it yourself.

When run on a sub-issue directly (`sync parent N` prints a number), work on that one only.

## 5. Gates
Gates belong to the stage skills (`after-spec`, `after-root-cause`, `after-plan`, `before-pr`, configured per track). The design has its own approval, which is on whatever the gates say. `flow` adds none and skips none. Between gates it keeps going without asking "continue?". The user chose the gates in the config, and `--until` exists for an extra stop.

## 6. Finish
Report on one screen:
- the issue, its type and track, and the PR URL (draft or not);
- for a sub-issue, the main issue's progress (e.g. `2 of 5 done, 1 in review`) and what can start next;
- one line per stage that ran this time, with its key result: acceptance-criteria count, root cause `file:line`, the main design decisions, the number of tasks and commits, the verify verdict;
- follow-ups the agents raised that are out of scope. Offer to open each one as an issue with `/astrolabe:issue`. Do not open any without a yes.
