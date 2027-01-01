#!/usr/bin/env bash
# sysupdate.d hook: fast-forward ~/.files on main and idempotently restow home/.
set -euo pipefail

repo="${DOTFILES_REPO:-$HOME/.files}"
[[ -e "$repo/.git" ]] || { echo "⚠ ~/.files not found (skipped)"; exit 0; }
command -v git >/dev/null 2>&1 || { echo "⚠ git not installed (skipped)"; exit 0; }
git -C "$repo" remote get-url origin >/dev/null 2>&1 || { echo "⚠ no origin remote (skipped)"; exit 0; }

branch=$(git -C "$repo" symbolic-ref --quiet --short HEAD 2>/dev/null || true)
[[ "$branch" == "main" ]] || { echo "⚠ on ${branch:-detached HEAD} (skipped)"; exit 0; }
[[ -z "$(git -C "$repo" status --porcelain --untracked-files=no 2>/dev/null || true)" ]] || { echo "⚠ dirty working tree (skipped)"; exit 0; }

GIT_TERMINAL_PROMPT=0 git -C "$repo" fetch --quiet origin main
old_rev=$(git -C "$repo" rev-parse HEAD)
target_rev=$(git -C "$repo" rev-parse origin/main)
git -C "$repo" merge-base --is-ancestor "$old_rev" "$target_rev" || { echo "⚠ local main diverged (skipped)"; exit 0; }

count=0
if [[ "$old_rev" != "$target_rev" ]]; then
    git -C "$repo" merge --ff-only --quiet "$target_rev"
    count=$(git -C "$repo" rev-list --count "$old_rev..$target_rev")
fi

if command -v stow >/dev/null 2>&1; then
    mkdir -p "$HOME/.config" "$HOME/.local/share" "$HOME/.local/state" "$HOME/.local/bin" "$HOME/.cache" "$HOME/.agents/skills"
    [[ -e "$HOME/.ssh" ]] || mkdir -m 700 "$HOME/.ssh"
    if ! err=$(cd "$repo" && stow --simulate --restow --target "$HOME" home 2>&1); then
        ((count > 0)) && git -C "$repo" reset --hard --quiet "$old_rev" || true
        printf '%s\n' "$err" >&2
        echo "stow conflict"
        exit 1
    fi
    (cd "$repo" && stow --restow --target "$HOME" home)
fi

if ((count > 0)); then
    echo "${old_rev:0:7} → ${target_rev:0:7} ($count $( ((count == 1)) && echo commit || echo commits ))"
else
    echo "Up to date"
fi
