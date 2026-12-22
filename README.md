<div align="center">

<img src="assets/logo.svg" alt="Diffward logo" width="160">

# Diffward

**Plugins for [Claude Code](https://code.claude.com/docs) that take work from idea to pull request.**

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

</div>

## Plugins

| Plugin | What it does |
|---|---|
| <img src="plugins/astrolabe/assets/logo.svg" alt="" width="24" align="top"> **[Astrolabe](plugins/astrolabe)** | Takes a GitHub issue to a pull request, with your approval at each key step |

## Install

Add the marketplace once, then install the plugin you want:

```bash
claude plugin marketplace add ahmedelraei/diffward-plugins
claude plugin install astrolabe@diffward
```

Then follow the [Astrolabe guide](plugins/astrolabe#quick-start).

## Update

```bash
claude plugin marketplace update diffward
claude plugin update astrolabe@diffward
```

## Development

```bash
claude plugin validate .
claude plugin validate plugins/astrolabe
bash tests/sync.test.sh
bash tests/replay.test.sh
```

Token benchmarks are in [`benchmarks`](benchmarks).

The tests use a simulated GitHub, so they need no account and change nothing.

To try local changes, add your clone with `claude plugin marketplace add <path>`. Edits take effect in the next session, or after `/reload-plugins`.

## License

[MIT](LICENSE)
