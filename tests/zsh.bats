#!/usr/bin/env bats
# Interactive zsh-vi-mode behavior (visual selection, clipboard, and keymaps).

load helpers

setup_zvm_env() {
    need zsh python3
    local xdg_data="${XDG_DATA_HOME:-$HOME/.local/share}"
    [[ -r "$xdg_data/zinit/zinit.git/zinit.zsh" ]] || skip "needs zinit installed"
    [[ -r "$xdg_data/zinit/plugins/jeffreytse---zsh-vi-mode/zsh-vi-mode.zsh" ]] || skip "needs zsh-vi-mode installed"

    export TEST_XDG_DATA="$xdg_data"
    export TEST_ZDOTDIR="$BATS_TEST_TMPDIR/zdotdir"
    export TEST_STATE="$BATS_TEST_TMPDIR/state"
    export TEST_BIN="$BATS_TEST_TMPDIR/bin"
    export TEST_CLIP="$BATS_TEST_TMPDIR/clipboard"
    mkdir -p "$TEST_ZDOTDIR" "$TEST_STATE" "$TEST_BIN"

    cat >"$TEST_ZDOTDIR/.zshrc" <<EOF
export XDG_DATA_HOME="$TEST_XDG_DATA"
export ZSH_STATE_DIR="$TEST_STATE"
source "$REPO/home/.config/zsh/shared.zsh"
EOF

    # Mock clipboard binaries so tests never touch the live session clipboard (Linux or macOS).
    cat >"$TEST_BIN/wl-copy" <<EOF
#!/usr/bin/env sh
cat >"$TEST_CLIP"
EOF
    cat >"$TEST_BIN/wl-paste" <<EOF
#!/usr/bin/env sh
cat "$TEST_CLIP" 2>/dev/null
EOF
    cp "$TEST_BIN/wl-copy" "$TEST_BIN/pbcopy"
    cp "$TEST_BIN/wl-paste" "$TEST_BIN/pbpaste"
    chmod +x "$TEST_BIN/wl-copy" "$TEST_BIN/wl-paste" "$TEST_BIN/pbcopy" "$TEST_BIN/pbpaste"
}

@test "zsh-vi-mode configures standout highlight, system clipboard, and eager visual keymaps" {
    setup_zvm_env
    run env ZDOTDIR="$TEST_ZDOTDIR" XDG_DATA_HOME="$TEST_XDG_DATA" ZSH_STATE_DIR="$TEST_STATE" \
        TERM=xterm-ghostty zsh -i -c '
            print -r -- "highlight=${zle_highlight[*]}"
            print -r -- "clip=$ZVM_SYSTEM_CLIPBOARD_ENABLED"
            print -r -- "init_mode=$ZVM_LINE_INIT_MODE"
            print -r -- "lazy=$ZVM_LAZY_KEYBINDINGS"
            print -r -- "vicmd_v=$(bindkey -M vicmd v)"
            print -r -- "vicmd_V=$(bindkey -M vicmd V)"
            print -r -- "vicmd_k=$(bindkey -M vicmd k)"
            print -r -- "vicmd_j=$(bindkey -M vicmd j)"
            print -r -- "visual_y=$(bindkey -M visual y)"
            print -r -- "visual_k=$(bindkey -M visual k)"
            print -r -- "visual_j=$(bindkey -M visual j)"
            if command -v fzf &>/dev/null; then
                print -r -- "viins_ctrl_g=$(bindkey -M viins '^G')"
                print -r -- "vicmd_ctrl_g=$(bindkey -M vicmd '^G')"
            fi
        '
    assert_status 0
    [[ "$output" == *"highlight=region:standout"* ]] || fail "expected region:standout" "$output"
    [[ "$output" == *"clip=true"* ]] || fail "expected ZVM_SYSTEM_CLIPBOARD_ENABLED=true" "$output"
    [[ "$output" == *"init_mode=i"* ]] || fail "expected ZVM_LINE_INIT_MODE=i" "$output"
    [[ "$output" == *"lazy=false"* ]] || fail "expected ZVM_LAZY_KEYBINDINGS=false" "$output"
    [[ "$output" == *'vicmd_v="v" zvm_enter_visual_mode'* ]] || fail "vicmd v not bound to zvm" "$output"
    [[ "$output" == *'vicmd_V="V" zvm_enter_visual_mode'* ]] || fail "vicmd V not bound to zvm" "$output"
    [[ "$output" == *'vicmd_k="k" up-line-or-beginning-search'* ]] || fail "vicmd k broken" "$output"
    [[ "$output" == *'vicmd_j="j" down-line-or-beginning-search'* ]] || fail "vicmd j broken" "$output"
    [[ "$output" == *'visual_y="y" zvm_vi_yank'* ]] || fail "visual y not bound to zvm_vi_yank" "$output"
    [[ "$output" == *'visual_k="k" up-line'* ]] || fail "visual k not bound to up-line" "$output"
    [[ "$output" == *'visual_j="j" down-line'* ]] || fail "visual j not bound to down-line" "$output"
    if command -v fzf &>/dev/null; then
        [[ "$output" == *'viins_ctrl_g="^G" fzf-cd-widget'* ]] || fail "viins ^G not bound to fzf-cd-widget" "$output"
        [[ "$output" == *'vicmd_ctrl_g="^G" fzf-cd-widget'* ]] || fail "vicmd ^G not bound to fzf-cd-widget" "$output"
    fi
}

@test "zsh-vi-mode line visual (V) highlights with standout and yanks selected lines to clipboard" {
    setup_zvm_env
    run python3 - "$TEST_ZDOTDIR" "$TEST_XDG_DATA" "$TEST_STATE" "$TEST_BIN" "$TEST_CLIP" <<'PY'
import fcntl, os, pty, select, struct, subprocess, sys, termios, time

zdotdir, xdg_data, state_dir, mock_bin, clip_path = sys.argv[1:6]
master, slave = pty.openpty()
fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 100, 0, 0))

env = os.environ.copy()
env.update({
    "ZDOTDIR": zdotdir,
    "XDG_DATA_HOME": xdg_data,
    "ZSH_STATE_DIR": state_dir,
    "PATH": f"{mock_bin}:{env.get('PATH', '')}",
    "WAYLAND_DISPLAY": "test-wayland",
    "TERM": "xterm-ghostty",
    "TERM_PROGRAM": "ghostty",
    "COLORTERM": "truecolor",
})

proc = subprocess.Popen(
    ["zsh", "-i"], stdin=slave, stdout=slave, stderr=slave,
    env=env, preexec_fn=os.setsid, close_fds=True,
)
os.close(slave)

def drain(wait=0.4):
    buf = bytearray()
    deadline = time.monotonic() + wait
    while time.monotonic() < deadline:
        r, _, _ = select.select([master], [], [], max(0.02, deadline - time.monotonic()))
        if not r:
            break
        try:
            chunk = os.read(master, 65536)
            if not chunk:
                break
            buf.extend(chunk)
        except OSError:
            break
    return bytes(buf)

try:
    drain(1.5)
    # Enter a 3-line quoted command, enter normal mode, V (line visual), k (extend up), y (yank).
    os.write(master, b"echo 'line1\x16\nline2\x16\nline3'")
    drain(0.35)
    os.write(master, b"\x1b")
    drain(0.25)
    os.write(master, b"V")
    v_out = drain(0.3)
    assert b"\x1b[7m" in v_out, f"expected standout ANSI sequence on V, got {v_out!r}"
    os.write(master, b"k")
    k_out = drain(0.3)
    assert b"\x1b[7m" in k_out, f"expected standout ANSI sequence on k in visual-line, got {k_out!r}"
    os.write(master, b"y")
    drain(0.3)

    clip = open(clip_path, "r", encoding="utf-8").read()
    assert clip == "line2\nline3'\n", f"unexpected clipboard contents: {clip!r}"
finally:
    proc.terminate()
    try:
        proc.wait(timeout=2)
    except Exception:
        proc.kill()
    os.close(master)
PY
    assert_status 0
}
