---
name: review
description: Review an implementation against its GitHub issue, whoever wrote it. Finds the pull request or branch for the issue, checks every requirement, the approved design and the code, and shows what is done, missing, wrong or extra. Posts the review on the pull request only if the user agrees. Use when the user asks to review a teammate's work, a pull request or a branch against an issue, or asks whether an issue is really done.
argument-hint: "<#issue or #PR> [--branch <name>] [--local] [--run]"
---

# astrolabe: review

First read `../../references/conventions.md` (relative to this skill's directory), unless its text is already in this conversation.

This is a reviewer's view of someone's work. It changes no code, no labels and no Astrolabe state, and never touches the user's own branch or uncommitted changes. For work Astrolabe built itself, `/astrolabe:verify` is the step before shipping.

## 1. Find what to review
Run `sync review-target N`. N may be an issue or a pull request.

- **Issue** (`kind: issue`): `prs` lists its pull requests, open and strongest link first. One open PR: use it, and say which. Several: show them with author and state, and ask which. A PR whose link is only `mentions` may just refer to the issue: check its title and diff before relying on it.
- **No PR:** offer the `branches` found. If there are none, say that nothing on GitHub looks like work for this issue, and ask for a branch, or whether to review the local checkout.
- **Pull request** (`kind: pr`): `issues` holds the issues it closes. If there are none, look at `mentions` and confirm with the user which issue it is for. Without an issue there is nothing to compare with: say so, and offer the tool's built-in code review instead (`/code-review` in Claude Code).
- **Split issue:** if `sync children N` is not empty, show the sub-issues with their PRs and ask which to review.
- `--branch <name>` reviews that branch. `--local` reviews the current checkout, uncommitted changes included.

State the target in one line before going on: `Reviewing PR #71 by sara (feat/66-wasl, 14 files) against #66`.

## 2. Work out the requirements
`sync pull N` for the issue, then collect what the work must do, best source first:
1. the acceptance criteria in the spec section, or the bug report's expected behaviour;
2. for a sub-issue, the main issue's spec for context;
3. with neither, the issue's own text. Turn it into a short numbered list (R1, R2, …) and mark it as **your reading of the issue**, because the author may have read it differently.

Then read:
- the comments (`gh issue view N --comments`). A later decision there overrides the body: quote it, with who made it;
- the approved design (`sync design N`) and `state.rootCause` or the root-cause comment for a bug;
- the PR's description, reviews and comments (`gh pr view <pr> --comments`, and `gh api repos/{owner}/{repo}/pulls/<pr>/comments`), so that nothing already raised or answered is repeated.

If a requirement can be read in two ways and the verdict depends on it, ask the user before judging.

## 3. Get the code, without touching the user's checkout
1. `git fetch origin <base>`, then the work: `git fetch origin pull/<pr>/head` for a PR (this also covers forks), or `git fetch origin <branch>`. Note the commit sha. All results are about that commit.
2. `git worktree add --detach .diffward/astrolabe/N/review <sha>`. If one is left over from an earlier review, remove it first with `git worktree remove --force`; it only ever holds a copy.
3. For `--local`, skip the worktree and review the working tree as it is.
4. Whatever happens later, finish with `git worktree remove --force .diffward/astrolabe/N/review`.

**Checks:**
- For a PR, read the CI results: `gh pr checks <pr>`.
- Do not run the author's code by default. With `--run`, or when there is no CI and the user agrees, run the configured checks (`sync config .checks`) inside the worktree, with the output redirected to a file. Do not use `sync check` here: it is for the user's own checkout. Install dependencies there only after asking. For a PR from a fork (`fork: true`), say plainly that this runs someone else's code on this computer, and ask even with `--run`.

## 4. Review
Run the **`astrolabe-reviewer`** agent (registered as `astrolabe:astrolabe-reviewer`) on the model from `sync agent-model reviewer` (pass no model when it prints nothing). Give it:
- the directory to read (the worktree), the base (`origin/<base>`) and the commit sha;
- the issue number, title and type;
- the requirements, and whether they come from a spec or from your reading of the issue;
- the approved design or the root cause, when there is one;
- what reviewers have already raised on the PR.

For a large diff that covers separate areas, run one reviewer per area in parallel and merge the results.

Check every blocking finding yourself: open the cited lines in the worktree and confirm the failing scenario. Drop or downgrade what you cannot confirm. A teammate will act on this, so a wrong finding costs their time and the user's credibility.

## 5. Show the result
In the chat, in plain language, most important first:

1. **Verdict** in one line: `Ready to merge`, `Needs changes` or `Cannot tell yet`, and why.
2. **Requirements:** a table with requirement, status and evidence. Status is one of: done, partly, missing, or done but not tested. Evidence is `path:line` or the test that proves it.
3. **Must fix:** each confirmed blocking finding with `path:line`, what goes wrong and when, and a suggested fix in a sentence.
4. **Worth mentioning:** non-blocking points, five at most.
5. **Not in the issue:** changes nobody asked for, and departures from the approved design. State them neutrally; there may be a good reason.
6. **Checks:** CI or local results, and what was not run.
7. **Questions for the author,** if any.

`Ready to merge` needs every requirement done, no must-fix findings and green checks. Leave out empty sections. If the branch conflicts with the base or is far behind it, say so.

## 6. Post it, only if asked
Then ask what to do with it: post it on the PR, or keep it private. Never post without a clear yes.

1. Write the review the author will read: friendly, specific, about the code and not the person, without internal names such as agent or stage names. Show the full text, the inline comments and the target PR in the chat, and get approval (conventions: Asking for approval).
2. The user picks the type. Recommend `comment` by default, and `request-changes` only when something must be fixed. **`approve` only when the user asks for it in so many words:** approving is their decision. GitHub allows neither of these two on the user's own PR.
3. Before posting, run `sync review-target <pr>` again. If the sha has changed, the author has pushed since: say so, and offer to review the new commits first.
4. `ASTROLABE_REVIEW_SHA=<sha> sync pr-review <pr> <type> <body-file> [comments.json]`. Inline comments may only sit on lines that are part of the diff; put the others in the body with their `path:line`.
5. Without a PR, offer to post it on the issue: `sync comment N <file>`, starting with `<!-- astrolabe:review -->`.

Report the link to the review.

## Reviewing again
If the user's earlier review is on the PR, start with what became of each point: fixed, still open, or answered by the author. Then review what changed since that commit, and check the requirements again in full.

Never fix the code, push to the author's branch or merge. If the user wants to fix something themselves, that is separate work.
