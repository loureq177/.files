#!/usr/bin/env bats
# Ghostty scrollback-in-Neovim keybind and viewer contract.

load helpers

@test "ghostty binds ctrl+shift+o to write_screen_file:open,plain" {
    need ghostty
    export HOME="$BATS_TEST_TMPDIR/home"
    export XDG_CONFIG_HOME="$HOME/.config"
    mkdir -p "$XDG_CONFIG_HOME/ghostty"
    cp -r "$REPO/home/.config/ghostty/." "$XDG_CONFIG_HOME/ghostty/"

    run ghostty +list-keybinds
    assert_status 0
    grep -Fxq 'keybind = ctrl+shift+o=write_screen_file:open,plain' <<<"$output" ||
        fail "ctrl+shift+o is not bound to write_screen_file:open,plain"
}

@test "nvim scrollback viewer trims blanks, cleans up temp export, jumps to bottom, and quits on q" {
    need nvim
    export TMPDIR="$BATS_TEST_TMPDIR/tmp"
    local export_dir="$TMPDIR/AbCdEf0123456789_-XyZw"
    mkdir -p "$export_dir"
    printf 'first line\nsecond line\nlast output\n\n\n' >"$export_dir/screen.txt"

    run nvim --headless -u NONE \
        --cmd "set rtp^=$REPO/home/.config/nvim" \
        --cmd "lua require('config.ghostty_scrollback').setup()" \
        "$export_dir/screen.txt" \
        -c 'lua vim.wait(50, function() return false end)' \
        -c 'lua assert(vim.bo.buftype == "nofile", "expected nofile, got " .. vim.bo.buftype)' \
        -c 'lua assert(not vim.bo.modifiable, "expected nomodifiable")' \
        -c 'lua assert(vim.bo.filetype == "ghostty-scrollback", "unexpected ft: " .. vim.bo.filetype)' \
        -c 'lua assert(vim.api.nvim_buf_line_count(0) == 3, "expected 3 lines, got " .. vim.api.nvim_buf_line_count(0))' \
        -c 'lua assert(vim.api.nvim_win_get_cursor(0)[1] == 3, "expected cursor on line 3")' \
        -c 'lua assert(vim.o.titlestring == "Ghostty Scrollback", "unexpected title: " .. vim.o.titlestring)' \
        -c 'normal q'
    assert_status 0
    [[ ! -e "$export_dir" ]] || fail "temp export directory was not cleaned up: $export_dir"
}

@test "nvim scrollback viewer ignores ordinary screen.txt files" {
    need nvim
    export TMPDIR="$BATS_TEST_TMPDIR/tmp"
    local normal_dir="$TMPDIR/notes"
    mkdir -p "$normal_dir"
    printf 'keep\n\n\n' >"$normal_dir/screen.txt"

    run nvim --headless -u NONE \
        --cmd "set rtp^=$REPO/home/.config/nvim" \
        --cmd "lua require('config.ghostty_scrollback').setup()" \
        "$normal_dir/screen.txt" \
        -c 'lua assert(vim.bo.buftype == "", "unexpected buftype: " .. vim.bo.buftype)' \
        -c 'lua assert(vim.bo.modifiable, "expected modifiable")' \
        -c 'lua assert(vim.api.nvim_buf_line_count(0) == 3, "trailing blanks should stay")' \
        -c 'qa!'
    assert_status 0
    [[ -f "$normal_dir/screen.txt" ]] || fail "ordinary file was deleted"
}
