export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

export ZDOTDIR="$XDG_CONFIG_HOME/zsh"
export ZSH_STATE_DIR="${XDG_STATE_HOME}/zsh"

export CARGO_HOME="${XDG_DATA_HOME}/cargo"
export RUSTUP_HOME="${XDG_DATA_HOME}/rustup"
export BUN_INSTALL="${XDG_DATA_HOME}/bun"
export NIMBLE_DIR="${XDG_DATA_HOME}/nimble"
export IPYTHONDIR="${XDG_CONFIG_HOME}/ipython"
export WGET_HSTS="${XDG_DATA_HOME}/wget-hsts"
export LESSHISTFILE="${XDG_CACHE_HOME}/less/history"
export NPM_CONFIG_CACHE="${XDG_CACHE_HOME}/npm"
export CUDA_CACHE_PATH="${XDG_CACHE_HOME}/nv"
export KERAS_HOME="${XDG_CONFIG_HOME}/keras"
export _JAVA_OPTIONS="-Djava.util.prefs.userRoot=${XDG_CONFIG_HOME}/java"
# JDK 21 from Homebrew (openjdk@21 is keg-only, nothing else puts it on PATH). Set here, in zshenv,
# ahead of .zshrc, so a machine's setup there that sets a JDK only when JAVA_HOME is empty keeps this one.
if [[ -z "${JAVA_HOME:-}" && -x /opt/homebrew/opt/openjdk@21/bin/java ]]; then
    export JAVA_HOME=/opt/homebrew/opt/openjdk@21
    export PATH="$JAVA_HOME/bin:$PATH"
fi
[[ -n "$XDG_RUNTIME_DIR" ]] && export PULSE_COOKIE="${XDG_RUNTIME_DIR}/pulse-cookie"

export GOPATH="${XDG_DATA_HOME}/go"
export PATH="$HOME/.local/bin:${CARGO_HOME}/bin:${GOPATH}/bin:${BUN_INSTALL}/bin:$PATH"

export EDITOR='nvim'
export VISUAL='nvim'

export MANPAGER="sh -c 'col -bx | bat -l man -p'"
export MANROFFOPT="-c"
export BAT_THEME="tokyonight-moon"

if [[ -d "$HOME/.config/herd-lite/bin" && ":${PHP_INI_SCAN_DIR:-}:" != *":$HOME/.config/herd-lite/bin:"* ]]; then
  export PHP_INI_SCAN_DIR="$HOME/.config/herd-lite/bin${PHP_INI_SCAN_DIR:+:$PHP_INI_SCAN_DIR}"
fi

export NSS_DEFAULT_DB_DIR="${XDG_DATA_HOME}/pki/nssdb"

if [[ -d "/opt/homebrew/opt/coreutils/libexec/gnubin" ]]; then
    export PATH="/opt/homebrew/opt/coreutils/libexec/gnubin:$PATH"
fi
