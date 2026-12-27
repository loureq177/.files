---
name: ticket-sweep
description: Work through open tickets across projects in strict fix-first order, keeping blocked items out of in-progress and auditing every subagent PR to eliminate bloat and slop.
---

# Ticket Sweep

Use this workflow when sweeping open tickets across projects (manually or from a scheduled run).

## 1. Survey & Strict Priority Order

1. List open (`to-do`, `in-progress`) tickets across all projects.
2. Sort work strictly in this order:
   - **Bugs and broken existing features first** (`bug`, `urgent`, regressions, broken workflows), highest priority first.
   - **New features only after zero actionable bugs or fixes remain.** Never start a feature ticket while an unblocked bug or fix ticket is still open.

## 2. Triage Before Moving to In-Progress

- **Factual questions**: If a ticket asks a question you can verify from the codebase or live environment, write a short plain-language answer in a ticket comment (include the thread link).
- **Ambiguous or decision-blocked tickets**: **Do NOT move them to `in-progress`.** Leave them in `to-do`, attach `needs-me`:
  - In an **interactive** session: batch open decisions into concise multiple-choice questions (recommended option first) to unblock and push work to completion.
  - In an **unattended / scheduled** run: skip them instead of guessing, leave a brief comment stating the single decision needed, and list them in the final summary.
- Only move a ticket to `in-progress` once the root cause is understood and implementation can proceed without guessing.

## 3. Implement with Subagents (Anti-Slop Contract)

- Run independent tickets in isolated git worktrees branched off `origin/main` (serialize tickets that share files or live desktop state).
- Every subagent brief MUST include:
  - Exact scope and verified root cause (or targeted investigation scope).
  - Hard minimalism rule: apply `~/.agents/CODING_STANDARDS.md` (Reuse Ladder + Deletion Test); write the smallest surgical diff that fixes the root cause with zero speculative helpers, wrappers, flags, or drive-by refactors.
  - Requirement to run repo tests and live verification before returning.

## 4. Mandatory Coordinator Diff Audit Gate

Before pushing or opening ANY PR (especially subagent work):

1. Inspect `git diff --stat` and read the entire diff line by line.
2. Challenge every added line with the **Deletion Test**: if a helper, fallback, abstraction, or test can be deleted without hurting correctness or cold readability, delete it.
3. Reject "+hundreds of lines" bloat — simplify or rewrite bloated subagent diffs before opening the PR.
4. Confirm tests and live verification passed with zero new runtime/config errors or leftover state.

## 5. Deliver & Final Summary

- Commit (no AI attribution), push, open PRs following the repo template, link each PR to the thread, and comment the PR link + thread link on the matching ticket.
- Stop once no actionable tickets remain without user input, and report concisely:
  - **PRs opened** (ticket, PR link, `+add/-del` diff size, one-line summary)
  - **Questions answered** (ticket + short answer)
  - **Decisions / actions needed** (ticket + concrete choice needed)
