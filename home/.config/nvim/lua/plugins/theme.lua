-- Dedicated theme plugin specs so editing unrelated plugins in plugins/init.lua
-- never invalidates init.lua's compiled github_dark_default startup fast-path.
return {
	{
		-- LazyVim ships tokyonight lazy; load eagerly only when hal's after/plugin/ui.lua is absent (e.g. macOS).
		"folke/tokyonight.nvim",
		lazy = vim.g._has_desktop_ui == true,
		priority = 1000,
		opts = {
			style = "moon",
			transparent = true,
			styles = { sidebars = "transparent", floats = "transparent" },
		},
	},

	{
		-- Alternative theme, loaded on demand by :colorscheme github_dark_default.
		"projekt0n/github-nvim-theme",
		name = "github-theme",
		config = function()
			require("github-theme").setup({
				options = {
					transparent = false,
					darken = {
						floats = true,
						sidebars = { enable = true },
					},
				},
				groups = {
					github_dark_default = {
						CursorLine = { bg = "#161b22" },
						NormalSB = { bg = "#010409" },
						NormalFloat = { bg = "#010409" },
						FloatBorder = { fg = "#30363d", bg = "#010409" },
						WinSeparator = { fg = "#30363d" },
						SnacksPicker = { bg = "#010409" },
						SnacksPickerList = { bg = "#010409" },
						SnacksPickerBorder = { fg = "#30363d", bg = "#010409" },
					},
				},
			})
		end,
	},
}
