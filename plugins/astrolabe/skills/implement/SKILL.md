---
name: implement
description: Implement a GitHub issue's Astrolabe plan task by task on the issue branch. Each task goes to an implementer agent, then through the configured checks, then into one conventional commit, and its checkbox is ticked on GitHub. For bug fixes it proves the repro test fails before the fix and passes after. Resumes where it stopped. Use when the user asks to implement, build, code, continue or resume an issue's plan.
argument-hint: "<#issue> [--task T<n>] [--step]"
---

# astrolabe: implement

Read `../../references/conventions.md` (relative to this skill's directory) first.

## 1. Load
1. `sync pull N`, then resolve the type and track. Read `spec.md`, `state.json` and `state.rootCause` for the fix track.
2. `sync tasks N open` lists the tasks left. If there is no plan, offer `/astrolabe:plan N`. If no tasks are open, say so and point to `/astrolabe:verify N`.
3. Fix track: if `state.rootCause` is missing, stop and point to `/astrolabe:explore N` or `/astrolabe:plan N`.
4. Sub-issues: if `sync children N` is not empty, stop: the code belongs in the sub-issues, not here. If `sync parent N` prints a number, look N up in `sync children <parent>`. When it is `blocked`, stop and name the sub-issues that must be merged first.
5. Arguments: `--task T<n>` runs only that task. `--step` pauses for the user after each task. By default all open tasks run in order.

## 2. Branch
1. If `git check-ignore -q .astrolabe` fails, stop and offer to gitignore it.
2. If `git status --porcelain` is not clean, show the changes and ask: keep them and continue, or stop. Never stash or discard them yourself.
3. If `state.branch` exists locally, switch to it. Otherwise run `git fetch origin <base>` and `git switch -c <branch> origin/<base>`, with the name from the config pattern. Save it in state.
4. `sync stage N in-progress` (when labels are on) and `sync state N set stage '"in-progress"'`.

## 3. Resume check
For each open task, look for a commit on the branch whose message has the trailer `Astrolabe-Task: T<n>` (`git log origin/<base>..HEAD --grep "Astrolabe-Task: T<n>$"`). If one exists, the task was committed but not ticked: run `sync tick N T<n>` and skip it.

## 4. Task loop
For each open task, in plan order:

1. **Delegate.** Run the **`astrolabe-implementer`** agent (registered as `astrolabe:astrolabe-implementer`) on the model from `sync agent-model implementer` (pass no model when it prints nothing). Give it:
   - the task line, its `done when` check, and the files or modules it names;
   - the approved design (`sync design N`), when there is one, as binding;
   - the spec (feat) or the bug report plus `state.rootCause` (fix);
   - one line per finished task, saying what it did, so the agent knows what is already in place;
   - the `.astrolabe/N/` scratch path, which it must not write to.
2. **Read its report.** If it says **Blocked**, stop the loop and bring the decision to the user. If the design does not work in practice, show the user why and what would change, and get the new design approved (`/astrolabe:design N`) before going on. If the plan itself is wrong, suggest re-running `/astrolabe:plan N`.
3. **Fix-track proof:**
   - T1 (repro test): run the new test. It must **fail**, and fail on the bug's behaviour: an assertion matching the bug report, not a compile, import or setup error. Save the commit sha after committing with `sync state N set reproTest '{"cmd":"<test command>","failedAt":"<sha>"}'`.
   - T2 (fix): run the same test command. It must **pass**. A test that still fails, or a fix that edited the T1 test, stops the loop.
   - If `types.requireReproTest.fix` is false and T1 is a manual repro, skip this proof and note it for `verify`.
4. **Checks.** Run each configured check (`sync config .checks`, skipping nulls). On a failure, send the failure output back to the same agent to fix, at most twice. If the check is still red, stop and report the task, the check and the trimmed output. Never commit red and never skip a failing check.
5. **Scope check.** `git status --porcelain` and `git diff --stat`. Every changed file should relate to the task. Stop and ask about files that look unrelated, generated, secret (`.env*`, keys) or are lockfiles the task did not call for.
6. **Commit.** Stage the task's files by path (never `git add -A` or `git add .`) and commit:
   ```
   <type>(<scope>): <task summary, imperative> (#N)

   Astrolabe-Task: T<n>
   ```
   The trailer is required: the resume check in step 3 depends on it.
7. **Tick.** `sync tick N T<n>`.
8. **Pause** if `--step` was given: summarise the task and ask whether to continue.

## 5. Finish
Report one line per task (what changed and the commit sha), the checks that ran, any follow-ups the agent raised, and the next step, `/astrolabe:verify N`. Do not push; `ship` does that.
