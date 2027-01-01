#!/usr/bin/env bats
# What stow links, and what it must never link.

load helpers

@test "every referenced ~/.local/bin script exists and is executable" {
    local bad=0 file name
    while IFS=: read -r file name; do
        [[ -x "$REPO/home/.local/bin/$name" ]] || { echo "$file refers to .local/bin/$name, which does not exist" >&2; bad=1; }
    done < <(
        cd "$REPO" && repo_files | grep -v '^tests/' | tr '\n' '\0' |
            xargs -0 grep -IoE '\.local/bin/[A-Za-z0-9_-]+' 2>/dev/null |
            sed -E 's|:\.local/bin/|:|' | sort -u
    )
    [[ "$bad" -eq 0 ]]
}

@test "tracked symlinks point at files that exist" {
    # repo_files skips them (-f follows the link), so nothing else would notice.
    local f bad=0
    while IFS= read -r f; do
        [[ -e "$REPO/$f" ]] || { echo "$f -> $(readlink "$REPO/$f") is broken" >&2; bad=1; }
    done < <(git -C "$REPO" ls-files -s | awk '$1 == 120000 { print $4 }')
    [[ "$bad" -eq 0 ]]
}

@test "stow links every tracked file except the docs" {
    need stow
    # Every directory already present, so nothing hides behind a folded link.
    local target="$BATS_TEST_TMPDIR/target" dir path bad=0
    while IFS= read -r dir; do mkdir -p "$target/$dir"; done < <(cd "$REPO/home" && find . -type d -not -path '*/node_modules*')
    while IFS= read -r path; do
        [[ -n "$path" ]] || continue
        git -C "$REPO" ls-files --error-unmatch "home/$path" >/dev/null 2>&1 || continue
        [[ "$path" =~ ^(.*/)?README\.md$ ]] && continue
        echo "home/$path is tracked but .stowrc keeps stow from linking it" >&2
        bad=1
    done < <((cd "$REPO" && stow --verbose=4 --simulate --target "$target" home 2>&1) |
        sed -n 's/^ *Ignoring path \(.*\) due to .*/\1/p' | sort -u)
    [[ "$bad" -eq 0 ]]
}

@test "stow never links secrets or machine-local files" {
    need stow
    local pkgs="$BATS_TEST_TMPDIR/pkgs" target="$BATS_TEST_TMPDIR/home"
    mkdir -p "$pkgs/fix/.ssh" "$target/.ssh"
    cp "$REPO/.stowrc" "$pkgs/.stowrc"
    local secret=(.env .env.local .env-production .ssh/id_ed25519 .ssh/id_rsa .ssh/id_ed25519.pub .ssh/known_hosts
        .ssh/known_hosts.old service.json config.local .zshrc.local .zsh_history)
    local wanted=(.zshenv .ssh/config.example)
    local f
    for f in "${secret[@]}" "${wanted[@]}"; do : >"$pkgs/fix/$f"; done
    (cd "$pkgs" && stow --target "$target" fix)

    local bad=0
    for f in "${secret[@]}"; do
        [[ ! -e "$target/$f" ]] || { echo "linked although it must stay private: $f" >&2; bad=1; }
    done
    for f in "${wanted[@]}"; do
        [[ -e "$target/$f" ]] || { echo "not linked although it is an ordinary dotfile: $f" >&2; bad=1; }
    done
    [[ "$bad" -eq 0 ]]
}

@test "stowing home leaves no dangling links" {
    need stow
    local target="$BATS_TEST_TMPDIR/target"
    mkdir -p "$target"
    (cd "$REPO" && stow --target "$target" home)
    [[ -z "$(find "$target" -xtype l)" ]] || fail "dangling links:" "$(find "$target" -xtype l)"
}

@test "example files keep their real counterparts out of git" {
    local example real
    while IFS= read -r example; do
        real="${example%.example}"
        git -C "$REPO" check-ignore -q "$real" || fail "$real would be committed (not in .gitignore), but $example suggests it is machine-local"
    done < <(repo_files '*.example')
}

@test "the ghostty shader ghostty-effects turns on is in the repo" {
    local shader
    shader="$(grep -oE '^GHOSTTY_SHADER=.*/ghostty/shaders/[a-z_]+\.glsl' "$REPO/home/.local/bin/ghostty-effects")"
    [[ -n "$shader" ]] || fail "ghostty-effects no longer names its shader"
    [[ -f "$REPO/home/.config/ghostty/shaders/${shader##*/}" ]] || fail "missing ${shader##*/}"
}

@test "shared-env does not override bat/config with hardcoded BAT_THEME" {
    ! grep -qE '^\s*export\s+BAT_THEME=' "$REPO/home/.config/zsh/shared-env.zsh"
}

@test "nvim github_dark_default overrides CursorLine and checks compiled cache freshness" {
    grep -q 'CursorLine = { bg = "#161b22" }' "$REPO/home/.config/nvim/lua/plugins/theme.lua"
    grep -q 'compiled_stat.mtime.sec >= theme_stat.mtime.sec' "$REPO/home/.config/nvim/init.lua"
    grep -q 'vim\.g\.inline_diff' "$REPO/home/.config/nvim/lua/plugins/init.lua"
}

<<<<<<< HEAD
@test "sysupdate.d/dotfiles.sh fast-forwards main, idempotently restows, and guards dev state" {
    need stow
    local hook="$REPO/home/.config/sysupdate.d/dotfiles.sh"
    [[ -x "$hook" ]] || fail "dotfiles.sh hook must be executable"

    local origin="$BATS_TEST_TMPDIR/origin.git" work="$BATS_TEST_TMPDIR/work"
    local fakehome="$BATS_TEST_TMPDIR/home" live="$BATS_TEST_TMPDIR/home/.files"
    mkdir -p "$fakehome"

    git init --bare --initial-branch=main "$origin" >/dev/null
    git clone -q "$origin" "$work"
    git -C "$work" config user.email "test@example.com"
    git -C "$work" config user.name "Test"
    git -C "$work" config core.hooksPath /dev/null
    mkdir -p "$work/home/.config/demo"
    cp "$REPO/.stowrc" "$work/.stowrc"
    printf 'v1\n' >"$work/home/.config/demo/a.conf"
    git -C "$work" add -A && git -C "$work" commit -q -m "initial" && git -C "$work" push -q -u origin main

    git clone -q "$origin" "$live"
    git -C "$live" config user.email "test@example.com"
    git -C "$live" config user.name "Test"
    git -C "$live" config core.hooksPath /dev/null

    run_hook() {
        env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE HOME="$fakehome" "$hook"
    }

    # 1. At latest HEAD with missing symlink: still restows idempotently and reports Up to date.
    run run_hook
    assert_status 0
    [[ "$output" == "Up to date" ]] || fail "expected Up to date:" "$output"
    [[ -L "$fakehome/.config/demo/a.conf" ]] || fail "missing symlink was not stowed at latest HEAD"

    # 2. Fast-forwards origin/main and stows new file.
    printf 'v2\n' >"$work/home/.config/demo/b.conf"
    git -C "$work" add -A && git -C "$work" commit -q -m "add b.conf" && git -C "$work" push -q origin main
    run run_hook
    assert_status 0
    [[ "$output" == *"→"*"(1 commit)" ]] || fail "expected commit range summary:" "$output"
    [[ -L "$fakehome/.config/demo/b.conf" ]] || fail "new file not stowed"

    # 3. Stow conflict fails loudly and rolls back HEAD.
    local before_conflict
    before_conflict=$(git -C "$live" rev-parse HEAD)
    printf 'v3\n' >"$work/home/.config/demo/c.conf"
    git -C "$work" add -A && git -C "$work" commit -q -m "add c.conf" && git -C "$work" push -q origin main
    printf 'local\n' >"$fakehome/.config/demo/c.conf"
    run run_hook
    assert_status 1
    [[ "$output" == *"stow conflict"* ]] || fail "expected stow conflict:" "$output"
    [[ "$(git -C "$live" rev-parse HEAD)" == "$before_conflict" ]] || fail "HEAD not rolled back on stow conflict"
    rm -f "$fakehome/.config/demo/c.conf"

    # 4. Dirty tree, feature branch, and diverged main skip with warning.
    printf 'dirty\n' >>"$live/home/.config/demo/a.conf"
    run run_hook
    assert_status 0
    [[ "$output" == "⚠ dirty working tree (skipped)" ]] || fail "dirty tree not skipped:" "$output"
    git -C "$live" checkout -- home/.config/demo/a.conf

    git -C "$live" checkout -q -b feat/test
    run run_hook
    assert_status 0
    [[ "$output" == "⚠ on feat/test (skipped)" ]] || fail "feature branch not skipped:" "$output"
    git -C "$live" checkout -q main

    printf 'local\n' >>"$live/home/.config/demo/a.conf" && git -C "$live" commit -q -am "local"
    run run_hook
    assert_status 0
    [[ "$output" == "⚠ local main diverged (skipped)" ]] || fail "diverged main not skipped:" "$output"
}

@test "post-merge hook restows newly pulled files only in the live checkout" {
    need stow
    local origin="$BATS_TEST_TMPDIR/origin.git"
    local live="$BATS_TEST_TMPDIR/live"
    local other="$BATS_TEST_TMPDIR/other"
    local target="$BATS_TEST_TMPDIR/home"
    mkdir -p "$target"

    git init -q --bare "$origin"
    git clone -q "$origin" "$live"
    git -C "$live" checkout -q -b main
    git -C "$live" config user.email "test@example.com"
    git -C "$live" config user.name "Test"
    mkdir -p "$live/.githooks" "$live/home/.config/demo"
    cp "$REPO/.stowrc" "$live/.stowrc"
    cp "$REPO/.githooks/post-merge" "$live/.githooks/post-merge"
    chmod +x "$live/.githooks/post-merge"
    printf 'return 1\n' >"$live/home/.config/demo/a.lua"
    git -C "$live" add -A
    git -C "$live" commit -q -m "chore: initial"
    git -C "$live" push -q -u origin main
    git -C "$live" config core.hooksPath .githooks
    (cd "$live" && stow --target "$target" home)
    [[ -L "$target/.config/demo/a.lua" ]]

    # Push a new file from a third clone and pull into `other` first: hook runs but must not touch $target.
    local pusher="$BATS_TEST_TMPDIR/pusher"
    git clone -q "$origin" "$other"
    git -C "$other" config core.hooksPath .githooks
    git clone -q "$origin" "$pusher"
    git -C "$pusher" config user.email "test@example.com"
    git -C "$pusher" config user.name "Test"
    printf 'return 2\n' >"$pusher/home/.config/demo/b.lua"
    git -C "$pusher" add -A
    git -C "$pusher" commit -q -m "feat: add b"
    git -C "$pusher" push -q origin main
    FILES_LIVE_REPO="$live" FILES_STOW_TARGET="$target" git -C "$other" pull -q --ff-only origin main
    [[ ! -e "$target/.config/demo/b.lua" ]]

    # Pulling in the live checkout restows the new file automatically.
    FILES_LIVE_REPO="$live" FILES_STOW_TARGET="$target" git -C "$live" pull -q --ff-only origin main
    [[ -L "$target/.config/demo/b.lua" ]]

    # On a stow conflict, warn on stderr without overwriting the existing file or failing the pull.
    printf 'local\n' >"$target/.config/demo/c.lua"
    printf 'repo\n' >"$pusher/home/.config/demo/c.lua"
    git -C "$pusher" add -A
    git -C "$pusher" commit -q -m "feat: add c"
    git -C "$pusher" push -q origin main
    run env FILES_LIVE_REPO="$live" FILES_STOW_TARGET="$target" git -C "$live" pull --ff-only origin main
    assert_status 0
    [[ "$output" == *"stow conflict"* ]]
    [[ ! -L "$target/.config/demo/c.lua" && "$(cat "$target/.config/demo/c.lua")" == "local" ]]
}
