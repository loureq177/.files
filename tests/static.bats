#!/usr/bin/env bats
# Every file parses with the program that will read it.

load helpers

shebang_files() {
    local f first
    repo_files | while IFS= read -r f; do
        IFS= read -r first <"$REPO/$f" || true
        [[ "$first" =~ ^#!.*[/\ ]($1)($|\ ) ]] && printf '%s\n' "$f"
    done
    return 0
}

# check_each CMD... : run CMD FILE for every file on stdin, report all failures.
check_each() {
    local f out bad=0
    while IFS= read -r f; do
        if ! out="$("$@" "$REPO/$f" 2>&1)"; then
            printf '%s\n%s\n' "FAILED: $f" "$out" >&2
            bad=1
        fi
    done
    return "$bad"
}

@test "scripts in .local/bin are executable and have a shebang" {
    local f first bad=0
    while IFS= read -r f; do
        IFS= read -r first <"$REPO/$f" || true
        [[ -x "$REPO/$f" ]] || { echo "not executable: $f" >&2; bad=1; }
        [[ "$first" == '#!'* ]] || { echo "no shebang: $f" >&2; bad=1; }
    done < <(repo_files 'home/.local/bin/*' install.sh)
    [[ "$bad" -eq 0 ]]
}

@test "bash and sh scripts parse" {
    { shebang_files 'bash'; repo_files '*.sh' '*.bash'; } | sort -u | check_each bash -n
    shebang_files 'sh' | check_each sh -n
}

@test "zsh config parses" {
    need zsh
    repo_files 'home/.zshenv.example' 'home/.config/zsh/shared-env.zsh' 'home/.config/zsh/shared.zsh' 'home/.config/zsh/.zshrc.example' | check_each zsh -n
}

@test "shellcheck finds no warnings" {
    need shellcheck
    cd "$REPO"
    { shebang_files 'bash|sh'; repo_files '*.sh'; } | sort -u |
        check_each shellcheck -S warning -s bash -x -e SC1090,SC1091
}

@test "lua files parse" {
    need luac
    repo_files '*.lua' | check_each luac -p
}

@test "json files parse" {
    repo_files '*.json' | check_each python3 -c 'import json, sys; json.load(open(sys.argv[1], encoding="utf-8"))'
}

@test "toml files parse" {
    python3 -c 'import tomllib' 2>/dev/null || skip "needs python 3.11+ (tomllib)"
    repo_files '*.toml' | check_each python3 -c 'import sys, tomllib; tomllib.load(open(sys.argv[1], "rb"))'
}

@test "git config parses" {
    git config --file "$REPO/home/.config/git/config" --list >/dev/null
    git config --file "$REPO/home/.gitconfig.example" --list >/dev/null
}

@test "ghostty config is valid" {
    need ghostty
    export HOME="$BATS_TEST_TMPDIR/home"
    mkdir -p "$HOME/.config/ghostty"
    cp -r "$REPO/home/.config/ghostty/." "$HOME/.config/ghostty/"
    run ghostty +validate-config --config-file="$HOME/.config/ghostty/config"
    assert_status 0
}

@test "btop config keeps default flat process list" {
    ! grep -Eq '^\s*proc_tree\s*=\s*true\b' "$REPO/home/.config/btop/btop.conf"
    ! grep -Eq '^\s*proc_tree_auto_collapse\s*=' "$REPO/home/.config/btop/btop.conf"
    if command -v btop >/dev/null 2>&1; then
        btop --default-config | grep -Eq '^\s*proc_tree\s*=\s*false\b'
    fi
}

@test "yazi config renders cleanly with and without dir-count plugin" {
    need yazi python3
    run python3 - "$REPO/home/.config/yazi" "$BATS_TEST_TMPDIR" <<'EOF'
import fcntl, os, pty, re, select, shutil, struct, subprocess, sys, termios, time

src_cfg, tmp = sys.argv[1], sys.argv[2]
root = os.path.join(tmp, "root")
os.makedirs(os.path.join(root, "alpha"))
os.makedirs(os.path.join(root, "beta"))
for i in range(3):
    open(os.path.join(root, "beta", f"f{i}"), "w").close()

def boot(with_plugin):
    cfg = os.path.join(tmp, f"cfg-{with_plugin}")
    state = os.path.join(tmp, f"state-{with_plugin}")
    shutil.copytree(src_cfg, cfg)
    if not with_plugin:
        shutil.rmtree(os.path.join(cfg, "plugins", "dir-count.yazi"))
    os.makedirs(state, exist_ok=True)
    env = os.environ.copy()
    env.update(YAZI_CONFIG_HOME=cfg, XDG_STATE_HOME=state, YAZI_LOG="debug", TERM="xterm-256color")
    master, slave = pty.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 120, 0, 0))
    proc = subprocess.Popen(["yazi", root], stdin=slave, stdout=slave, stderr=slave, env=env)
    os.close(slave)
    time.sleep(0.25)
    os.write(master, b"\x1b[?62;c")
    out, deadline = b"", time.time() + 1.5
    while time.time() < deadline:
        if select.select([master], [], [], 0.1)[0]:
            try:
                out += os.read(master, 65536)
            except OSError:
                break
    os.write(master, b"q")
    time.sleep(0.2)
    proc.terminate()
    try:
        proc.wait(timeout=2)
    except subprocess.TimeoutExpired:
        proc.kill()
    os.close(master)
    clean = re.sub(rb"\x1b\[[0-9;?]*[A-Za-z]|\x1b\][^\x07\x1b]*(\x07|\x1b\\)", b" ", out).decode("utf-8", "replace")
    log_path = os.path.join(state, "yazi", "yazi.log")
    log = open(log_path, encoding="utf-8").read() if os.path.exists(log_path) else ""
    errors = [line for line in log.splitlines() if "ERROR" in line or "runtime error" in line]
    assert not errors, f"yazi logged errors (with_plugin={with_plugin}): {errors}"
    assert "beta" in clean, f"yazi did not render directory list (with_plugin={with_plugin}): {clean[:300]}"
    if with_plugin:
        assert "3 items" in clean, f"expected eager dir count '3 items': {clean[:500]}"

boot(True)
boot(False)
EOF
    assert_status 0
}
