vim.api.nvim_create_autocmd("User", {
	pattern = "SnacksDashboardOpened",
	once = true,
	callback = function()
		require("config.matrix_intro").play()
	end,
})

-- Not on the first screen: each attaches, as it loads, to the buffers already open.
local function after_first_screen(name)
	return {
		name,
		event = function()
			return { "VeryLazy" }
		end,
	}
end

return {
	after_first_screen("lewis6991/gitsigns.nvim"),
	after_first_screen("gbprod/yanky.nvim"),
	after_first_screen("folke/todo-comments.nvim"),
	after_first_screen("nvim-mini/mini.hipatterns"),
	after_first_screen("stevearc/aerial.nvim"),
	after_first_screen("windwp/nvim-ts-autotag"),

	{
		"projekt0n/github-nvim-theme",
		name = "github-theme",
		lazy = false,
		priority = 1000,
		config = function()
			require("github-theme").setup({ options = { transparent = true } })
		end,
	},

	{ "folke/flash.nvim", enabled = false },

	{
		"esmuellert/codediff.nvim",
		cmd = "CodeDiff",
		keys = {
			{ "<leader>gv", "<cmd>CodeDiff<CR>", desc = "CodeDiff (Working Tree)" },
			{ "<leader>gV", "<cmd>CodeDiff history<CR>", desc = "CodeDiff (Repo History)" },
		},
		opts = {
			-- One column: removed lines show up as virtual lines between the new ones. ]c / [c jump
			-- between changes, q closes, t flips to side by side.
			diff = { layout = "inline" },
		},
		config = function(_, opts)
			require("codediff").setup(opts)

			-- The theme gives the diff groups a foreground, which paints a changed line one colour
			-- over its syntax. Backgrounds only, as in VSCode: the code keeps its highlighting.
			local function diff_highlights()
				local function bg(group)
					return vim.api.nvim_get_hl(0, { name = group, link = false }).bg
				end
				for _, group in ipairs({ "DiffAdd", "DiffChange" }) do
					vim.api.nvim_set_hl(0, group, { bg = bg(group) })
				end
				vim.api.nvim_set_hl(0, "DiffText", { bg = "#4a3f1a" })
			end
			diff_highlights()
			vim.api.nvim_create_autocmd("ColorScheme", { callback = diff_highlights })
		end,
	},

	{
		"stevearc/aerial.nvim",
		opts = {
			on_attach = function(bufnr)
				vim.keymap.set(
					"n",
					"{",
					"<cmd>AerialPrev<CR>",
					{ buffer = bufnr, desc = "Aerial Previous Symbol" }
				)
				vim.keymap.set(
					"n",
					"}",
					"<cmd>AerialNext<CR>",
					{ buffer = bufnr, desc = "Aerial Next Symbol" }
				)
			end,
		},
		keys = {
			{ "<leader>cs", "<cmd>AerialToggle!<CR>", desc = "Aerial (Symbols Outline)" },
		},
	},

	{
		"stevearc/conform.nvim",
		opts = function(_, opts)
			opts.formatters_by_ft = opts.formatters_by_ft or {}
			opts.formatters_by_ft.php = { "php_cs_fixer" }
			opts.formatters_by_ft.markdown = { "prettier" }
			opts.formatters_by_ft.python = { "ruff_organize_imports", "ruff_format" }

			opts.formatters = opts.formatters or {}
			opts.formatters.php_cs_fixer = {
				stdin = false,
				args = {
					"fix",
					"$FILENAME",
					"--no-interaction",
				},
			}
			return opts
		end,
	},

	-- No markdownlint warnings: prettier already formats markdown on save.
	{
		"mfussenegger/nvim-lint",
		opts = function(_, opts)
			opts.linters_by_ft = opts.linters_by_ft or {}
			opts.linters_by_ft.markdown = nil
		end,
	},

	{
		"neovim/nvim-lspconfig",
		-- A file nvim opens with is drawn first: mason's registry and the servers' setup (~27 ms)
		-- come with VeryLazy, and vim.lsp.enable attaches the servers to the buffers already open.
		event = function()
			return {}
		end,
		init = function()
			vim.api.nvim_create_autocmd({ "BufReadPre", "BufNewFile" }, {
				once = true,
				callback = function()
					local function load()
						require("lazy").load({ plugins = { "nvim-lspconfig" } })
					end
					if vim.g.did_very_lazy then
						load()
					else
						vim.api.nvim_create_autocmd(
							"User",
							{ pattern = "VeryLazy", once = true, callback = load }
						)
					end
				end,
			})
		end,
		opts = {
			servers = {
				pyrefly = {},
				ruff = {
					on_attach = function(client, _)
						client.server_capabilities.diagnosticProvider = false
						client.handlers["textDocument/publishDiagnostics"] = function() end
						client.server_capabilities.hoverProvider = false
					end,
				},
			},
		},
	},

	{
		"lervag/vimtex",
		lazy = true,
		ft = { "tex", "bib", "cls", "sty" },
	},

	{
		"HakonHarnes/img-clip.nvim",
		event = "VeryLazy",
		opts = {
			default = {
				dir_path = "assets",
				relative_to_current_file = true,
				file_name = "%Y-%m-%d-%H-%M-%S",
				prompt_for_file_name = false,
				use_absolute_path = false,
				drag_and_drop = { enabled = true, insert_mode = true },
			},
		},
		keys = {
			{ "<leader>ip", "<cmd>PasteImage<CR>", desc = "Paste Image from Clipboard" },
		},
	},

	-- Opens .ipynb as a notebook: real kernels, plots inline in Ghostty, :w keeps the outputs.
	-- Loads on the first notebook, whose read lazy.nvim replays into the plugin's BufReadCmd.
	-- The build fetches a signed backend binary matched to the release, so stay on release tags.
	{
		"sheng-tse/jupynvim",
		version = "*",
		event = "BufReadCmd *.ipynb",
		cmd = { "JupynvimOpen", "JupynvimInstall", "JupynvimKernel" },
		build = function(plugin)
			loadfile(plugin.dir .. "/lua/jupynvim/install.lua")().run(plugin)
		end,
		opts = { image_renderer = "placeholder" },
	},

	-- :Store browses and installs plugins from a catalogue, with the README beside the list.
	{
		"alex-popov-tech/store.nvim",
		cmd = "Store",
		dependencies = {
			{
				"OXY2DEV/markview.nvim",
				-- Only store.nvim's previews: render-markdown keeps drawing the markdown buffers.
				opts = { preview = { filetypes = {} } },
			},
		},
		opts = {},
	},

	-- Headings lose the full-width bar (the default backgrounds are borrowed from DiffText,
	-- DiffAdd, ...) and the #s: the colour and the indent say the level. The theme paints all six
	-- levels the same blue, so each level gets its own colour here.
	-- Code blocks hug the code instead of the whole window.
	{
		"MeanderingProgrammer/render-markdown.nvim",
		opts = {
			heading = {
				-- An empty icon in the place of the #s hides them and leaves the text flush left.
				icons = { "" },
				position = "inline",
				backgrounds = { "RenderMarkdownHeadingBg" },
				foregrounds = {
					"MarkdownHeading1",
					"MarkdownHeading2",
					"MarkdownHeading3",
					"MarkdownHeading4",
					"MarkdownHeading5",
					"MarkdownHeading6",
				},
			},
			-- Text under a heading is shifted right by its level, like org-indent. Headings stay at
			-- their parent's level and only the body moves in.
			indent = { enabled = true, skip_heading = true },
			code = {
				border = "thin",
				left_pad = 1,
				language_pad = 1,
			},
		},
		init = function()
			-- GitHub dark's red, orange, yellow, green, blue and purple, one per heading level.
			local heading_colors = { "#ff7b72", "#ffa657", "#e3b341", "#7ee787", "#79c0ff", "#d2a8ff" }
			local function set_heading_highlights()
				-- A group with no attributes: the heading gets no background at all.
				vim.api.nvim_set_hl(0, "RenderMarkdownHeadingBg", {})
				for level, color in ipairs(heading_colors) do
					vim.api.nvim_set_hl(0, "MarkdownHeading" .. level, { fg = color, bold = true })
				end
			end
			set_heading_highlights()
			-- A colorscheme switch clears every group, so they are set again after it.
			vim.api.nvim_create_autocmd("ColorScheme", { callback = set_heading_highlights })

			-- render-markdown draws its own bar beside the indented text. snacks' guides next to it
			-- show on some lines and not on others, which makes the bar look jagged.
			vim.api.nvim_create_autocmd("FileType", {
				pattern = "markdown",
				callback = function(ev)
					vim.b[ev.buf].snacks_indent = false
				end,
			})
		end,
	},

	{
		"folke/snacks.nvim",
		opts = {
			image = { enabled = true },
			-- <leader>uz reads a markdown file in a centered 100-column strip: the file keeps one line
			-- per paragraph, nvim wraps it there. No dimming of everything but the paragraph.
			zen = { toggles = { dim = false } },
			styles = { zen = { width = 100 } },
			terminal = { win = { wo = { winbar = "" } } },
			explorer = { replace_netrw = true },
			picker = {
				hidden = true,
				ignored = false,
				sources = {
					explorer = {
						layout = { layout = { width = 30 } },
					},
					files = {
						hidden = true,
					},
				},
			},
			dashboard = {
				enabled = true,
				preset = {
					header = table.concat(require("config.matrix_intro").logo, "\n"),
				},
				sections = {
					{ section = "header" },
					{ section = "keys", gap = 1, padding = 1 },
					{ section = "startup" },
				},
			},
		},
	},
}
