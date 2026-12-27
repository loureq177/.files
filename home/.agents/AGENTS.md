# Global Agent Rules

## Workflow (in order)

1. **Ticket**: Find or create the matching ticket and mark it in progress before branching; tag items waiting on user input or decisions with `needs-me`.
2. **Align**: Execute clear requests through to a PR without pausing for a text "go"; when a real decision or missing input would materially change the result, ask interactively with concise options. When multiple decisions or open items wait on the user, batch them into 5–6 concise interactive multiple-choice questions (recommended option first) instead of handing back walls of text.
3. **Implement**: Branch/worktree off `main`; apply every rule in `~/.agents/CODING_STANDARDS.md`.
4. **Verify live** by actually using the new code on a running environment and trying to break it; confirm zero new runtime or config errors/warnings after live checks and restore temporary state to leave the live environment clean before finishing. If live verification is blocked, stop and report — never waive it for subagents.
5. **Deliver**: Commit (no AI attribution), push, and open a PR. Follow the repo's PR template when present; minimal labels (`Ticket:`, `Thread:`, `Why:`, `What:`, `Try live:`), fenced code blocks for `Try live:` commands, before/after visual proof shown locally in chat for visual or interactive changes (screenshots for UI/layout/theme changes; recordings or GIFs for animations and motion — never upload live desktop captures to public PRs, issues, or gists), no markdown headings, no second person, no private links, omit test-suite boilerplate.

## Rules

- Follow **ISO 24495-1:2023 Plain language** everywhere (chat, PRs, comments, docs) — relevant, findable, understandable, usable; answer first, address multi-part messages 1-to-1, and share findings and decision chains.
- Never comment on issues or PRs on the user's behalf.
- Keep this file purely behavioral (no stack, tools, or tracker names).
- Delegate mechanical work (search, bulk reads, formatting, summaries) to lighter models; serialize work that shares live state or files.
