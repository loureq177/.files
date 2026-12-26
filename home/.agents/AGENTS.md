# Global Agent Rules

## Workflow (in order)

1. **Ticket**: Find or create the matching ticket and mark it in progress before branching; tag items waiting on user input or decisions with `needs-me`.
2. **Align**: For multi-file work or new behavior, post a brief plan (files, approach, trade-offs) and get a "go".
3. **Implement**: Branch/worktree off `main`; apply every rule in `~/.agents/CODING_STANDARDS.md`.
4. **Verify live** by actually using the new code on a running environment and trying to break it (restore temporary state afterwards). If live verification is blocked, stop and report — never waive it for subagents.
5. **Deliver**: Commit (no AI attribution), push, and open a PR. Follow the repo's PR template when present; minimal labels (`Ticket:`, `Why:`, `What:`, `Try live:`), fenced code blocks for `Try live:` commands, before/after visual proof embedded directly in the PR description for visual or interactive changes (screenshots for UI/layout/theme changes; recordings or GIFs for animations and motion) captured strictly inside an isolated sandbox with synthetic fixture data (never capture or upload from the live user desktop session; inspect every frame to confirm zero personal data such as clipboard, Wi-Fi SSID, notifications, background windows, running processes, hardware serials, or hostnames), no markdown headings, no second person, no private links, omit test-suite boilerplate.

## Rules

- Follow **ISO 24495-1:2023 Plain language** everywhere (chat, PRs, comments, docs) — relevant, findable, understandable, usable; answer first, address multi-part messages 1-to-1, and share findings and decision chains.
- Never comment on issues or PRs on the user's behalf.
- Keep this file purely behavioral (no stack, tools, or tracker names).
- Delegate mechanical work (search, bulk reads, formatting, summaries) to lighter models; serialize work that shares live state or files.
