# Diffward plugins

Plugins for [Claude Code](https://code.claude.com/docs) by Diffward.

| Plugin | What it does |
|---|---|
| [Astrolabe](#astrolabe) | Takes a GitHub issue to a pull request, with your approval at each key step |

## Astrolabe

Give Astrolabe an idea, a bug or an issue number. It writes the spec, designs the solution, plans the work, builds it task by task, checks it and opens the pull request.

- **GitHub is the source of truth.** The spec, design, plan and progress live in the issue, so anyone can follow along and you can resume at any time.
- **You stay in control.** It asks its questions first, then shows full drafts and diagrams for you to approve.
- **Bugs are proven fixed.** A test must fail before the fix and pass after it.
- **Any stack.** It follows your repository's own conventions and commands.

### Install

You need [`git`](https://git-scm.com), [`jq`](https://jqlang.org) and the [GitHub CLI](https://cli.github.com), signed in with `gh auth login`.

```bash
claude plugin marketplace add ahmedelraei/diffward-plugins
claude plugin install astrolabe@diffward
```

### Get started

In a repository hosted on GitHub, start Claude Code and run:

```
/astrolabe:init
/astrolabe:flow "Let users export their orders as CSV"
```

`init` sets up the repository once. `flow` does the rest, and stops when it needs you. To continue later, or to start from an existing issue, give it the number:

```
/astrolabe:flow 42
```

### How it works

The stages depend on the type of issue, which comes from its labels or title:

| Type | Stages |
|---|---|
| Feature, refactor, performance | spec → explore → design → plan → implement → verify → ship |
| Bug | bug report → root cause → plan → implement → verify → ship |
| Chore, docs | plan → implement → verify → ship |

A feature that is too big for one pull request can be split into linked sub-issues. Each gets its own branch and pull request, and `flow` works through them in order.

**By default, it waits for your approval:**

- **Features:** the spec, the design, the plan and the pull request.
- **Bugs:** the root cause and the pull request.
- **Chores and docs:** the pull request.
- **Always:** before it creates any issue.

**It never** merges, force-pushes, or commits to your base branch.

### Commands

| Command | What it does |
|---|---|
| `/astrolabe:init` | Sets up the repository: base branch, checks, labels |
| `/astrolabe:flow` | Runs every stage in order, and resumes where it stopped |
| `/astrolabe:issue` | Picks up an issue, or drafts a new one |
| `/astrolabe:spec` | Asks about behaviour and writes the spec or bug report |
| `/astrolabe:explore` | Maps what a change affects, or finds a bug's root cause |
| `/astrolabe:design` | Asks the technical questions and shows the architecture and diagrams |
| `/astrolabe:plan` | Breaks the work into commit-sized tasks |
| `/astrolabe:split` | Splits a large feature into sub-issues |
| `/astrolabe:implement` | Builds the plan, one commit per task |
| `/astrolabe:verify` | Runs the checks and reviews the diff against the spec |
| `/astrolabe:ship` | Pushes the branch and opens the pull request |
| `/astrolabe:review` | Reviews anyone's pull request or branch against its issue |

Options for `flow`:

| Option | Effect |
|---|---|
| `--until <stage>` | Stop after a stage, e.g. `--until plan` |
| `--from <stage>` | Redo a stage, then continue |
| `--type <type>` | Set the type: `feat`, `fix`, `refactor`, `perf`, `chore` or `docs` |
| `--skip-explore` | Skip the impact analysis for a feature |
| `--draft` | Open the pull request as a draft |
| `--all` | Keep going through every sub-issue that is ready |

### Review a teammate's work

```
/astrolabe:review 42
```

Give it an issue or a pull request number. It finds the work, checks it against every requirement and the approved design, and shows you what is done, missing, wrong or extra. It works in a separate copy, so your own branch is not touched, and it doesn't run the author's code unless you add `--run`. Nothing is posted on the pull request unless you say so.

It also works for issues that were not written with Astrolabe.

### Configure

`init` writes `.diffward/astrolabe.json`. Include only what you want to change. These are the main settings, with their defaults:

```json
{
  "storage": "github",
  "baseBranch": "main",
  "branch": "{type}/{issue}-{slug}",
  "checks": { "lint": null, "typecheck": null, "test": null },
  "design": { "enabled": true, "approve": true },
  "split": { "enabled": true, "maxTasks": 8 },
  "agents": {
    "explorer": { "impact": "sonnet", "rootCause": "inherit" },
    "implementer": "inherit",
    "reviewer": "inherit"
  },
  "types": {
    "gates": {
      "feat": ["after-spec", "after-plan", "before-pr"],
      "fix": ["after-root-cause", "before-pr"],
      "light": ["before-pr"]
    }
  }
}
```

- **`storage`:** `github`, `local` or `both`. The last two also save the spec, design and plan as files in your repository.
- **`agents`:** the model each agent uses: `inherit` (your session's model), `haiku`, `sonnet`, `opus` or `fable`.
- **`types.gates`:** where it stops for approval, for each kind of issue.

All settings are in [`astrolabe.default.json`](plugins/astrolabe/templates/astrolabe.default.json).

### What it writes

- **On GitHub:** issues, marked sections in the issue body, comments, `astrolabe:*` labels, branches, pull requests, and reviews when you ask for them. It never changes text that people wrote in an issue.
- **In your repository:** everything goes in `.diffward/`. The settings are in `astrolabe.json`, which you commit to share them with your team. The working copy is in `astrolabe/`, which git ignores.

## Development

```bash
claude plugin validate .
claude plugin validate plugins/astrolabe
bash tests/sync.test.sh
```

The tests use a simulated GitHub, so they need no account and change nothing.

To try local changes, add your clone as the marketplace with `claude plugin marketplace add <path>`. Edits take effect in the next session, or after `/reload-plugins`.

## License

[MIT](LICENSE)
