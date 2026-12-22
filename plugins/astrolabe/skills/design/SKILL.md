---
name: design
description: Design how a GitHub issue will be built, after the impact analysis and before the plan. Asks the technical questions the code does not answer, then shows the architecture, flow, data model, API or screens as rendered diagrams for the user to approve, and stores the approved design in the issue. Use when the user asks for the architecture, technical design, diagrams, data model or approach of an issue, or wants to change an approved design.
argument-hint: "<#issue>"
---

# astrolabe: design

First read `../../references/conventions.md` (relative to this skill's directory), unless its text is already in this conversation.

The spec says **what** to build. The design says **how**, and the user approves it before any plan is written.

## 1. Load
1. `sync pull N`, then resolve the type and track. Read `spec.md`, the newest explore report (the file `sync report N explore` prints), any existing design (`sync design N`) and the repo's `CLAUDE.md`.
2. If there is no spec, offer `/astrolabe:spec N` and stop. The `light` track needs no design: say so.
3. For a sub-issue, `sync design N` prints the main issue's design. Design only what this slice adds or changes. If nothing differs, say so and stop.
4. Work from the report's **Patterns to follow** and **Technical choices**. How similar features are already built is the default answer to most technical questions. Open only the lines you need to name things correctly. When the report leaves something out, run the `astrolabe-explorer` agent with those precise questions instead of reading through the code here.

## 2. Ask the technical questions
Go through the list and note each point where **more than one reasonable option exists and the codebase has no clear convention**:

| Area | Typical questions |
|---|---|
| Structure | New module or extend an existing one? Which layer or service owns the logic? |
| Data | New table, column or JSON field? Constraints, indexes, soft delete, history? |
| Migration | Backfill for existing rows and tenants? Reversible? Safe while the app is running? |
| API | Endpoint shape, naming, versioning, pagination, error codes? |
| Access | Which roles or permissions? Tenant isolation? |
| Processing | Synchronous, queue or scheduled job? Transactions, idempotency, retries? |
| Integrations | Timeouts, failures and secrets? What happens when the other side is down? |
| Scale | Expected volume? Caching, batching, streaming? |
| UI | Which screens and states (empty, loading, error)? Which existing components? |
| Operations | Feature flag, rollout order, logs and metrics, audit trail? |
| Dependencies | New library, or something already in the repo? |

Then ask, following "Settle open questions" in the conventions:
- Batches of up to four, until none are left. Each question has two or three real options, the trade-off of each in a few plain words, and a recommendation based on this codebase, naming the file or feature it follows.
- Skip areas that do not apply. Do not ask what the code already decides: follow it, and list it under Decisions as "follows `path`", so the user can still object.
- If an answer changes the scope or an acceptance criterion, update the spec first (`/astrolabe:spec N`).

## 3. Draft the design
Fill `$PLUGIN/templates/feat/design.md` into a file in `.diffward/astrolabe/N/`. Match its size to the change: a small one is a few lines with one diagram, or none when nothing structural changes. Delete sections that do not apply.

**Pick only the diagrams that explain something:**

| When | Diagram |
|---|---|
| Components are added, or talk to each other in a new way | Architecture (`flowchart`) |
| A request, job or integration crosses several components | Main flow (`sequenceDiagram`), including the main failure path |
| Tables or relations change | Data model (`erDiagram`), changed tables and direct neighbours only |
| Something moves through statuses | States (`stateDiagram-v2`) |
| Users see new or changed screens | Screen sketch per main screen, using the project's existing components |

- Use the real names from the code. Mark what is new and what changes, e.g. `OrdersExport (new)`.
- Keep each diagram under about 12 boxes or steps. Split a larger one.
- In Mermaid, quote every label that has spaces or punctuation: `A["Orders API (new)"]`.
- For a refactor, show before and after.

## 4. Show it and get approval
The user must **see the diagrams, not their source code**.

1. If this session has a tool that draws in the conversation (such as `show_widget`, or a file tool that renders Mermaid, SVG or HTML), draw every diagram and screen sketch with it. Look for deferred tools too. If a diagram fails to draw, fix it: GitHub would fail on it as well.
2. If there is no such tool, draw each diagram as a plain text diagram in a code block, with boxes and arrows. Never show only Mermaid source.
3. In the same message, write the rest of the design in full and end with the approval question, following "Asking for approval" in the conventions, e.g. "Approve this design for #42? Say yes, or tell me what to change."

Always wait for a yes, unless `sync config .design.approve` is `false`. When the user wants changes, update the text and the diagrams together and show the whole design again.

## 5. Write
1. `sync set-section N design <file>`, with the diagrams as ` ```mermaid ` blocks, which GitHub draws. Screen sketches go in as text diagrams.
2. Mirror to `<paths.designs>/N-<slug>.md` when `storage` is `local` or `both`.
3. `sync state N set stage '"design"'`.
4. If a plan already exists, warn that it may be stale and suggest `/astrolabe:plan N`.

Report the main decisions in a few lines and the next step from `sync next N`.
