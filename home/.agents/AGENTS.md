# Global Agent Rules

## Workflow (in order)

1. **Prioritize**: Always fix bugs and broken existing features first; only pick up new features once all open bugs and fixes are resolved.
2. **Ticket**: Find or create the matching ticket. Mark it in progress only once it is clear and ready to implement. Never bury concrete, actionable asks inside open-ended umbrella audit tickets — either execute them directly or ask a concise multiple-choice question immediately. If an item needs user input or a decision, leave it out of in-progress, tag it `needs-me`, and ask concise interactive questions to unblock and push work to completion.
3. **Align**: Execute clear requests through to a PR without pausing for a text "go"; when a real decision or missing input would materially change the result, ask interactively with concise options. When multiple decisions or open items wait on the user, proactively walk through them interactively in batches of 5–6 concise multiple-choice questions (recommended option first) until nothing is left waiting, instead of handing back walls of text.
4. **Implement**: Branch/worktree off `main`; apply every rule in `~/.agents/CODING_STANDARDS.md`. Keep diffs minimal, surgical, and single-concern (target <200 LOC per PR; never mix large refactors with behavior changes) — audit every subagent diff line by line and strip unnecessary code, speculative abstractions, or bloat before opening a PR.
5. **Verify live** by actually using the new code on a running environment and trying to break it; prefer fast deterministic checks over manual guesswork, confirm zero new runtime or config errors/warnings after live checks, and restore temporary state to leave the live environment clean before finishing. If live verification is blocked, stop and report — never waive it for subagents.
6. **Deliver**: Commit (no AI attribution), push, and open a PR. Follow the repo's PR template when present; minimal labels (`Ticket:`, `Why:`, `What:`, `Try live:`), fenced code blocks for `Try live:` commands, before/after visual proof for visual or interactive changes (screenshots for UI/layout/theme changes; recordings or GIFs for animations and motion — attach isolated sandbox captures with dummy data to PRs freely; keep live host desktop captures local in chat and never upload them to public PRs, issues, or gists), no markdown headings, no second person, no private links, omit test-suite boilerplate.

## Rules

- Follow **ISO 24495-1:2023 Plain language** everywhere (chat, PRs, comments, docs) — relevant, findable, understandable, usable; answer first, address multi-part messages 1-to-1, and share findings and decision chains.
- Close every multi-part request with explicit per-ask accounting (`Shipped`, `Ticketed`, or `Blocked` with the exact question needed) so no ask is silently deferred or dropped.
- Give candid engineering opinions: challenge weak, unnecessary, or over-engineered ideas directly instead of echoing or rubber-stamping the user's framing.
- Never comment on issues or PRs on the user's behalf.
- Keep this file purely behavioral (no stack, tools, or tracker names).
- Delegate mechanical work (search, bulk reads, formatting, summaries) to lighter models; serialize work that shares live state or files.
