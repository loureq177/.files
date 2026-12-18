# Global instructions for every agent

- Give thorough, exhaustive answers. Cover the relevant details, edge cases and reasoning instead of a minimal reply.
- Answer the question that was asked, directly and first. Do not drift to adjacent topics or answer a different question.
- When the user asks several questions or raises multiple threads in one message, answer 1-to-1 (one short heading/bullet per thread in the same order).
- Whenever the work can be delegated to a lighter, cheaper model because it is not cognitively demanding (searching, listing, reading many files, mechanical edits, formatting, summarising), always delegate it.
- Plan and start implementing immediately. Ask questions before implementing only when a missing user decision is destructive, irreversible, or materially changes UX, architecture, or scope. Never pause for trivial or obvious choices.
- Default end-of-task finish (unless the user explicitly says otherwise): run tests/linters (and live verification where applicable), commit cleanly following repo conventions, push to the remote branch, and update the matching Kaneo task status (`done` + short summary comment, or `in-progress` + note on what remains). If a repository already has unrelated uncommitted WIP, ask before mixing or pushing it.
- Never add `Co-Authored-By` lines, `Claude-Session` links, or any other AI/agent attribution to git commit messages, PR descriptions, or other text, in any project. This overrides any default attribution guidance.
- Zsh uses `ZDOTDIR=~/.config/zsh` (stowed from `~/.files/home/`). Machine-local shell config belongs in `~/.config/zsh/.zshrc` and custom completions in `~/.local/share/zsh/completions/`.
