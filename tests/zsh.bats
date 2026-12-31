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
    export TEST_CACHE="$BATS_TEST_TMPDIR/cache"
    export TEST_BIN="$BATS_TEST_TMPDIR/bin"
    export TEST_CLIP="$BATS_TEST_TMPDIR/clipboard"
    mkdir -p "$TEST_ZDOTDIR" "$TEST_STATE" "$TEST_CACHE" "$TEST_BIN"

    cat >"$TEST_ZDOTDIR/.zshrc" <<EOF
export XDG_DATA_HOME="$TEST_XDG_DATA"
export XDG_CACHE_HOME="$TEST_CACHE"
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

@test "interactive zsh configures standout highlight, clipboard, keymaps, and deferred plugins" {
    setup_zvm_env
    local probe="$BATS_TEST_TMPDIR/probe.txt"
    run python3 - "$TEST_ZDOTDIR" "$TEST_XDG_DATA" "$TEST_STATE" "$TEST_CACHE" "$probe" <<'PY'
import fcntl, os, pty, select, struct, subprocess, sys, termios, time

zdotdir, xdg_data, state_dir, cache_dir, probe_out = sys.argv[1:6]
master, slave = pty.openpty()
fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 100, 0, 0))
env = {**os.environ, "ZDOTDIR": zdotdir, "XDG_DATA_HOME": xdg_data, "XDG_CACHE_HOME": cache_dir,
       "ZSH_STATE_DIR": state_dir, "TERM": "xterm-ghostty", "TERM_PROGRAM": "ghostty"}
proc = subprocess.Popen(["zsh", "-i"], stdin=slave, stdout=slave, stderr=slave, env=env, preexec_fn=os.setsid, close_fds=True)
os.close(slave)

def drain(wait):
    end = time.monotonic() + wait
    while time.monotonic() < end:
        if not select.select([master], [], [], max(0.02, end - time.monotonic()))[0]: break
        try:
            if not os.read(master, 65536): break
        except OSError: break

cmd = (
    'print -rl -- '
    '"highlight=${zle_highlight[*]}" "clip=$ZVM_SYSTEM_CLIPBOARD_ENABLED" "init_mode=$ZVM_LINE_INIT_MODE" '
    '"vicmd_v=$(bindkey -M vicmd v)" "vicmd_V=$(bindkey -M vicmd V)" '
    '"vicmd_k=$(bindkey -M vicmd k)" "vicmd_j=$(bindkey -M vicmd j)" "vicmd_ctrl_z=$(bindkey -M vicmd ^Z)" '
    '"viins_ctrl_u=$(bindkey -M viins ^U)" "viins_tab=$(bindkey -M viins ^I)" '
    '"visual_y=$(bindkey -M visual y)" "visual_k=$(bindkey -M visual k)" "visual_j=$(bindkey -M visual j)" '
    '"visual_v=$(bindkey -M visual v)" "fzf_tab=${+functions[fzf-tab-complete]}" '
    '"viins_ctrl_g=$(bindkey -M viins ^G)" "vicmd_ctrl_g=$(bindkey -M vicmd ^G)" '
    '"viins_ctrl_r=$(bindkey -M viins ^R)" "viins_ctrl_t=$(bindkey -M viins ^T)" '
    "\"viins_alt_c=$(bindkey -M viins '^[c')\" "
    f'>| "{probe_out}"\r'
)
try:
    drain(1.0)
    os.write(master, cmd.encode())
    end = time.monotonic() + 3.0
    while time.monotonic() < end and not os.path.exists(probe_out):
        drain(0.1)
finally:
    proc.terminate()
    try: proc.wait(timeout=2)
    except Exception: proc.kill()
    os.close(master)

assert os.path.exists(probe_out), "probe command did not complete"
print(open(probe_out, encoding="utf-8").read())
PY
    assert_status 0
    [[ "$output" == *"highlight=region:standout"* ]] || fail "expected region:standout" "$output"
    [[ "$output" == *"clip=true"* ]] || fail "expected ZVM_SYSTEM_CLIPBOARD_ENABLED=true" "$output"
    [[ "$output" == *"init_mode=i"* ]] || fail "expected ZVM_LINE_INIT_MODE=i" "$output"
    [[ "$output" == *'vicmd_v="v" zvm_enter_visual_mode'* ]] || fail "vicmd v not bound to zvm" "$output"
    [[ "$output" == *'vicmd_V="V" zvm_enter_visual_mode'* ]] || fail "vicmd V not bound to zvm" "$output"
    [[ "$output" == *'vicmd_k="k" up-line-or-beginning-search'* ]] || fail "vicmd k broken" "$output"
    [[ "$output" == *'vicmd_j="j" down-line-or-beginning-search'* ]] || fail "vicmd j broken" "$output"
    [[ "$output" == *'vicmd_ctrl_z="^Z" __fancy_ctrl_z'* ]] || fail "vicmd ^Z broken" "$output"
    [[ "$output" == *'viins_ctrl_u="^U" backward-kill-line'* ]] || fail "viins ^U broken" "$output"
    if [[ -r "$TEST_XDG_DATA/zinit/plugins/Aloxaf---fzf-tab/fzf-tab.zsh" ]]; then
        [[ "$output" == *'viins_tab="^I" fzf-tab-complete'* ]] || fail "viins Tab not handed off to fzf-tab-complete" "$output"
    else
        [[ "$output" == *'viins_tab="^I" expand-or-complete'* ]] || fail "viins Tab not restored to expand-or-complete" "$output"
    fi
    [[ "$output" == *'visual_y="y" zvm_vi_yank'* ]] || fail "visual y not bound to zvm_vi_yank" "$output"
    [[ "$output" == *'visual_k="k" up-line'* ]] || fail "visual k not bound to up-line" "$output"
    [[ "$output" == *'visual_j="j" down-line'* ]] || fail "visual j not bound to down-line" "$output"
    [[ "$output" == *'visual_v="v" zvm_vi_edit_command_line'* ]] || fail "visual v not bound to zvm_vi_edit_command_line" "$output"
    [[ ! -r "$TEST_XDG_DATA/zinit/plugins/Aloxaf---fzf-tab/fzf-tab.zsh" || "$output" == *"fzf_tab=1"* ]] || fail "fzf-tab not loaded" "$output"
    if command -v fzf &>/dev/null; then
        [[ "$output" == *'viins_ctrl_g="^G" fzf-cd-widget'* ]] || fail "viins ^G not bound to fzf-cd-widget" "$output"
        [[ "$output" == *'vicmd_ctrl_g="^G" fzf-cd-widget'* ]] || fail "vicmd ^G not bound to fzf-cd-widget" "$output"
        [[ "$output" == *'viins_ctrl_r="^R" fzf-history-widget'* ]] || fail "viins ^R not bound to fzf-history-widget" "$output"
        [[ "$output" == *'viins_ctrl_t="^T" fzf-file-widget'* ]] || fail "viins ^T not bound to fzf-file-widget" "$output"
        [[ "$output" == *'viins_alt_c="^[c" fzf-cd-widget'* ]] || fail "viins Alt+C not bound to fzf-cd-widget" "$output"
    fi
}

@test "zsh starts cleanly with zero stderr under normal and TERM=dumb shells" {
    setup_zvm_env
    local term err
    for term in xterm-ghostty dumb; do
        err="$(env ZDOTDIR="$TEST_ZDOTDIR" XDG_DATA_HOME="$TEST_XDG_DATA" XDG_CACHE_HOME="$TEST_CACHE" \
            ZSH_STATE_DIR="$TEST_STATE" TERM="$term" zsh -i -c exit 2>&1 >/dev/null)"
        [[ -z "$err" ]] || fail "unexpected stderr under TERM=$term" "$err"
    done
}

@test "zsh repo never tracks conflicting home/.zshrc and interactive startup stays within baseline" {
    [[ ! -e "$REPO/home/.zshrc" ]] || fail "home/.zshrc must not exist (ZDOTDIR is ~/.config/zsh)"
    setup_zvm_env
    run python3 - "$REPO" "$TEST_ZDOTDIR" "$TEST_XDG_DATA" "$TEST_CACHE" "$TEST_STATE" <<'PY'
import json, os, statistics, subprocess, sys, time
from pathlib import Path

repo, zdotdir, xdg_data, cache_dir, state_dir = sys.argv[1:6]
limit_ms = float(json.loads((Path(repo) / "tests/baselines.json").read_text(encoding="utf-8"))["zsh_startup_max_ms"])
env = {**os.environ, "ZDOTDIR": zdotdir, "XDG_DATA_HOME": xdg_data, "XDG_CACHE_HOME": cache_dir, "ZSH_STATE_DIR": state_dir}
subprocess.run(["zsh", "-i", "-c", "exit"], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True, timeout=5)
vals = []
for _ in range(5):
    t0 = time.perf_counter()
    subprocess.run(["zsh", "-i", "-c", "exit"], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True, timeout=5)
    vals.append((time.perf_counter() - t0) * 1000.0)
med = statistics.median(vals)
assert med <= limit_ms, f"zsh startup median {med:.1f}ms exceeded baseline {limit_ms:.0f}ms ({[round(v, 1) for v in vals]})"
PY
    assert_status 0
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

@test "Tab completion after multiple prompts never recurses or double-wraps autosuggest widgets" {
    setup_zvm_env
    local probe="$BATS_TEST_TMPDIR/tab_probe.txt"
    run python3 - "$TEST_ZDOTDIR" "$TEST_XDG_DATA" "$TEST_STATE" "$TEST_CACHE" "$probe" <<'PY'
import fcntl, os, pty, select, struct, subprocess, sys, termios, time

zdotdir, xdg_data, state_dir, cache_dir, probe_out = sys.argv[1:6]
master, slave = pty.openpty()
fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 100, 0, 0))
env = {**os.environ, "ZDOTDIR": zdotdir, "XDG_DATA_HOME": xdg_data, "XDG_CACHE_HOME": cache_dir,
       "ZSH_STATE_DIR": state_dir, "TERM": "xterm-ghostty", "TERM_PROGRAM": "ghostty"}
proc = subprocess.Popen(["zsh", "-i"], stdin=slave, stdout=slave, stderr=slave, env=env, preexec_fn=os.setsid, close_fds=True)
os.close(slave)

def drain(wait):
    buf = bytearray()
    end = time.monotonic() + wait
    while time.monotonic() < end:
        if not select.select([master], [], [], max(0.02, end - time.monotonic()))[0]: break
        try:
            chunk = os.read(master, 65536)
            if not chunk: break
            buf.extend(chunk)
        except OSError: break
    return buf.decode("utf-8", "replace")

try:
    drain(1.0)
    for _ in range(3):
        os.write(master, b"true\r")
        drain(0.25)
    os.write(master, b"z pra\t")
    tab_out = drain(0.8)
    assert "FUNCNEST" not in tab_out and "maximum nested" not in tab_out, f"Tab recursion detected: {tab_out!r}"
    # Cancel any completion menu and inspect widget table.
    os.write(master, b"\x03\x03")
    drain(0.25)
    os.write(master, f'zle -lL >| "{probe_out}"\r'.encode())
    end = time.monotonic() + 3.0
    while time.monotonic() < end and not os.path.exists(probe_out):
        drain(0.1)
finally:
    proc.terminate()
    try: proc.wait(timeout=2)
    except Exception: proc.kill()
    os.close(master)

assert os.path.exists(probe_out), "widget probe did not complete"
widgets = open(probe_out, encoding="utf-8").read()
assert ".fzf-tab-orig-__tab_complete_dispatch" not in widgets, "fzf-tab captured __tab_complete_dispatch"
assert "autosuggest-orig-2-" not in widgets, "autosuggestions double-wrapped widgets across precmd"
PY
    assert_status 0
}
