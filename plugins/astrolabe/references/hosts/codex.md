# Astrolabe in Codex

Apply these wherever the conventions or a skill describe Claude Code. Your actual tool list wins over the names below.

| Astrolabe says | In Codex |
|---|---|
| `/astrolabe:<name> N`, shown to the user | `$astrolabe:<name> N` |
| Invoke or run `/astrolabe:<name>` (the Skill tool) | Read `$PLUGIN/skills/<name>/SKILL.md` and follow it, with the same arguments |
| Run the `astrolabe-<role>` agent | Spawn a subagent: see below |
| Continue the same agent (SendMessage) | `followup_task`, or `send_input` in older versions |
| Question dialog (AskUserQuestion) | Ask in the chat as a numbered list with your recommendation, then end your turn and wait |
| `/clear`, or a new session | `/new` |

## Permissions

The default sandbox has no network access and keeps `.git` read-only, so these fail inside it:
- every `sync` command that talks to GitHub: `pull`, `show`, `next`, `tasks`, `design`, `children`, `parent`, `report`, `set-section`, `tick`, `comment`, `stage`, `sub-create`, `sub-link`, `review-target`, `pr-review`, `ensure-labels`;
- `gh`;
- git commands that write or use the network: `fetch`, `switch`, `add`, `commit`, `push`, `worktree`.

Run them with escalated permissions from the start, with a short reason, instead of failing first. Ask for the narrowest command that works. If the user refuses, or approvals are turned off, stop and say which command needs permission. Never look for a way around the sandbox.

`sync config`, `state`, `dir`, `slug`, `track`, `host` and `agent-model` work inside it. `sync check` does too, unless the project's own tests need the network or a local port: then run it again with escalated permissions before calling it a failure.

"error connecting to api.github.com" or "index.lock: Operation not permitted" means the sandbox stopped the command, not that GitHub or git is broken.

## Agents

Codex plugins cannot register agents, so give a built-in one its role. These skills ask for this delegation: do not do an agent's work in the main thread because no agent has that name.

1. Spawn with `agent_type` `worker` for the implementer and `explorer` for the explorer and the reviewer, and `fork_turns: "none"`, so it starts without this conversation.
2. Start its message with: `Read <absolute path of $PLUGIN/roles/astrolabe-<role>.md> and follow it as your instructions. Ignore its frontmatter.` Then add what the skill says to give it.
3. Pass a model only when `sync agent-model` prints one. If Codex rejects it, tell the user and spawn without it.
4. Wait for the agent with one long wait rather than many short ones.

Agents have the same sandbox. The implementer does not commit, so it needs no git access. If subagents are turned off, say so, read the role file and do the work yourself, one role at a time.
