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
# ANSI palette indices follow Ghostty's active desktop theme live (no background: terminal shows through).
fzf_colors='fg:-1,bg:-1,gutter:-1,hl:4,fg+:-1:bold,bg+:8,hl+:12,header:3,info:8,pointer:5,marker:5,prompt:4,spinner:5,border:8'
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

# Reject syntactically broken lines and nonexistent bare commands before saving to history.
__zsh_cmd_valid() {
    setopt local_options extended_glob
    local line="$1"
    [[ -n "${line//[[:space:]]/}" ]] || return 1
    zsh -f -o interactive_comments -n <<< "$line" 2>/dev/null || return 1

    local -a words
    words=(${(z)line}) 2>/dev/null || return 0
    local tok i=1
    while (( i <= ${#words} )); do
        tok="${words[i]}"
        case "$tok" in
            [A-Za-z_][A-Za-z0-9_]#=*) (( i++ )) ;;
            *) break ;;
        esac
    done
    (( i <= ${#words} )) || return 0
    tok="${words[i]}"
    while [[ "$tok" == (noglob|nocorrect|exec|command|builtin|time|!) ]]; do
        (( i++ ))
        (( i <= ${#words} )) || return 0
        tok="${words[i]}"
    done
    [[ "$tok" == [A-Za-z0-9_@.-]## ]] || return 0
    [[ "$tok" == */* ]] && return 0
    whence -- "$tok" >/dev/null 2>&1 && return 0
    [[ -d "$tok" ]] && return 0
    [[ -n "${saliases[${tok:e}]:-}" ]] && return 0
    return 1
}

zshaddhistory() {
    local line="${1%%$'\n'}"
    case "$line" in
        ls|l|cd|pwd|clear|exit|history|y|fg|bg) return 1 ;;
    esac
    __zsh_cmd_valid "$line"
}

# Remove syntactically invalid entries from $HISTFILE (supports extended_history, multiline,
# and zsh metafied UTF-8). Pass --dry-run to preview without modifying $HISTFILE.
hist-clean() {
    local dry_run=0
    [[ "${1:-}" == "--dry-run" ]] && dry_run=1
    local hist="${HISTFILE:-${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history}"
    [[ -f "$hist" ]] || { print -u2 "hist-clean: not found: $hist"; return 1; }
    python3 - "$hist" "$dry_run" <<'PY'
import os, re, shutil, subprocess, sys, time

hist_path, dry_run = sys.argv[1], sys.argv[2] == "1"
raw = open(hist_path, "rb").read()

def unmetafy(data: bytes) -> bytes:
    out = bytearray()
    i, n = 0, len(data)
    while i < n:
        b = data[i]
        if b == 0x83 and i + 1 < n:
            out.append(data[i + 1] ^ 0x20)
            i += 2
        else:
            out.append(b)
            i += 1
    return bytes(out)

# Split extended_history into atomic entries (preserving multiline `\` continuations).
entries = []
buf = []
ext_re = re.compile(rb"^: \d+:\d+;")
for line in raw.splitlines(keepends=True):
    if ext_re.match(line) and buf:
        entries.append(b"".join(buf))
        buf = [line]
    else:
        buf.append(line)
if buf:
    entries.append(b"".join(buf))

def cmd_bytes(entry: bytes) -> bytes:
    m = ext_re.match(entry)
    body = entry[m.end():] if m else entry
    # Zsh stores literal newlines inside multiline history entries as `\\\n`.
    return unmetafy(body).replace(b"\\\n", b"\n")

def check_syntax(chunk_cmds: list[bytes]) -> bool:
    script = b"".join(b"__h() {\n" + c + b"\n}\n" for c in chunk_cmds)
    r = subprocess.run(
        ["zsh", "-f", "-o", "interactive_comments", "-n"],
        input=script, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    return r.returncode == 0

def find_bad(idxs: list[int], cmds: list[bytes]) -> set[int]:
    if not idxs:
        return set()
    if check_syntax([cmds[i] for i in idxs]):
        return set()
    if len(idxs) == 1:
        # Re-test standalone (e.g. heredoc or function def that only failed inside wrapper).
        r = subprocess.run(
            ["zsh", "-f", "-o", "interactive_comments", "-n"],
            input=cmds[idxs[0]] + b"\n", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        return set() if r.returncode == 0 else {idxs[0]}
    mid = len(idxs) // 2
    return find_bad(idxs[:mid], cmds) | find_bad(idxs[mid:], cmds)

cmds = [cmd_bytes(e) for e in entries]
bad: set[int] = set()
step = 200
for start in range(0, len(entries), step):
    batch = list(range(start, min(start + step, len(entries))))
    bad |= find_bad(batch, cmds)

if not bad:
    print(f"hist-clean: all {len(entries)} entries are syntactically valid")
    sys.exit(0)

print(f"hist-clean: {len(bad)} invalid out of {len(entries)} entries")
for i in sorted(bad)[:10]:
    preview = cmds[i].decode("utf-8", "replace").strip().splitlines()[0][:80]
    print(f"  - {preview}")
if len(bad) > 10:
    print(f"  ... and {len(bad) - 10} more")

if dry_run:
    sys.exit(0)

backup = f"{hist_path}.bak.{time.strftime('%Y%m%d-%H%M%S')}"
shutil.copy2(hist_path, backup)
tmp = f"{hist_path}.tmp.{os.getpid()}"
with open(tmp, "wb") as f:
    for i, e in enumerate(entries):
        if i not in bad:
            f.write(e)
os.replace(tmp, hist_path)
print(f"hist-clean: wrote {len(entries) - len(bad)} entries (backup: {backup})")
PY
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

ZSH_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
ZINIT_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/zinit/zinit.git"
ZINIT_PLUGINS="${XDG_DATA_HOME:-$HOME/.local/share}/zinit/plugins"

# Cache command-generated init scripts under $ZSH_CACHE_DIR and zcompile them;
# regenerate atomically whenever the binary (or an optional config file) is newer.
__zsh_source_cached() {
  local cache="${ZSH_CACHE_DIR}/$1.zsh" bin="${commands[$2]}" dep="$3"
  [[ -n "$bin" ]] || return 1
  bin="${bin:A}"
  shift 3
  if [[ ! -s "$cache" || "$bin" -nt "$cache" || ( -n "$dep" && -e "$dep" && "$dep" -nt "$cache" ) ]]; then
    [[ -d "$ZSH_CACHE_DIR" ]] || mkdir -p "$ZSH_CACHE_DIR"
    local out tmp="${cache}.tmp.$$"
    out="$("$@" 2>/dev/null)" && [[ -n "$out" ]] || return 1
    print -r -- "$out" >| "$tmp" && mv -f "$tmp" "$cache" || { rm -f "$tmp"; return 1; }
    zcompile "$cache" 2>/dev/null
  fi
  source "$cache"
}

__zsh_gen_starship() {
  local out cont
  out="$(starship init zsh --print-full-init)" || return 1
  cont="$(starship prompt --continuation)"
  print -r -- "${out/PROMPT2=\"\$(* prompt --continuation)\"/PROMPT2=${(qq)cont}}"
}

# Load zinit only to install a missing plugin or when invoked explicitly (e.g. `zinit update`).
zinit() {
  unfunction zinit
  if [[ ! -d "$ZINIT_HOME" ]]; then
    mkdir -p "${ZINIT_HOME:h}"
    git clone --depth 1 https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
  fi
  source "${ZINIT_HOME}/zinit.zsh"
  zinit "$@"
}

__zsh_load_plugin() {
  local file="${ZINIT_PLUGINS}/${1//\//---}/$2"
  if [[ -r "$file" ]]; then
    [[ ! -s "${file}.zwc" || "$file" -nt "${file}.zwc" ]] && zcompile "$file" 2>/dev/null
    source "$file"
  else
    zinit light "$1"
  fi
}

# Completion scripts the tools generate themselves. They live in ZCOMP_GEN_DIR and
# are rebuilt whenever the tool's binary is newer than its file, so updating
# kubectl or Docker refreshes them with no manual step; an up-to-date shell pays
# one stat per tool. To cover another tool, add a line to the table.
ZCOMP_GEN_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/completions"
typeset -A zcomp_generators=(
  kubectl 'completion zsh'
  docker  'completion zsh'
  helm    'completion zsh'
)

# Later entries end up first: generated files beat Homebrew's, which beat the rest.
() {
  local dir
  for dir in "${ZINIT_PLUGINS}/zsh-users---zsh-completions/src" "$HOME/.zfunc" /opt/homebrew/share/zsh/site-functions /home/linuxbrew/.linuxbrew/share/zsh/site-functions "$ZCOMP_GEN_DIR"; do
    [[ -d "$dir" ]] && fpath=("$dir" $fpath)
  done
}

__zsh_init_completions() {
[[ -d "${ZINIT_PLUGINS}/zsh-users---zsh-completions/src" ]] || zinit light zsh-users/zsh-completions
local -i zcomp_regenerated=0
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
        print -r -- "$out" >| "$gen.tmp.$$" && mv -f "$gen.tmp.$$" "$gen" && zcomp_regenerated=1
        break
      fi
    done
  done
}
[[ " ${fpath[*]} " == *" $ZCOMP_GEN_DIR "* ]] || fpath=("$ZCOMP_GEN_DIR" $fpath)
[[ -d "$HOME/.zfunc" && "$HOME/.zfunc" -nt "$ZCOMP_DUMP" ]] && zcomp_regenerated=1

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
() {
  local aws="${commands[aws]}" completer
  [[ -n "$aws" ]] || return
  autoload -Uz bashcompinit && bashcompinit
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
(( $+functions[__zoxide_z_complete] )) && compdef __zoxide_z_complete z
}

[[ -n "${TERM:-}" && "$TERM" != dumb ]] && __zsh_source_cached dircolors dircolors "" dircolors -b

zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '[%d]'
zstyle ':completion:*:*:*:*:processes' command 'ps -ef'
# Match only the completion token, never words inside "-- description".
zstyle ':fzf-tab:*' fzf-flags --delimiter='(\x00|\s+--\s+)' --nth=2
zstyle ':fzf-tab:complete:(cd|__zoxide_z|__zoxide_zi):*' fzf-preview 'eza -1 --icons --color=always --group-directories-first -- "$realpath"'
zstyle ':fzf-tab:complete:(ls|eza|cat|bat|less|head|tail|nvim|vim|cp|mv|rm|yazi|xdg-open|git-(add|diff|checkout|restore)):*' fzf-preview 'if [ -d "$realpath" ]; then eza -1 --icons --color=always --group-directories-first -- "$realpath"; elif [ -f "$realpath" ]; then bat --color=always --style=numbers --line-range=:100 -- "$realpath"; fi'

if [[ -n "${TERM:-}" && "$TERM" != dumb ]]; then
  __zsh_source_cached starship starship "${STARSHIP_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/starship.toml}" __zsh_gen_starship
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

# Start in vi keymap before first prompt so line 1 is already in viins when zsh-vi-mode loads.
# Set ZSH_VI_MODE=0 in $ZDOTDIR/.zshrc to revert to emacs mode.
if (( ${ZSH_VI_MODE:-1} )); then
    bindkey -v
    KEYTIMEOUT=1
else
    bindkey -e
fi

__zsh_source_cached fzf fzf "" fzf --zsh

if (( $+commands[zoxide] )); then
    unalias zi 2>/dev/null
    __zsh_source_cached zoxide zoxide "" zoxide init zsh
fi

autoload -Uz up-line-or-beginning-search down-line-or-beginning-search edit-command-line
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
zle -N edit-command-line

__zsh_bind_keys() {
if (( $+widgets[fzf-cd-widget] )); then
    local _map
    for _map in emacs viins vicmd; do
        bindkey -M "$_map" '^G' fzf-cd-widget
        bindkey -M "$_map" '^R' fzf-history-widget
        bindkey -M "$_map" '^T' fzf-file-widget
        bindkey -M "$_map" '\ec' fzf-cd-widget
    done
fi

bindkey '^p' up-line-or-beginning-search
bindkey '^n' down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search
bindkey '^X^E' edit-command-line

if (( ${ZSH_VI_MODE:-1} )); then
    # Keep backward-kill-line on ^U and prefix history search in normal mode.
    # Leave zvm's own viins (^A/^E/^K/^W/^?/...) and vicmd (v visual, vv edit in $EDITOR) intact.
    bindkey -M viins '^U' backward-kill-line
    bindkey -M vicmd 'k' up-line-or-beginning-search
    bindkey -M vicmd 'j' down-line-or-beginning-search
    bindkey -M vicmd '^[[A' up-line-or-beginning-search
    bindkey -M vicmd '^[[B' down-line-or-beginning-search
    bindkey -M vicmd '^[OA' up-line-or-beginning-search
    bindkey -M vicmd '^[OB' down-line-or-beginning-search
    bindkey -M vicmd '^Z' __fancy_ctrl_z
fi
bindkey '^Z' __fancy_ctrl_z
if (( ${+widgets[fzf-tab-complete]} )); then
    bindkey '^I' fzf-tab-complete
elif (( ! ${__zsh_deferred_done:-0} )); then
    bindkey '^I' __tab_complete_dispatch
else
    bindkey '^I' expand-or-complete
fi
}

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

function __tab_complete_dispatch() {
    (( __zsh_deferred_done )) || __zsh_defer_load
    if (( ${+functions[fzf-tab-complete]} )); then
        zle fzf-tab-complete
    else
        zle expand-or-complete
    fi
}
zle -N __tab_complete_dispatch
typeset -gi __zsh_deferred_done=0
__zsh_bind_keys

# Defer non-first-frame interactive plugins until right after the first prompt renders.
__zsh_defer_load() {
    if (( $# )); then
        zle -F "$1"
        exec {1}<&-
    fi
    (( __zsh_deferred_done )) && return
    __zsh_deferred_done=1

    # Restore builtin Tab binding before fzf-tab captures _ftb_orig_widget, or fzf-tab would
    # save __tab_complete_dispatch and recurse infinitely on every Tab completion.
    bindkey '^I' expand-or-complete
    __zsh_init_completions
    __zsh_load_plugin Aloxaf/fzf-tab fzf-tab.zsh

    if (( ${ZSH_VI_MODE:-1} )); then
        ZVM_INIT_MODE=sourcing
        ZVM_LAZY_KEYBINDINGS=false
        function zvm_config() {
            ZVM_LINE_INIT_MODE=$ZVM_MODE_INSERT
            ZVM_SYSTEM_CLIPBOARD_ENABLED=true
            # Standout (reverse video) follows Ghostty's active desktop theme and stays legible
            # on translucent dark or light backgrounds instead of zvm's hardcoded #4e4e4e gray.
            ZVM_VI_HIGHLIGHT_FOREGROUND=
            ZVM_VI_HIGHLIGHT_BACKGROUND=
            ZVM_VI_HIGHLIGHT_EXTRASTYLE=standout
        }
        __zsh_load_plugin jeffreytse/zsh-vi-mode zsh-vi-mode.zsh
    fi

    __zsh_bind_keys
    __zsh_load_plugin zsh-users/zsh-autosuggestions zsh-autosuggestions.zsh
    __zsh_load_plugin zdharma-continuum/fast-syntax-highlighting fast-syntax-highlighting.plugin.zsh
    # Start autosuggestions after fast-syntax-highlighting wraps widgets so subsequent precmd
    # runs see _zsh_autosuggest_bound_1_* and never re-wrap widgets into nested chains.
    (( $+functions[_zsh_autosuggest_start] )) && _zsh_autosuggest_start

    (( ${ZSH_VI_MODE:-1} && $+functions[zvm_zle-line-init] )) && zvm_zle-line-init
    zle && zle -R
}

__zsh_defer_schedule() {
    add-zsh-hook -d precmd __zsh_defer_schedule
    local fd
    exec {fd}</dev/null
    zle -F "$fd" __zsh_defer_load
}

if [[ -o zle && -n "${TERM:-}" && "$TERM" != dumb ]]; then
    autoload -Uz add-zsh-hook
    add-zsh-hook precmd __zsh_defer_schedule
fi

# Catch installers/agents that blindly write to ~/.zshrc despite ZDOTDIR.
if [[ -f "$HOME/.zshrc" ]]; then
    print -P "%F{yellow}note: ~/.zshrc exists and is ignored (ZDOTDIR=$ZDOTDIR); move entries to $ZDOTDIR/.zshrc%f"
fi
