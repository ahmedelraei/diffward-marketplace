<div align="center">

<img src="assets/logo.svg" alt="Astrolabe logo" width="160">

# Astrolabe

**From GitHub issue to pull request, with you in control.**

For Claude Code, Codex and Antigravity

[![Version](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com%2Fahmedelraei%2Fdiffward-plugins%2Fmain%2Fplugins%2Fastrolabe%2F.claude-plugin%2Fplugin.json&query=%24.version&label=version&color=blue)](.claude-plugin/plugin.json) [![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](../../LICENSE)

[Quick start](#quick-start) · [How it works](#how-it-works) · [Commands](#commands) · [Review](#review-a-teammates-work) · [Use fewer tokens](#use-fewer-tokens) · [Configure](#configure)

</div>

Give Astrolabe an idea, a bug or an issue number. It writes the spec, designs the solution, plans the work, builds it task by task, checks it and opens the pull request.

- **GitHub is the source of truth.** The spec, design, plan and progress live in the issue, so anyone can follow along and you can resume at any time.
- **You approve the key steps.** It asks its questions first, then shows full drafts and diagrams.
- **Bugs are proven fixed.** A test must fail before the fix and pass after it.
- **Any stack.** It follows your repository's own conventions and commands.

## Quick start

You need [`git`](https://git-scm.com), [`jq`](https://jqlang.org) and the [GitHub CLI](https://cli.github.com), signed in with `gh auth login`.

**1. Install it in the tool you use**

Claude Code:

```bash
claude plugin marketplace add ahmedelraei/diffward-plugins
claude plugin install astrolabe@diffward
```

Codex:

```bash
codex plugin marketplace add ahmedelraei/diffward-plugins
codex plugin add astrolabe@diffward
```

Antigravity:

```bash
agy plugin install https://github.com/ahmedelraei/diffward-plugins/tree/main/plugins/astrolabe
```

**2. Set up your repository, once.** Start your tool in a repository hosted on GitHub and run:

```
/astrolabe:init
```

**3. Start from an idea or an existing issue**

```
/astrolabe:flow "Let users export their orders as CSV"
/astrolabe:flow 42
```

It stops when it needs you. To continue later, run `flow` again with the issue number.

> **In Codex,** write commands with `$` instead of `/`: `$astrolabe:flow 42`.
>
> **In the Antigravity app,** leave out `astrolabe:`: `/init`, `/flow 42`. The app lists each command by its short name.

### Codex and Antigravity

The steps, approvals and results on GitHub are the same in every tool, so you can plan in one and build in another on the same computer. Two things differ:

- **Permissions.** Both run commands in a sandbox without network access, and Codex also blocks `git commit` there. Astrolabe asks for permission for the commands that need it.
- **Agents.** They start as the tool's own subagents with Astrolabe's instructions, and use your session's model unless you [set another](#configure).

## How it works

The stages depend on the type of issue, which comes from its labels or title. By default, it waits for your approval at the highlighted ones:

```mermaid
flowchart TB
  subgraph feat["Feature, refactor, performance"]
    direction LR
    f1[Spec]:::gate --> f2[Explore] --> f3[Design]:::gate --> f4[Plan]:::gate --> f5[Implement] --> f6[Verify] --> f7[Ship]:::gate
  end
  subgraph fix["Bug"]
    direction LR
    b1[Bug report] --> b2[Root cause]:::gate --> b3[Plan] --> b4[Implement] --> b5[Verify] --> b6[Ship]:::gate
  end
  subgraph light["Chore, docs"]
    direction LR
    c1[Plan] --> c2[Implement] --> c3[Verify] --> c4[Ship]:::gate
  end
  feat ~~~ fix ~~~ light
  classDef gate fill:#2563eb,stroke:#1d4ed8,color:#ffffff
  classDef track fill:none,stroke:#8b949e
  class feat,fix,light track
```

- **Large features** can be split into linked sub-issues. Each gets its own branch and pull request, and `flow` works through them in order.
- **It always asks** before it creates an issue.
- **It never** merges, force-pushes, or commits to your base branch.

## Commands

`flow` runs the stages for you. You can also run any of them on its own.

| Command | What it does |
|---|---|
| **Start** | |
| `/astrolabe:init` | Sets up the repository: base branch, checks, labels |
| `/astrolabe:flow` | Runs every stage in order, and resumes where it stopped |
| `/astrolabe:issue` | Picks up an issue, or drafts a new one |
| **Think** | |
| `/astrolabe:spec` | Asks about behaviour and writes the spec or bug report |
| `/astrolabe:explore` | Maps what a change affects, or finds a bug's root cause |
| `/astrolabe:design` | Asks the technical questions and shows the architecture and diagrams |
| `/astrolabe:plan` | Breaks the work into commit-sized tasks |
| `/astrolabe:split` | Splits a large feature into sub-issues |
| **Build** | |
| `/astrolabe:implement` | Builds the plan, one commit per task |
| `/astrolabe:verify` | Runs the checks and reviews the diff against the spec |
| `/astrolabe:ship` | Pushes the branch and opens the pull request |
| **Review** | |
| `/astrolabe:review` | Reviews anyone's pull request or branch against its issue |

<details>
<summary><b>Options for <code>flow</code></b></summary>

| Option | Effect |
|---|---|
| `--until <stage>` | Stop after a stage, e.g. `--until plan` |
| `--from <stage>` | Redo a stage, then continue |
| `--type <type>` | Set the type: `feat`, `fix`, `refactor`, `perf`, `chore` or `docs` |
| `--skip-explore` | Skip the impact analysis for a feature |
| `--no-pause` | Keep going after the plan instead of stopping for a fresh session |
| `--draft` | Open the pull request as a draft |
| `--all` | Keep going through every sub-issue that is ready |

</details>

## Review a teammate's work

```
/astrolabe:review 42
```

Give it an issue or a pull request number. It checks the work against every requirement and the approved design, and shows you what is done, missing, wrong or extra.

- Your own branch is not touched: it works in a separate copy.
- The author's code is not run unless you add `--run`.
- Nothing is posted on the pull request unless you say so.
- The issue doesn't have to be written with Astrolabe.

## Use fewer tokens

Every step re-reads the whole conversation, so long sessions cost the most. Astrolabe keeps them short:

- **A fresh session for building.** After planning a feature, `flow` stops. Open a new session (`/clear` in Claude Code, `/new` in Codex) and run `/astrolabe:flow` with the issue number. Everything it needs is in the issue.
- **Code stays with the agents.** Agents read the code and report back. Checks print pass or fail, with the full log saved to a file.
- **Related tasks share an agent,** so the same code isn't learned twice. Each task still gets its own checks and commit.

### Benchmark

One large feature, built with 0.5.0 in one session (its first 225 steps), then replayed with the 0.6.0 rules:

| | 0.5.0, as recorded | 0.6.0, replayed | Change |
|---|---|---|---|
| Tokens read, main session | 105.5M | 63.6M | **−40%** |
| Tokens read, whole run with agents | 130.2M | 88.3M | **−32%** |
| Largest context | 846k | 526k | **−38%** |

**This is an estimate from one recorded run, not a live comparison.** Nearly all of it comes from starting fresh sessions when Astrolabe suggests it. Small issues save less, and because most of these tokens are cached and billed at a lower rate, cost falls by less than the token count. [How it was measured, and how to run it on your own sessions](../../benchmarks).

### Compared with other frameworks

Tokens used per line of committed code and tests, agents included. Lower is better:

| Framework | Tokens per line |
|---|---|
| Superpowers | 27,000 |
| Astrolabe 0.5.0 | **21,000** |
| Astrolabe 0.6.0 | **15,000** (estimate) |

**A rough guide, not a controlled test.** The first two come from the maintainer's own recorded sessions, on different projects and Claude models: one feature with Astrolabe and three with Superpowers, which ranged from 18,000 to 47,000. The 0.6.0 number applies the replay above. [Method and limits](../../benchmarks#compared-with-other-frameworks).

It also helps to turn off connectors and plugins you don't need while coding.

## Configure

`init` writes `.diffward/astrolabe.json`. Include only what you want to change.

| Setting | Default | What it controls |
|---|---|---|
| `baseBranch` | `main` | The branch that work starts from and pull requests target |
| `branch` | `{type}/{issue}-{slug}` | How branches are named |
| `checks` | none | Your `lint`, `typecheck` and `test` commands |
| `types.gates` | see below | Where it stops for approval |
| `design` | on, with approval | The design stage: `enabled`, `approve` |
| `split` | on, 8 tasks | Splitting large features: `enabled`, `maxTasks` |
| `agents` | see below | The model each agent uses in Claude Code |
| `hosts` | session's model | The same for `codex` and `antigravity`, e.g. `"hosts": { "antigravity": { "agents": { "explorer": "flash" } } }` |
| `flow.pauseAfterPlan` | `true` | Stop after planning a feature, to build in a fresh session |
| `implement.tasksPerAgent` | `3` | How many related tasks one agent may do; `1` uses a new agent for each |
| `storage` | `github` | `local` or `both` also save the spec, design and plan as files in your repository |

<details>
<summary><b>Example: approvals and models</b></summary>

These are the defaults:

```json
{
  "types": {
    "gates": {
      "feat": ["after-spec", "after-plan", "before-pr"],
      "fix": ["after-root-cause", "before-pr"],
      "light": ["before-pr"]
    }
  },
  "agents": {
    "explorer": { "impact": "sonnet", "rootCause": "inherit" },
    "implementer": "inherit",
    "reviewer": "inherit"
  }
}
```

`light` covers chores and docs. A model is `inherit` (your session's model), `haiku`, `sonnet`, `opus` or `fable`.

</details>

All settings are in [`astrolabe.default.json`](templates/astrolabe.default.json).

## What it writes

| Where | What |
|---|---|
| **GitHub** | Issues, marked sections in the issue body, comments, `astrolabe:*` labels, branches, pull requests, and reviews when you ask for them. It never changes text that people wrote in an issue. |
| **`.diffward/astrolabe.json`** | Your settings. Commit this file to share them with your team. |
| **`.diffward/astrolabe/`** | A working copy of the issues. Git ignores it. |

## License

[MIT](../../LICENSE)
