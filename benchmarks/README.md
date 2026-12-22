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
