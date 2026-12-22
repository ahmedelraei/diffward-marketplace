---
name: explore
description: Investigate a GitHub issue in the codebase before planning. For features (feat, refactor, perf) it runs an impact analysis covering the files to change, dependents, contracts, tests and risks. For bugs (fix) it runs a root-cause investigation that reproduces the bug and traces it to file:line. Posts the report on the issue. Use when the user asks what a change would touch, what would break, the blast radius, or why a bug happens.
argument-hint: "<#issue> [--type …] [--mode impact|root-cause]"
---

# astrolabe: explore

First read `../../references/conventions.md` (relative to this skill's directory), unless its text is already in this conversation.

## 1. Load
1. `sync pull N`, then resolve the type and track.
2. Mode: `--mode` if given; otherwise `root-cause` for the fix track and `impact` for everything else. The light track usually needs neither: say so, and continue only if the user asks.
3. The mode needs input to work from. `impact` needs `spec.md` (otherwise offer `/astrolabe:spec N`). `root-cause` needs the bug report in `spec.md`, or at least repro information in the issue body.
4. If a report for this mode already exists (`sync report N explore` or `sync report N root-cause` prints a path) and the spec has not changed since it was posted, show it and ask whether to re-run.

## 2. Investigate
Run the **`astrolabe-explorer`** agent (registered as `astrolabe:astrolabe-explorer`) on the model from `sync agent-model explorer impact` or `sync agent-model explorer rootCause`. If that prints nothing, pass no model, so the agent inherits the session's. Give it:
- the mode;
- the issue number, title and URL;
- the path of `spec.md` (the spec or the bug report);
- for root-cause, the repro details and error output from the body and comments that are not in it;
- the scratch directory: the output of `sync dir N`.

For a large repo or a change that spans several areas, run one explorer per area in parallel, each given its own area, then merge their reports into one and drop duplicates.

Read the report critically before publishing it. Spot-check two or three of its `path:line` claims, opening only those lines. If a claim does not hold up, fix it or remove it. Never publish a claim you could not confirm.

## 3. Publish
- **impact:** write `<!-- astrolabe:explore -->`, then `### Impact analysis`, then the report, to a file, and run `sync comment N <file>`.
- **root-cause:**
  1. Gate `after-root-cause`: when the gate is configured, write the full root-cause report in the chat and wait for a yes (conventions: Asking for approval).
  2. Write `<!-- astrolabe:root-cause -->`, then `### Root cause`, then the report, and run `sync comment N <file>`.
  3. `sync state N set rootCause '{"file":"…","line":…,"summary":"…"}'`.
  4. If the bug did not reproduce, or the causes are only ranked hypotheses, do not set `rootCause`. Ask the user how to proceed (more repro information, or pick a hypothesis).

Report the headline findings in three to five lines and the next step from `sync next N` (usually `/astrolabe:design N`). If the report has open logic questions, ask the user about them now, and update the spec when an answer changes it. Technical ones go to `/astrolabe:design`. Never carry either into the plan.
