# .files

My terminal setup for Arch Linux and macOS, linked into `~` with [GNU Stow](https://www.gnu.org/software/stow/).

## What's inside

- **zsh**: zinit, fzf-tab, autosuggestions, syntax highlighting, zsh-vi-mode, starship, zoxide, eza
- **Neovim**: LazyVim
- **Ghostty**, **yazi**, **btop**, **bat**, **lazygit**, **fzf**, **git** with delta, all in Tokyo Night
- **Claude Code**: language servers as plugins, so edits come back with the errors: Pyrefly, TypeScript, Intelephense, Lua and on Arch QML (`claude-plugins/` holds the two the official marketplace lacks)
- **Agent rules**: one `home/.agents/AGENTS.md` for Claude Code, Codex and Antigravity (`install.sh` links it as `~/.codex/AGENTS.md` and `~/.gemini/GEMINI.md`, and imports it in `~/.claude/CLAUDE.md`)
- **Scroll Reverser** (macOS): the trackpad scrolls naturally and the mouse the classic way, both at once; macOS has one setting for the two. It needs Accessibility, granted once by hand
- **Brewfile** for macOS, **packages-arch.txt** for Arch
- **kanata**, one `kanata.kbd` for macOS and Arch: Caps Lock is Escape tapped and Control held. On Arch FreshArchLinux runs it. On macOS kanata comes from brew, pinned, and `install.sh` adds the Karabiner driver its version needs (brew has no cask for it alone; checksum and Apple notarization checked), both raised together there and started at boot; once by hand, macOS asks to turn on the driver (Driver Extensions) and kanata (Input Monitoring). Left Control+Space+Escape stops kanata until the next boot

## Install

```sh
git clone https://github.com/loureq177/.files.git ~/.files
~/.files/install.sh
```

It installs the programs first: Homebrew and the Brewfile on macOS, `packages-arch.txt` with pacman on Arch (and makes zsh the login shell there). `~/.zshenv`, `~/.config/zsh/.zshrc` and `~/.gitconfig` are the machine's own files, copied once from their `.example`: tools write there, and they pull in the repo's `shared-env.zsh`, `shared.zsh` and `~/.config/git/config` (git reads that one by itself). These and the other machine-local files (`~/.ssh/config`, `~/.config/ghostty/config.local`) stay out of git; all but Ghostty's have an `.example`.

The Hyprland desktop that goes with it on Arch is [desktop](https://github.com/loureq177/desktop).
