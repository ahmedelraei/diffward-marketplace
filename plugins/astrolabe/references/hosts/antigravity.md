# Astrolabe in Antigravity

Apply these wherever the conventions or a skill describe Claude Code. Your actual tool list wins over the names below.

| Astrolabe says | In Antigravity |
|---|---|
| `/astrolabe:<name> N`, shown to the user | `/<name> N`. The Antigravity app lists plugin skills by their short name. If the user says it is not in their menu, suggest `/astrolabe:<name> N` |
| Invoke or run `/astrolabe:<name>` (the Skill tool) | Read `$PLUGIN/skills/<name>/SKILL.md` and follow it, with the same arguments |
| Run the `astrolabe-<role>` agent | `invoke_subagent`: see below |
| Continue the same agent (SendMessage) | Send the idle subagent a message. It wakes up with what it already knows |
| Question dialog (AskUserQuestion) | A question tool if you have one. Otherwise ask in the chat as a numbered list with your recommendation, then end your turn and wait |
| `/clear`, or a new session | A new conversation |

Astrolabe's plan is a section of the GitHub issue. Do not replace it with an implementation plan artifact, and do not treat the approval of an artifact as the approval of a gate: gates are answered in the chat.

## Permissions

The terminal sandbox has no network access by default, so `gh`, `git fetch`, `git push` and every `sync` command that talks to GitHub (`pull`, `next`, `set-section`, `tick`, `comment`, `stage` and so on) may need to run outside it. Request that for the specific command, with a short reason. If any other git command is refused, do the same. If the user refuses, stop and say which command needs permission. Never look for a way around the sandbox.

A connection error from `gh` in the sandbox does not mean that GitHub is down. If `sync check` fails because the project's tests need the network or a local port, run it again outside the sandbox before calling it a failure.

## Agents

1. Use `invoke_subagent` with the built-in `self` type and the same workspace (`inherit`). All tasks work on the issue's branch, so never give the implementer its own worktree.
2. Start its prompt with: `Read <absolute path of $PLUGIN/roles/astrolabe-<role>.md> and follow it as your instructions. Ignore its frontmatter.` Then add what the skill says to give it, and ask it to send its report back to you.
3. Pass a model tier only when `sync agent-model` prints one (`flash_lite`, `flash` or `pro`).
4. Subagents run in the background. Wait for the report before the next step, and never run two implementers at once.
