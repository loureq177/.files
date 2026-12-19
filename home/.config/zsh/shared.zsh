typeset -U path
# Ghostty injects its integration (bar cursor, title) only into a shell it starts itself, not one an `-e sh -c` execs.
[[ -n "$GHOSTTY_RESOURCES_DIR" ]] && source "$GHOSTTY_RESOURCES_DIR/shell-integration/zsh/ghostty-integration"
[[ -d "$HOME/.config/herd-lite/bin" ]] && path=("$HOME/.config/herd-lite/bin" $path)
[[ -d "${BUN_INSTALL}/bin" ]] && path=("${BUN_INSTALL}/bin" $path)

export FZF_DEFAULT_COMMAND='fd --hidden --strip-cwd-prefix --exclude .git'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND='fd --hidden --strip-cwd-prefix --exclude .git --type d'
export FZF_CTRL_T_OPTS='--no-height --preview "if [ -d {} ]; then eza -T -L 2 --icons --color=always {}; else bat --color=always --style=numbers --line-range=:500 {}; fi" --multi'
export FZF_ALT_C_OPTS='--no-height --preview "eza -T -L 3 --icons --color=always {}"'
if [[ "${OSTYPE:-}" == darwin* ]]; then
  _fzf_copy_cmd='pbcopy'
else
  _fzf_copy_cmd='wl-copy'
fi
export FZF_CTRL_R_OPTS="--preview 'echo {}' --preview-window down:3:hidden:wrap --bind '?:toggle-preview' --bind 'ctrl-y:execute-silent(echo -n {2..} | ${_fzf_copy_cmd})+abort' --header 'CTRL-Y: copy | ?: preview'"
unset _fzf_copy_cmd
# Tokyo Night, by hand: macOS has no apply-ui (the desktop's ui.toml). No background of its
# own (bg, gutter: -1): the terminal's, translucent, shows through.
fzf_colors='bg+:#2d3f76,bg:-1,gutter:-1,fg:#c8d3f5,hl:#65bcff,fg+:#c8d3f5,hl+:#65bcff,header:#ff966c,info:#545c7e,pointer:#ff007c,marker:#ff007c,prompt:#65bcff,spinner:#ff007c,border:#589ed7'
export FZF_DEFAULT_OPTS="--layout=reverse --border --info=inline --bind 'ctrl-/:toggle-preview' --color=${fzf_colors}"

HISTFILE="${ZSH_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/zsh}/history"
[[ -d "${HISTFILE:h}" ]] || mkdir -p "${HISTFILE:h}"
ZCOMP_DUMP="${ZSH_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/zsh}/.zcompdump"
HISTSIZE=100000
SAVEHIST=100000
setopt sharehistory
setopt extended_history
setopt hist_ignore_space
setopt hist_ignore_all_dups
setopt hist_save_no_dups
setopt hist_find_no_dups
setopt hist_reduce_blanks
setopt hist_verify
setopt interactive_comments

# Drop / so Ctrl-W deletes one path segment instead of the entire path.
WORDCHARS='*?_-.[]~=&;!#$%^(){}<>'

setopt auto_cd
setopt auto_push_d
setopt push_d_ignore_dups

zshaddhistory() {
    local line="${1%%$'\n'}"
    case "$line" in
        ls|l|cd|pwd|clear|exit|history|y|fg|bg) return 1 ;;
        *) return 0 ;;
    esac
}

function y() {
    local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
    command yazi "$@" --cwd-file="$tmp"
    IFS= read -r -d '' cwd < "$tmp"
    [ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd"
    rm -f -- "$tmp"
}

alias ls="eza -l --icons --group-directories-first --no-user --no-time --no-permissions --no-filesize --color=always --git"
alias l="eza -laB --icons --group-directories-first"
alias cat="bat -pp"
alias ..="cd ../"
alias ...="cd ../../"
alias ....="cd ../../../"
alias .....="cd ../../../../"
alias ......="cd ../../../../../"

alias -s {txt,md,json,yaml,yml,toml,conf,ini,cfg,log,env,bash,zsh,lua,py,rb,js,ts,jsx,tsx,c,h,cpp,hpp,go,rs,tex,css,scss,sass,gitignore,editorconfig,xml,sql,svelte,vue}=nvim
if [[ "${OSTYPE:-}" == darwin* ]]; then
    alias -s html='open'
    alias -s {pdf,PDF}=open
    alias -s {png,jpg,jpeg,webp,gif,bmp,svg}=open
    alias -s {mp4,mov,avi,mkv,webm,MP4,MOV}=open
else
    alias -s html=xdg-open
    alias -s {pdf,PDF}=xdg-open
    alias -s {png,jpg,jpeg,webp,gif,bmp,svg}=xdg-open
    alias -s {mp4,mov,avi,mkv,webm,MP4,MOV}=xdg-open
fi
alias -s {zip,rar,7z,tar,gz,xz,bz2,iso}=yazi

ZINIT_HOME="${XDG_DATA_HOME}/zinit/zinit.git"
if [[ ! -d "$ZINIT_HOME" ]]; then
  mkdir -p "$(dirname "$ZINIT_HOME")"
  git clone --depth 1 https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi
source "${ZINIT_HOME}/zinit.zsh"

zinit light zsh-users/zsh-completions

# Completion scripts the tools generate themselves. They live in ZCOMP_GEN_DIR and
# are rebuilt whenever the tool's binary is newer than its file, so updating
# kubectl or Docker refreshes them with no manual step; an up-to-date shell pays
# one stat per tool. To cover another tool, add a line to the table.
ZCOMP_GEN_DIR="${XDG_DATA_HOME}/zsh/completions"
typeset -A zcomp_generators=(
  kubectl 'completion zsh'
  docker  'completion zsh'
  helm    'completion zsh'
)
typeset -i zcomp_regenerated=0
() {
  local tool args bin gen cand out
  [[ -d "$ZCOMP_GEN_DIR" ]] || mkdir -p "$ZCOMP_GEN_DIR"
  for tool args in "${(@kv)zcomp_generators}"; do
    bin="${commands[$tool]}"
    [[ -n "$bin" ]] || continue
    bin="${bin:A}"
    gen="$ZCOMP_GEN_DIR/_$tool"
    [[ "$gen" -nt "$bin" ]] && continue
    # The first binary on PATH may be broken (ac-platform's kubectl is killed by
    # macOS on some laptops), so try the others in order.
    for cand in ${(f)"$(whence -pa "$tool")"}; do
      out="$("$cand" ${=args} 2>/dev/null)"
      if [[ -n "$out" ]]; then
        print -r -- "$out" >| "$gen.tmp" && mv -f "$gen.tmp" "$gen" && zcomp_regenerated=1
        break
      fi
    done
  done
}

# Later entries end up first: generated files beat Homebrew's, which beat the rest.
() {
  local dir
  for dir in "$HOME/.zfunc" /opt/homebrew/share/zsh/site-functions /home/linuxbrew/.linuxbrew/share/zsh/site-functions "$ZCOMP_GEN_DIR"; do
    [[ -d "$dir" ]] && fpath=("$dir" $fpath)
  done
}

autoload -Uz compinit
local -a zcompdump_stale
local -i had_extended_glob=0
[[ -o extended_glob ]] && had_extended_glob=1
setopt extended_glob
zcompdump_stale=("$ZCOMP_DUMP"(#qN.mh+24))
(( had_extended_glob )) || unsetopt extended_glob

# -C trusts the cached dump and would not see a script that was just generated.
if (( ${#zcompdump_stale} || zcomp_regenerated )); then
  compinit -d "$ZCOMP_DUMP"
else
  compinit -C -d "$ZCOMP_DUMP"
fi

if [[ -s "$ZCOMP_DUMP" && (! -s "$ZCOMP_DUMP.zwc" || "$ZCOMP_DUMP" -nt "$ZCOMP_DUMP.zwc") ]]; then
  zcompile "$ZCOMP_DUMP"
fi

# aws has no zsh script, only a bash-style completer; take the one that sits next
# to the aws on PATH so the two versions match.
autoload -Uz bashcompinit && bashcompinit
() {
  local aws="${commands[aws]}" completer
  [[ -n "$aws" ]] || return
  completer="${aws:A:h}/aws_completer"
  [[ -x "$completer" ]] || completer="${commands[aws_completer]}"
  [[ -x "$completer" ]] && complete -C "$completer" aws
}

# Wrappers that sit next to kubectl (ac-platform's kubectl-staging and the like)
# complete as kubectl. The emptiness checks matter: ${:h} of nothing is ".".
() {
  local kubectl="${commands[kubectl]}"
  local -a wrappers
  [[ -n "$kubectl" ]] || return
  wrappers=(${kubectl:h}/kubectl-*(N:t))
  (( $#wrappers && $+functions[_kubectl] )) && compdef _kubectl $wrappers
}

[[ -s "${BUN_INSTALL}/_bun" ]] && source "${BUN_INSTALL}/_bun"

(( $+commands[dircolors] )) && eval "$(dircolors -b)"

zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '[%d]'
zstyle ':completion:*:*:*:*:processes' command 'ps -ef'
zstyle ':fzf-tab:complete:(cd|__zoxide_z|__zoxide_zi):*' fzf-preview 'eza -1 --icons --color=always --group-directories-first -- "$realpath"'
zstyle ':fzf-tab:complete:*:*' fzf-preview 'if [ -d "$realpath" ]; then eza -1 --icons --color=always --group-directories-first -- "$realpath"; elif [ -f "$realpath" ]; then bat --color=always --style=numbers --line-range=:100 -- "$realpath"; fi'

zinit light Aloxaf/fzf-tab
zinit ice wait lucid atload'_zsh_autosuggest_start'
zinit light zsh-users/zsh-autosuggestions
zinit ice wait lucid
zinit light zdharma-continuum/fast-syntax-highlighting

if command -v starship &>/dev/null; then
  eval "$(starship init zsh)"
fi

# clear and its prompt in one frame (synchronized output), so Ghostty's cursor trail runs whole.
# The end hooks in at the first prompt, after Ghostty's cursor shape, which would restart the trail.
if [[ "${TERM_PROGRAM:-}" == ghostty ]]; then
    autoload -Uz add-zle-hook-widget add-zsh-hook
    # Screen first, scrollback after: on a prompt line Ghostty scrolls the screen into the
    # scrollback instead of erasing it, so clear's own order (scrollback, then screen) left it there.
    function clear {
        print -n '\e[?2026h'
        if (( $# )); then command clear "$@"; else print -n '\e[H\e[2J\e[3J'; fi
    }
    __sync_end() { print -n '\e[?2026l' }
    __sync_hook() { add-zle-hook-widget line-init __sync_end; add-zsh-hook -d precmd __sync_hook }
    add-zsh-hook precmd __sync_hook
fi

# Trial: vim mode in the terminal. Set ZSH_VI_MODE=0 in $ZDOTDIR/.zshrc to revert to emacs mode.
if (( ${ZSH_VI_MODE:-1} )); then
    bindkey -v
    export KEYTIMEOUT=1

    autoload -Uz select-bracketed select-quoted add-zle-hook-widget
    zle -N select-bracketed
    zle -N select-quoted
    for _km in viopp visual; do
        bindkey -M "$_km" -- '-' vi-up-line-or-history
        for _c in {a,i}${(s..)^:-\'\"\`\|,./:;=+@}; do
            bindkey -M "$_km" "$_c" select-quoted
        done
        for _c in {a,i}${(s..)^:-'()[]{}<>bB'}; do
            bindkey -M "$_km" "$_c" select-bracketed
        done
    done
    unset _km _c

    # Beam cursor in insert mode, steady block in normal mode.
    function __vi_cursor_shape() {
        case "${KEYMAP:-main}" in
            vicmd) print -n '\e[2 q' ;;
            *)     print -n '\e[6 q' ;;
        esac
    }
    add-zle-hook-widget keymap-select __vi_cursor_shape
    add-zle-hook-widget line-init __vi_cursor_shape
else
    bindkey -e
fi

if command -v fzf &>/dev/null; then
    eval "$(fzf --zsh 2>/dev/null)"
fi

if command -v zoxide &>/dev/null; then
    unalias zi 2>/dev/null
    eval "$(zoxide init zsh)"
fi

autoload -Uz up-line-or-beginning-search down-line-or-beginning-search edit-command-line
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
zle -N edit-command-line

bindkey '^p' up-line-or-beginning-search
bindkey '^n' down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search
bindkey '^X^E' edit-command-line

if (( ${ZSH_VI_MODE:-1} )); then
    # Keep ergonomic insert-mode editing and normal-mode history/editor bindings.
    bindkey -M viins '^?' backward-delete-char
    bindkey -M viins '^H' backward-delete-char
    bindkey -M viins '^W' backward-kill-word
    bindkey -M viins '^U' backward-kill-line
    bindkey -M viins '^A' beginning-of-line
    bindkey -M viins '^E' end-of-line
    bindkey -M viins '^K' kill-line
    bindkey -M vicmd 'k' up-line-or-beginning-search
    bindkey -M vicmd 'j' down-line-or-beginning-search
    bindkey -M vicmd '^[[A' up-line-or-beginning-search
    bindkey -M vicmd '^[[B' down-line-or-beginning-search
    bindkey -M vicmd '^[OA' up-line-or-beginning-search
    bindkey -M vicmd '^[OB' down-line-or-beginning-search
    bindkey -M vicmd 'v' edit-command-line
fi

function __fancy_ctrl_z() {
    if [[ $#BUFFER -eq 0 ]]; then
        BUFFER="fg"
        zle accept-line -w
    else
        zle push-input -w
        zle clear-screen -w
    fi
}
zle -N __fancy_ctrl_z
bindkey '^Z' __fancy_ctrl_z
(( ${ZSH_VI_MODE:-1} )) && bindkey -M vicmd '^Z' __fancy_ctrl_z

function __tab_complete_dispatch() {
    if (( ${+functions[fzf-tab-complete]} )); then
        zle fzf-tab-complete
    else
        zle expand-or-complete
    fi
}
zle -N __tab_complete_dispatch
bindkey '^I' __tab_complete_dispatch

# Catch installers/agents that blindly write to ~/.zshrc despite ZDOTDIR.
if [[ -f "$HOME/.zshrc" ]]; then
    print -P "%F{yellow}note: ~/.zshrc exists and is ignored (ZDOTDIR=$ZDOTDIR); move entries to $ZDOTDIR/.zshrc%f"
fi
