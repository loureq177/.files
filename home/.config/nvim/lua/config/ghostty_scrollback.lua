local M = {}

-- Ghostty's write_{screen,scrollback,selection}_file writes <TMPDIR>/<22-char url-safe b64>/<name>.txt
-- and retains the temp directory for the opener to consume.
local TEMP_DIR_NAME_LENGTH = 22
local TEMP_DIR_NAME_PATTERN = "^[A-Za-z0-9_-]+$"
local EXPORT_FILENAMES = {
	["screen.txt"] = true,
	["history.txt"] = true,
	["selection.txt"] = true,
}

local configure_scrollback_buffer
local system_temp_dir

function M.setup()
	local group = vim.api.nvim_create_augroup("GhosttyScrollback", { clear = true })
	vim.api.nvim_create_autocmd("BufReadPost", {
		group = group,
		pattern = { "*/screen.txt", "*/history.txt", "*/selection.txt" },
		callback = function(ev)
			if M.is_scrollback_path(ev.match) then
				configure_scrollback_buffer(ev.buf, ev.match)
			end
		end,
	})
end

function M.is_scrollback_path(path)
	if not path or path == "" then
		return false
	end
	local real = vim.uv.fs_realpath(path) or path
	if not EXPORT_FILENAMES[vim.fs.basename(real)] then
		return false
	end
	local temp_dir = vim.fs.dirname(real)
	local dir_name = vim.fs.basename(temp_dir)
	if #dir_name ~= TEMP_DIR_NAME_LENGTH or not dir_name:match(TEMP_DIR_NAME_PATTERN) then
		return false
	end
	return vim.fs.dirname(temp_dir) == system_temp_dir()
end

system_temp_dir = function()
	local raw = vim.env.TMPDIR or vim.env.TMP or "/tmp"
	return vim.uv.fs_realpath(raw) or raw:gsub("/+$", "")
end

local function trim_trailing_blank_lines(buf)
	local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	local last = #lines
	while last > 1 and lines[last]:match("^%s*$") do
		last = last - 1
	end
	if last < #lines then
		vim.api.nvim_buf_set_lines(buf, last, -1, false, {})
	end
end

local function cleanup_temp_export(path)
	local real = vim.uv.fs_realpath(path) or path
	vim.uv.fs_unlink(real)
	vim.uv.fs_rmdir(vim.fs.dirname(real))
end

local function is_standalone_viewer()
	return #vim.api.nvim_list_wins() == 1 and #vim.fn.getbufinfo({ buflisted = 1 }) <= 1
end

local function apply_window_state(buf)
	if not vim.api.nvim_buf_is_valid(buf) then
		return
	end
	local win = vim.fn.bufwinid(buf)
	if win == -1 then
		return
	end
	vim.wo[win].wrap = true
	vim.wo[win].spell = false
	vim.wo[win].signcolumn = "no"
	vim.wo[win].foldcolumn = "0"
	vim.wo[win].list = false

	local last_line = vim.api.nvim_buf_line_count(buf)
	vim.api.nvim_win_set_cursor(win, { last_line, 0 })
	vim.api.nvim_win_call(win, function()
		vim.cmd("normal! zb")
	end)
end

configure_scrollback_buffer = function(buf, path)
	trim_trailing_blank_lines(buf)
	cleanup_temp_export(path)

	-- Mark as an ephemeral non-file buffer before FileType/Snacks.zen runs, and keep oldfiles clean.
	vim.bo[buf].buftype = "nofile"
	vim.bo[buf].bufhidden = "wipe"
	vim.bo[buf].swapfile = false
	vim.bo[buf].undofile = false
	vim.bo[buf].filetype = "ghostty-scrollback"
	vim.bo[buf].modifiable = false
	vim.bo[buf].readonly = true
	pcall(vim.api.nvim_buf_set_name, buf, "ghostty://scrollback")

	if vim.fn.argc(-1) == 1 and is_standalone_viewer() then
		vim.o.shada = ""
		vim.opt.titlestring = "Ghostty Scrollback"
	end

	-- LazyVim defers unnamedplus until VeryLazy and disables it under SSH_CONNECTION; ensure y
	-- always reaches the system clipboard (wl-copy on Wayland) immediately in scrollback mode.
	vim.api.nvim_create_autocmd("TextYankPost", {
		buffer = buf,
		callback = function()
			if vim.v.event.operator ~= "y" or vim.v.event.regname ~= "" then
				return
			end
			if not vim.tbl_contains(vim.opt.clipboard:get(), "unnamedplus") then
				vim.fn.setreg("+", vim.v.event.regcontents, vim.v.event.regtype)
			end
		end,
	})

	vim.keymap.set("n", "q", function()
		if is_standalone_viewer() then
			vim.cmd("qa!")
		else
			vim.cmd("bwipeout!")
		end
	end, { buffer = buf, silent = true, desc = "Close Ghostty scrollback" })

	vim.api.nvim_create_autocmd("BufWinEnter", {
		buffer = buf,
		once = true,
		callback = function()
			vim.schedule(function()
				apply_window_state(buf)
			end)
		end,
	})
	vim.schedule(function()
		apply_window_state(buf)
	end)
end

return M
