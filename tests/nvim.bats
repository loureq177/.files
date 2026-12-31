#!/usr/bin/env bats
# Structural + latency anti-regression gates for Neovim startup.
# Fails deterministically if any plugin sneaks onto the eager startup path
# (bare `nvim` or `nvim <dir>`), or if `nvim .` diverges from bare startup.

load helpers

_measure_startuptime() {
    local cfg="$1" cache="$2" log="$3" target="${4:-}"
    rm -f "$log"
    if [[ -n "$target" ]]; then
        XDG_CONFIG_HOME="$cfg" XDG_CACHE_HOME="$cache" nvim --headless --startuptime "$log" "$target" -c 'qa!'
    else
        XDG_CONFIG_HOME="$cfg" XDG_CACHE_HOME="$cache" nvim --headless --startuptime "$log" -c 'qa!'
    fi
}

_setup_nvim_sandbox() {
    local root="$1"
    mkdir -p "$root/cfg/nvim/after/plugin" "$root/cache/nvim/github-theme"
    ln -s "$REPO/home/.config/nvim/init.lua" "$root/cfg/nvim/init.lua"
    ln -s "$REPO/home/.config/nvim/lazyvim.json" "$root/cfg/nvim/lazyvim.json"
    ln -s "$REPO/home/.config/nvim/lazy-lock.json" "$root/cfg/nvim/lazy-lock.json"
    mkdir -p "$root/cfg/nvim/lua/plugins"
    ln -s "$REPO/home/.config/nvim/lua/config" "$root/cfg/nvim/lua/config"
    # Copy plugins/init.lua with a brand-new mtime so we prove editing unrelated
    # plugins never invalidates the github-theme compiled cache fast-path.
    cp "$REPO/home/.config/nvim/lua/plugins/init.lua" "$root/cfg/nvim/lua/plugins/init.lua"
    ln -s "$REPO/home/.config/nvim/lua/plugins/lang.lua" "$root/cfg/nvim/lua/plugins/lang.lua"
    ln -s "$REPO/home/.config/nvim/lua/plugins/theme.lua" "$root/cfg/nvim/lua/plugins/theme.lua"
    # Minimal desktop ui.lua selecting github dark (mirrors hal's apply-ui output).
    cat >"$root/cfg/nvim/after/plugin/ui.lua" <<'EOF'
local theme = "github"
if vim.g.colors_name ~= "github_dark_default" then
    pcall(vim.cmd.colorscheme, "github_dark_default")
end
EOF
    printf 'vim.g.colors_name = "github_dark_default"\n' >"$root/cache/nvim/github-theme/github_dark_default_compiled"
    touch -d '+2 minutes' "$root/cfg/nvim/lua/plugins/init.lua"
}

@test "nvim config keeps theme cache decoupled from plugins/init.lua and explorer deferred" {
    [[ -f "$REPO/home/.config/nvim/lua/plugins/theme.lua" ]]
    grep -q 'lua/plugins/theme\.lua' "$REPO/home/.config/nvim/init.lua"
    ! grep -q 'plugins/init\.lua' "$REPO/home/.config/nvim/init.lua"
    ! grep -REq 'replace_netrw\s*=\s*true' "$REPO/home/.config/nvim/lua"
}

@test "nvim bare and directory startup never load heavy plugins eagerly and stay within budget" {
    command -v nvim >/dev/null || skip "nvim not installed"
    [[ -d "${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy/lazy.nvim" ]] || skip "lazy.nvim plugins not installed"

    local tmp
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' RETURN
    _setup_nvim_sandbox "$tmp"

    local bare_log="$tmp/bare.log"
    local dir_log="$tmp/dir.log"
    _measure_startuptime "$tmp/cfg" "$tmp/cache" "$bare_log"
    _measure_startuptime "$tmp/cfg" "$tmp/cache" "$dir_log" "$REPO"

    # 1. Structural gate (100% deterministic across CPUs and CI runners):
    # none of these modules may load before NVIM STARTED on bare `nvim` or `nvim <dir>`.
    local forbidden='github-theme|snacks\.picker|snacks\.explorer|mini\.icons|nvim-web-devicons|gitsigns|render-markdown|nvim-treesitter|lspconfig'
    if grep -E "$forbidden" "$bare_log"; then
        echo "Forbidden eager plugin loaded during bare nvim startup" >&2
        return 1
    fi
    if grep -E "$forbidden" "$dir_log"; then
        echo "Forbidden eager plugin loaded during 'nvim <dir>' startup" >&2
        return 1
    fi

    # 2. Timing gate (3-run median): `nvim <dir>` must stay within +10ms of bare `nvim`,
    # and bare `nvim` must stay within budget (default 45ms ceiling for balanced/1.7-2.1GHz; override via NVIM_STARTUP_BUDGET_MS).
    local budget="${NVIM_STARTUP_BUDGET_MS:-45}"
    python3 - "$tmp/cfg" "$tmp/cache" "$REPO" "$budget" <<'PY'
import statistics, subprocess, sys, tempfile, os

cfg, cache, repo, budget = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4])
env = {**os.environ, "XDG_CONFIG_HOME": cfg, "XDG_CACHE_HOME": cache}

def measure(args):
    vals = []
    for _ in range(3):
        with tempfile.NamedTemporaryFile(suffix=".log") as f:
            subprocess.run(["nvim", "--headless", "--startuptime", f.name, *args, "-c", "qa!"], env=env, check=True)
            for ln in open(f.name):
                if "NVIM STARTED" in ln:
                    vals.append(float(ln.split()[0]))
                    break
    return statistics.median(vals)

bare = measure([])
dir_ms = measure([repo])
print(f"nvim startup medians: bare={bare:.1f}ms, dir={dir_ms:.1f}ms, delta={dir_ms - bare:+.1f}ms (budget={budget:.0f}ms)")
assert bare <= budget, f"bare nvim startup {bare:.1f}ms exceeded budget {budget:.0f}ms"
assert (dir_ms - bare) <= 10.0, f"nvim <dir> ({dir_ms:.1f}ms) regressed by {dir_ms - bare:.1f}ms over bare ({bare:.1f}ms)"
PY
}
