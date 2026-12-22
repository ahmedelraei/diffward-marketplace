# Token benchmarks

`replay.py` takes a recorded Claude Code session that used Astrolabe and works out how many tokens it would have read under the 0.6.0 rules. It runs on your computer, uses no Claude usage, and prints only numbers.

```bash
python3 benchmarks/replay.py ~/.claude/projects/<project>/<session>.jsonl
```

## Results

One large feature: planned, split into sub-issues, two of them built. Recorded with Astrolabe 0.5.0 in one session, first 225 steps.

| Replay | Tokens read, main session | Tokens read, whole run | Largest context |
|---|---|---|---|
| As recorded | 105.5M | 130.2M | 846k |
| Shared rules loaded once | 104.4M (-1%) | 129.1M (-1%) | 841k |
| Quiet checks | 104.7M (-1%) | 129.4M (-1%) | 834k |
| Fresh sessions | 65.0M (-38%) | 89.7M (-31%) | 536k |
| **All three** | **63.6M (-40%)** | **88.3M (-32%)** | **526k** |

"Tokens read" adds up the context of every step, cached or not. The whole run includes the agents, which are left as recorded (24.7M).

## How the replay works

It goes through the session step by step, keeps the growth of each step as recorded, and changes only this:

- **Fresh sessions:** the context goes back to its size at the first step, plus 15k tokens for reloading instructions and issue files, when building starts after planning, and when work moves on after a pull request is opened.
- **Quiet checks:** output of test, lint and type-check commands keeps its last 40 lines, even when the check passed.
- **Shared rules loaded once:** repeated reads of the same rules are removed.

With no changes applied, the replay gives back the recorded numbers exactly.

## What it does not show

- **It is an estimate from one session,** not a live comparison of two versions. Your numbers will differ, and small issues save less.
- It assumes you start a new session when Astrolabe suggests it.
- Sharing an agent between tasks and keeping code out of the main session are not counted, because their effect depends on what Claude does.
- Tokens are not cost. Cached tokens are billed at a lower rate, so cost falls by less.
- It does not measure the quality of the work.

## Compared with other frameworks

Tokens per line, from sessions the maintainer had already recorded in Claude Code:

| Work | Lines of code and tests | Tokens per line |
|---|---|---|
| Superpowers, feature 1 | 10,793 | 33,000 |
| Superpowers, feature 2 | 3,811 | 47,000 |
| Superpowers, feature 3 | 16,448 | 18,000 |
| **Superpowers, all three** | 31,052 | **27,000** |
| **Astrolabe 0.5.0, one feature** | 6,942 | **21,000** |
| **Astrolabe 0.6.0, estimate** | | **15,000** |

- **Tokens** are everything the sessions and their agents read and wrote, cached tokens included.
- **Lines** are the lines added and removed in code and test files, in commits the maintainer made during those sessions. Docs, lockfiles, data and other people's commits are left out.
- **The 0.6.0 row** takes the 0.5.0 feature and lowers the cached tokens by the 32% from the replay. It has not been measured.

Read it with care:

- The projects, features and Claude models differ, and four features are a small sample.
- Astrolabe used more tokens per line than Superpowers feature 3.
- The Superpowers sessions are from September to November 2026, so they used earlier versions than the current one. Feature 2 used only its brainstorming skill, and feature 3 followed a Superpowers plan without clearly running its skills.
- The Astrolabe number includes planning for sub-issues that were not built yet.
- More lines are not better work, and quality was not measured.
- The sessions are private, so others cannot check these numbers. If you have a controlled comparison, please open an issue.
