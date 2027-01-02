local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
	local lazyrepo = "https://github.com/folke/lazy.nvim.git"
	local out = vim.fn.system({
		"git",
		"clone",
		"--filter=blob:none",
		"--branch=stable",
		lazyrepo,
		lazypath,
	})
	if vim.v.shell_error ~= 0 then
		vim.api.nvim_echo({
			{ "Failed to clone lazy.nvim:\n", "ErrorMsg" },
			{ out, "WarningMsg" },
			{ "\nPress any key to exit..." },
		}, true, {})
		vim.fn.getchar()
		os.exit(1)
	end
end
vim.opt.rtp:prepend(lazypath)

-- Disable unused language providers before any runtime/plugin loads.
for _, provider in ipairs({ "node", "perl", "python3", "ruby" }) do
	vim.g["loaded_" .. provider .. "_provider"] = 0
end

-- On Arch/hal, after/plugin/ui.lua applies the desktop theme synchronously; skip loading
-- tokyonight first so startup never pays for two colorschemes.
local has_desktop_ui = vim.g._has_desktop_ui == true

require("lazy").setup({
	spec = {
		{
			"LazyVim/LazyVim",
			import = "lazyvim.plugins",
			opts = { colorscheme = has_desktop_ui and function() end or "tokyonight" },
		},
		{ import = "plugins" },
	},
	defaults = {
		lazy = true,
		version = false,
	},
	install = { colorscheme = { "tokyonight", "habamax" } },
	-- Keep mutable lockfile in XDG state so `Lazy! sync` never dirties stowed dotfiles.
	lockfile = vim.fn.stdpath("state") .. "/lazy-lock.json",
	-- sysupdate runs `Lazy! sync` out of band; skip startup update/spec scanners.
	checker = { enabled = false },
	change_detection = { enabled = false },
	pkg = { enabled = false },
	rocks = { enabled = false },
	performance = {
		cache = { enabled = true },
		rtp = {
			disabled_plugins = {
				"autoread",
				"dir",
				"gzip",
				"man",
				"matchit",
				"matchparen",
				"net",
				"netrwPlugin",
				"osc52",
				"rplugin",
				"spellfile",
				"tar",
				"tarPlugin",
				"tohtml",
				"tutor",
				"zip",
				"zipPlugin",
			},
		},
	},
})
