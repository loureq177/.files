#!/usr/bin/env bats
# Regression tests for tests/pr-guard (prod LOC limit, baseline ratchet, test deletion holdout).

load helpers

_init_guard_repo() {
    local r="$1"
    mkdir -p "$r/tests" "$r/home/.local/bin"
    git -C "$r" init -q -b main
    git -C "$r" config user.email test@example.com
    git -C "$r" config user.name test
    cat >"$r/tests/baselines.json" <<'JSON'
{"max_pr_prod_loc": 20, "nvim_bare_max_ms": 45}
JSON
    printf '%s\n' '@test "keep me" {' '    true' '}' >"$r/tests/sample.bats"
    printf '#!/usr/bin/env sh\necho ok\n' >"$r/home/.local/bin/demo"
    git -C "$r" add -A && git -C "$r" commit -q -m "chore: init"
    git -C "$r" checkout -q -b feat/test
}

@test "pr-guard passes small diffs and blocks >limit prod LOC, loosened baselines, and deleted tests" {
    local r="$BATS_TEST_TMPDIR/repo"
    _init_guard_repo "$r"

    # 1. Clean small diff passes.
    printf 'echo ok2\n' >>"$r/home/.local/bin/demo"
    run "$REPO/tests/pr-guard" --repo "$r" --base main --working-tree
    assert_status 0

    # 2. Exceeding max_pr_prod_loc fails without allow-large-pr and passes with it.
    seq 1 25 | sed 's/^/echo /' >>"$r/home/.local/bin/demo"
    run "$REPO/tests/pr-guard" --repo "$r" --base main --working-tree
    [[ "$status" -ne 0 ]]
    [[ "$output" == *"limit 20"* ]]
    run "$REPO/tests/pr-guard" --repo "$r" --base main --working-tree --labels allow-large-pr
    assert_status 0
    git -C "$r" checkout -- home/.local/bin/demo

    # 3. Tightening a baseline passes; loosening fails without allow-baseline-change.
    printf '{"max_pr_prod_loc": 20, "nvim_bare_max_ms": 30}\n' >"$r/tests/baselines.json"
    run "$REPO/tests/pr-guard" --repo "$r" --base main --working-tree
    assert_status 0

    printf '{"max_pr_prod_loc": 20, "nvim_bare_max_ms": 60}\n' >"$r/tests/baselines.json"
    run "$REPO/tests/pr-guard" --repo "$r" --base main --working-tree
    [[ "$status" -ne 0 ]]
    [[ "$output" == *"nvim_bare_max_ms"* ]]
    run "$REPO/tests/pr-guard" --repo "$r" --base main --working-tree --labels allow-baseline-change
    assert_status 0
    git -C "$r" checkout -- tests/baselines.json

    # 4. Removing an existing @test (or deleting the whole test file) fails without allow-baseline-change.
    rm "$r/tests/sample.bats"
    run "$REPO/tests/pr-guard" --repo "$r" --base main --working-tree
    [[ "$status" -ne 0 ]]
    [[ "$output" == *"removed 1 test case"* ]]
    run "$REPO/tests/pr-guard" --repo "$r" --base main --working-tree --labels allow-baseline-change
    assert_status 0
}
