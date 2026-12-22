---
name: spec
description: Write or update the spec for a GitHub issue and store it in the issue body. For features (feat, refactor, perf) it writes goal, scope, non-goals and acceptance criteria; for bugs (fix) it writes a bug report with repro steps, expected vs actual, environment and severity. Use when the user asks to spec, scope, define or write up an issue, or to turn a bug report into something actionable.
argument-hint: "<#issue> [--type feat|fix|refactor|perf|chore|docs]"
---

# astrolabe: spec

First read `../../references/conventions.md` (relative to this skill's directory), unless its text is already in this conversation.

## 1. Load
1. `sync pull N`, then resolve the type and track.
2. Track `light` (chore, docs): a spec is not needed. Say so and point to `/astrolabe:plan N`, unless the user asks for a spec anyway; then use the feat template.
3. Read `body.md`, the comments (`gh issue view N --comments`) and any existing `spec.md`.
4. Look at the code just enough to make the spec concrete: find the modules, endpoints, screens or commands the issue names (Grep or Glob for the terms it uses, and read the matching lines rather than whole files). Deep impact analysis belongs to `/astrolabe:explore`; do not do it here.

## 2. Fill the gaps
List what the template needs and the issue does not say. Do not ask about what the code or the issue's linked documents already answer.

**Settle every open question before drafting.** An open question is any point where you would otherwise assume something that changes the scope, the acceptance criteria, stored data or validation. Contradictions in the source documents count too. Technical choices that do not change what the user gets (tables, endpoints, queues, libraries) are asked later, in `/astrolabe:design`: note them in your report, not in the spec.

1. Ask the user about all of them, in batches of up to four, until none are left. Give each one a recommended answer and say in a line what it affects. These are short choices, so a question dialog is fine.
2. If the answers raise new questions, ask those as well.
3. Write the answers into the scope, non-goals and acceptance criteria as decisions, not as questions.
4. Only when the user says they cannot answer, because someone else has to (a vendor, a regulator, another team), ask which default to build with meanwhile. Record it under **Waiting on others** with who must answer, the agreed default, and what changes if the answer differs.

Never pick an answer silently, and never show a draft for approval that lists a question you have not asked.

- **feat track:** every acceptance criterion must be checkable by a test, a command or a concrete observation. Write "works correctly" nowhere.
  - `refactor`: add the criterion "Observable behaviour is unchanged: existing tests pass without modification" (name the tests or suite when known).
  - `perf`: add a criterion with the metric, how it is measured, the baseline (measure it now if it is cheap, otherwise mark it "to measure in T1") and the target.
- **fix track:** the bug report must let someone else reproduce the bug.
  - If the repro steps are missing or vague, ask for them. If the user cannot give any, write `Repro: unknown` and list what is known; the root-cause step will try to reproduce it.
  - Copy error messages and stack traces exactly, trimmed to the relevant lines.
  - Severity: `critical` (data loss, security, outage), `high` (main flow broken, no workaround), `medium` (workaround exists), `low` (cosmetic).

## 3. Write
1. Check that section 2 left nothing open. Then fill `$PLUGIN/templates/<track>/spec.md` into a temp file in `.diffward/astrolabe/N/`. Delete template lines that do not apply.
2. If a spec already exists, show what changes. If a plan exists too, warn that the plan may now be stale and suggest re-running `/astrolabe:plan N` afterwards. If the issue is split (`sync children N`), name the open sub-issues whose specs the change affects.
3. Gate `after-spec`: when it is configured for this track (by default only the feat track has it), write the full spec in the chat and wait for a yes (conventions: Asking for approval). Otherwise publish straight away.
4. `sync set-section N spec <file>`.
5. Mirror to `<paths.specs>/N-<slug>.md` when `storage` is `local` or `both`.
6. `sync stage N spec` (when labels are on) and `sync state N set stage '"spec"'`.

Report the issue URL, the number of acceptance criteria (or the severity for a bug), anything under Waiting on others, and the next step:
- feat track: `/astrolabe:explore N`, or straight to `/astrolabe:plan N` for small changes;
- fix track: `/astrolabe:plan N`, which finds the root cause first.
