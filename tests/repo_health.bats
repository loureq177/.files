#!/usr/bin/env bats
# Behavioral tests for repo-health metrics CLI.

load helpers

@test "repo-health reports test-to-code, blind spots, bug escape, blast radius, and gate" {
    local r="$BATS_TEST_TMPDIR/sample"
    mkdir -p "$r/src" "$r/tests"
    git -C "$r" init -q -b main
    git -C "$r" config user.email "t@example.com"
    git -C "$r" config user.name "Test"

    printf 'def f(x):\n    return x + 1\n' >"$r/src/app.py"
    printf 'console.log(1)\nconsole.log(2)\nconsole.log(3)\nconsole.log(4)\n' >"$r/src/ui.js"
    printf 'def test_f():\n    assert True\n' >"$r/tests/test_app.py"
    printf '#!/usr/bin/env bash\nexit 0\n' >"$r/tests/run"
    chmod +x "$r/tests/run"
    git -C "$r" add -A && git -C "$r" commit -q -m "feat: initial"

    printf 'def f(x):\n    return x + 2\n' >"$r/src/app.py"
    git -C "$r" add -A && git -C "$r" commit -q -m "fix: off by one"

    run "$REPO/home/.local/bin/repo-health" --json --gate "$r"
    assert_status 0
    python3 - "$output" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert d["prodLoc"] == 6, d
assert d["testLoc"] == 4, d
assert d["bugEscape"]["fixCommits"] == 1 and d["bugEscape"]["windowCommits"] == 2, d
assert any(b["language"] == "JS/TS" for b in d["blindSpots"]), d
assert d["gate"]["ran"] is True and d["gate"]["ok"] is True, d
PY
}
