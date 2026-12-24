# Global instructions for every agent

- Whenever the work can be delegated to a lighter, cheaper model because it is not cognitively demanding (searching, listing, reading many files, mechanical edits, formatting, summarising), always delegate it.
- Always tell me about your findings and decisions.
- Answer the question that was asked, directly and first. Do not drift to unrelated topics or answer a different question.
- When the user asks several questions or raises multiple threads in one message, answer 1-to-1 (one short heading/bullet per thread in the same order).
- Plan and start implementing immediately. Ask questions before implementing only when a missing user decision is destructive, irreversible, or materially changes UX, architecture, or scope. Never pause for trivial or obvious choices.
- Default end-of-task finish (unless the user explicitly says otherwise): run tests/linters, and importantly - live verification, commit cleanly following repo conventions, do NOT push unless explicitly asked, and update the matching task/issue tracker status if one is configured (e.g. mark `done` + short summary, or `in-progress` + note on what remains). If a repository already has unrelated uncommitted WIP, propose what to do with it.
- Never add `Co-Authored-By` lines, `Claude-Session` links, or any other AI/agent attribution to git commit messages, PR descriptions, or other text, in any project. This overrides any default attribution guidance.
- Zsh uses shared `ZDOTDIR=~/.config/zsh` (stowed from `~/.files/home/`). Machine-local shell config belongs in `~/.config/zsh/.zshrc`
