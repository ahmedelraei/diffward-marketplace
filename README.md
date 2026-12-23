<div align="center">

<img src="assets/logo.svg" alt="Diffward logo" width="160">

# Diffward

**Plugins for AI coding agents that take work from idea to pull request.**

For [Claude Code](https://code.claude.com/docs), [Codex](https://developers.openai.com/codex) and [Antigravity](https://antigravity.google/docs)

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

</div>

## Plugins

| Plugin | What it does |
|---|---|
| <img src="plugins/astrolabe/assets/logo.svg" alt="" width="24" align="top"> **[Astrolabe](plugins/astrolabe)** | Takes a GitHub issue to a pull request, with your approval at each key step |

## Install

**Claude Code**

```bash
claude plugin marketplace add ahmedelraei/diffward-plugins
claude plugin install astrolabe@diffward
```

**Codex**

```bash
codex plugin marketplace add ahmedelraei/diffward-plugins
codex plugin add astrolabe@diffward
```

**Antigravity**

```bash
agy plugin install https://github.com/ahmedelraei/diffward-plugins/tree/main/plugins/astrolabe
```

Then follow the [Astrolabe guide](plugins/astrolabe#quick-start).

## Update

| Tool | Command |
|---|---|
| Claude Code | `claude plugin marketplace update diffward`, then `claude plugin update astrolabe@diffward` |
| Codex | `codex plugin marketplace upgrade diffward`, then `codex plugin add astrolabe@diffward` |
| Antigravity | Run the install command again |

## Development

```bash
claude plugin validate .
claude plugin validate plugins/astrolabe
bash tests/sync.test.sh
bash tests/replay.test.sh
bash tests/install.test.sh
```

Token benchmarks are in [`benchmarks`](benchmarks).

The tests use a simulated GitHub, so they need no account and change nothing. `install.test.sh` installs the plugin with each tool you have, into temporary settings folders.

To try local changes in Claude Code, add your clone with `claude plugin marketplace add <path>`. Edits take effect in the next session, or after `/reload-plugins`.

## License

[MIT](LICENSE)
