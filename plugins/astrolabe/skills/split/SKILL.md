---
name: split
description: Split a large feature issue into linked GitHub sub-issues, each small enough for one pull request, with its own spec and its dependencies on the others. Shows every draft and creates nothing until the user approves. Use when the user asks to split, break up or divide an issue, wants sub-issues or an epic, or when a plan turns out too big for one pull request.
argument-hint: "<#issue>"
---

# astrolabe: split

First read `../../references/conventions.md` (relative to this skill's directory), unless its text is already in this conversation.

The main issue keeps the overall spec and the list of sub-issues. All code is written in the sub-issues, each with its own plan, branch and PR.

## 1. Load
1. `sync pull N`, then resolve the type and track. Read `spec.md`, the approved design (`sync design N`), the newest explore report (the file `sync report N explore` prints) and the repo's `CLAUDE.md`.
2. Stop, with the reason, when:
   - the track is not `feat`. Fixes, chores and docs are not split;
   - there is no spec. Offer `/astrolabe:spec N`;
   - `sync parent N` prints a number: N is already a sub-issue, and only one level is supported. Suggest narrowing its scope, or adding a sibling to the main issue;
   - the plan has ticked tasks. Work has started on the main issue, so ask the user how to go on.
3. If there is no explore report, offer `/astrolabe:explore N` first. Splitting without one risks cutting across code that has to change together.
4. `sync children N` lists sub-issues that already exist. If there are some, keep them and only propose what is missing.

## 2. Find the slices
- **Each sub-issue is one PR** that can be merged on its own with the build green and nothing half-finished exposed to users. Prefer a thin working slice of the feature over a layer ("export orders for one filter", not "all the DTOs"). A shared foundation, such as a migration or a seed, may be its own first slice.
- Follow the approved design. Sub-issues inherit it from the main issue, so do not copy it into them.
- Aim for 2–6 sub-issues of roughly 2–`split.maxTasks` tasks each (`sync config .split.maxTasks`). If it needs more than about 8, the main issue is probably several features: say so.
- **Cover every acceptance criterion** of the main spec in exactly one sub-issue. A criterion that only holds once everything is in place goes to the last one.
- **Dependencies:** list only siblings that must be *merged* first. Keep the chain short, so work can go on while a PR waits for review. No cycles.
- Settle anything unclear about where to cut with the user now, before drafting. Copy each "Waiting on others" point from the main spec into the sub-issue it affects.
- If the feature does not divide into slices that stand on their own, say so and recommend one plan instead. Do not split for the sake of it.

## 3. Draft
For each sub-issue write a body file in `.diffward/astrolabe/N/`:

```
Part of #N.

<!-- astrolabe:spec:start -->
<the feat spec template, filled in for this slice>
<!-- astrolabe:spec:end -->
```

- Non-goals name what the sibling sub-issues cover.
- Acceptance criteria are numbered from AC1 again, and each says which main criterion it comes from: `AC1 — … (main AC3)`.
- Do not add the parent marker; `sync sub-create` does.
- Titles are short and specific, without a type prefix or a number. Titles must be unique within the main issue.

## 4. Approve
Follow "Asking for approval" in the conventions. In one message, show:
1. an overview table: order, title, main criteria covered, what it waits for;
2. the full draft of every sub-issue;
3. one question that names the repo and how many issues will be created.

This approval is always needed, whatever the gates say. It covers the specs inside the sub-issues, so they are not asked about again later.

## 5. Create
1. In order, for each one: `sync sub-create N "<title>" <file> [label]`. Use the label the main issue has for its type. It prints the new number. If one fails, stop, report which exist and which do not, and do not go on. Running it again is safe: a sub-issue with the same title is reused, not duplicated.
2. Write the list to a file and run `sync set-section N split <file>`. The format matters, because `sync children` reads it:
   ```
   ### Sub-issues

   1. #58 — <title>
   2. #59 — <title> · after: #58
   3. #60 — <title> · after: #58, #59
   ```
3. If the main issue already had a plan (with nothing ticked), replace it with `sync set-section N plan <file>` containing the line `Replaced by the sub-issues.`
4. For each sub-issue run `sync pull`, then set `type` and `track` in its state to the main issue's.
5. `sync stage N planned` when labels are on.
6. Run `sync children N` and check that every sub-issue is listed with the right dependencies.

Report the sub-issues with their links and order, which ones can start now, and the next step: `/astrolabe:flow N`, which takes the first ready one.
