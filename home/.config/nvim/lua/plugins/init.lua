vim.api.nvim_create_autocmd("User", {
	pattern = "SnacksDashboardOpened",
	once = true,
	callback = function()
		require("config.matrix_intro").play()
	end,
})

-- lang.sql adds sqlfluff to Mason, nvim-lint and conform; it needs Python >= 3.10 and is not used here.
local function without_sqlfluff(list)
	return list and vim.tbl_filter(function(name)
		return name ~= "sqlfluff"
	end, list)
end

return {
	{
		"lewis6991/gitsigns.nvim",
		keys = {
			{
				"<leader>gd",
				function()
					local gs = require("gitsigns")
					vim.g.inline_diff = not vim.g.inline_diff
					gs.toggle_deleted(vim.g.inline_diff)
					gs.toggle_linehl(vim.g.inline_diff)
					gs.toggle_word_diff(vim.g.inline_diff)
				end,
				desc = "Toggle Inline Diff Overlay",
			},
		},
	},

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

	{ "folke/flash.nvim", enabled = false },

	{
		"esmuellert/codediff.nvim",
		cmd = "CodeDiff",
		keys = {
			{ "<leader>gv", "<cmd>CodeDiff<CR>", desc = "CodeDiff (Working Tree)" },
			{ "<leader>gV", "<cmd>CodeDiff history<CR>", desc = "CodeDiff (Repo History)" },
			{ "<leader>gf", "<cmd>CodeDiff file HEAD<CR>", desc = "CodeDiff (Current File)" },
			{ "<leader>gF", "<cmd>CodeDiff history %<CR>", desc = "CodeDiff (File History)" },
		},
		opts = {
			-- GitHub-dark-matched diff contrast: subtle line tint, high-contrast changed chars.
			highlights = {
				line_insert = "#132a1f",
				line_delete = "#321a1e",
				char_insert = "#236434",
				char_delete = "#722b2e",
			},
			-- Unified with normal editor habits: ]h/[h walk hunks across files, e jumps straight
			-- back to your normal editable buffer at the cursor line, t flips inline/side-by-side.
			diff = {
				layout = "inline",
				cycle_hunks_across_files = true,
				highlight_added_deleted_files = true,
				compute_moves = true,
				compact = true,
				compact_context_lines = 3,
				gutter_signs = {
					insert_text = "+",
					delete_text = "-",
					highlight_numbers = true,
				},
			},
			explorer = {
				view_mode = "tree",
				indent_markers = true,
				flatten_dirs = true,
				auto_open_on_cursor = true,
				focus_on_select = true,
				line_stats = { enabled = true },
			},
			history = {
				view_mode = "tree",
			},
			keymaps = {
				view = {
					quit = "q",
					toggle_explorer = "<leader>e",
					focus_explorer = "<Tab>",
					next_hunk = "]h",
					prev_hunk = "[h",
					next_file = "]f",
					prev_file = "[f",
					open_in_prev_tab = "e",
					close_on_open_in_prev_tab = true,
					toggle_stage = "s",
					stage_hunk = "<leader>ghs",
					unstage_hunk = "<leader>ghu",
					discard_hunk = "<leader>ghr",
					toggle_layout = "t",
					toggle_compact = "c",
					show_help = "?",
				},
			},
		},
		config = function(_, opts)
			require("codediff").setup(opts)

			-- GitHub-style diff highlights: keep syntax fg intact, make +/- gutters and compact
			-- hunk fold bars match GitHub dark contrast.
			local function diff_highlights()
				local function bg(group)
					return vim.api.nvim_get_hl(0, { name = group, link = false }).bg
				end
				for _, group in ipairs({ "DiffAdd", "DiffChange", "DiffDelete" }) do
					local b = bg(group)
					if b then
						vim.api.nvim_set_hl(0, group, { bg = b })
					end
				end
				local dt = bg("DiffText")
				if dt then
					vim.api.nvim_set_hl(0, "DiffText", { bg = dt })
				end
				vim.api.nvim_set_hl(0, "CodeDiffGutterInsert", { fg = "#3fb950", bg = "#132a1f" })
				vim.api.nvim_set_hl(0, "CodeDiffGutterDelete", { fg = "#f85149", bg = "#321a1e" })
				vim.api.nvim_set_hl(0, "CodeDiffGutterInsertNumber", { fg = "#3fb950" })
				vim.api.nvim_set_hl(0, "CodeDiffGutterDeleteNumber", { fg = "#f85149" })
				vim.api.nvim_set_hl(0, "CodeDiffFolded", { fg = "#8b949e", bg = "#13233a" })
			end
			diff_highlights()
			vim.api.nvim_create_autocmd("ColorScheme", { callback = diff_highlights })

			-- Clean GitHub-style fold banner for compact unchanged sections.
			_G._codediff_foldtext = function()
				local n = vim.v.foldend - vim.v.foldstart + 1
				return string.format("  ⋯  %d unchanged lines  (L%d–%d)  ", n, vim.v.foldstart, vim.v.foldend)
			end

			local inline_sign_ns = vim.api.nvim_create_namespace("codediff-inline-gutter")
			local signed_bufs = {}
			local function clear_inline_signs(tabpage)
				local prev = tabpage and signed_bufs[tabpage]
				if prev and vim.api.nvim_buf_is_valid(prev) then
					vim.api.nvim_buf_clear_namespace(prev, inline_sign_ns, 0, -1)
				end
				if tabpage then
					signed_bufs[tabpage] = nil
				end
			end

			local function style_diff_panes(tabpage)
				local sess = require("codediff").get_session(tabpage)
				if not sess then
					return
				end
				for _, side in ipairs({ sess.original, sess.modified }) do
					local win = side and side.winid
					if win and vim.api.nvim_win_is_valid(win) then
						vim.wo[win].relativenumber = false
						vim.wo[win].number = true
						vim.wo[win].cursorline = false
						vim.wo[win].foldtext = "v:lua._codediff_foldtext()"
						vim.wo[win].fillchars = "fold: ,eob: "
						vim.wo[win].winhighlight = "Folded:CodeDiffFolded"
					end
				end

				-- CodeDiff places +/- gutter signs automatically in side-by-side and whole-file
				-- modes, but clears them in inline mode; mirror + signs on inline added hunks.
				clear_inline_signs(tabpage)
				local mod_buf = sess.modified and sess.modified.bufnr
				if mod_buf and vim.api.nvim_buf_is_valid(mod_buf) then
					vim.api.nvim_buf_clear_namespace(mod_buf, inline_sign_ns, 0, -1)
					if sess.layout == "inline" and sess.changes and #sess.changes > 0 then
						signed_bufs[tabpage] = mod_buf
						local line_count = vim.api.nvim_buf_line_count(mod_buf)
						for _, ch in ipairs(sess.changes) do
							local r = ch.modified
							if r and r.end_line > r.start_line then
								local s = math.max(r.start_line - 1, 0)
								local e = math.min(r.end_line - 1, line_count)
								if e > s then
									pcall(vim.api.nvim_buf_set_extmark, mod_buf, inline_sign_ns, s, 0, {
										end_row = e - 1,
										end_col = 0,
										sign_text = "+",
										sign_hl_group = "CodeDiffGutterInsert",
										number_hl_group = "CodeDiffGutterInsertNumber",
										priority = 100,
										strict = false,
									})
								end
							end
						end
					end
				end
			end

			local grp = vim.api.nvim_create_augroup("CodeDiffGitHubStyle", { clear = true })
			vim.api.nvim_create_autocmd("User", {
				group = grp,
				pattern = { "CodeDiffOpen", "CodeDiffRender" },
				callback = function(ev)
					style_diff_panes(ev.data and ev.data.tabpage)
				end,
			})
			vim.api.nvim_create_autocmd("User", {
				group = grp,
				pattern = "CodeDiffClose",
				callback = function(ev)
					clear_inline_signs(ev.data and ev.data.tabpage)
				end,
			})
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
			for _, ft in ipairs({ "sql", "mysql", "plsql" }) do
				opts.formatters_by_ft[ft] = without_sqlfluff(opts.formatters_by_ft[ft])
			end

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
			for _, ft in ipairs({ "sql", "mysql", "plsql" }) do
				opts.linters_by_ft[ft] = without_sqlfluff(opts.linters_by_ft[ft])
			end
		end,
	},

	{
		"mason-org/mason.nvim",
		opts = function(_, opts)
			opts.ensure_installed = without_sqlfluff(opts.ensure_installed)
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
				-- Upstream mason-registry points jdtls at an expired Eclipse snapshot URL (404).
				jdtls = { mason = false },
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
		cmd = "PasteImage",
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

	-- Keep native #/##/### headings in the active theme's colors (no full-width bars or
	-- hardcoded palette) and hug code blocks to their content.
	{
		"MeanderingProgrammer/render-markdown.nvim",
		ft = { "markdown", "norg", "rmd", "org" },
		opts = {
			heading = { enabled = false },
			-- Neovim cannot repeat inline virtual text on soft-wrapped lines, so org-indent makes
			-- wrapped continuation lines snap back to column 0.
			indent = { enabled = false },
			-- Paired with markdown's formatlistpat and breakindentopt=list:-1 so the quote bar
			-- repeats cleanly down every wrapped blockquote/callout line.
			quote = { repeat_linebreak = true },
			code = {
				border = "thin",
				left_pad = 1,
				language_pad = 1,
			},
		},
		config = function(_, opts)
			require("render-markdown").setup(opts)

			-- Preserve themes that already color heading levels distinctly (e.g. Tokyo Night);
			-- for monochrome-heading themes (e.g. GitHub Dark/Light, hal desktop fallback),
			-- derive 6 distinct colors from the active theme's semantic groups with zero hex.
			local heading_fallback_groups = {
				"Keyword",
				"Type",
				"DiagnosticWarn",
				"Added",
				"Constant",
				"Function",
				"DiagnosticInfo",
				"String",
				"DiagnosticError",
				"PreProc",
			}
			local function apply_theme_heading_colors()
				local h1 = vim.api.nvim_get_hl(0, { name = "@markup.heading.1.markdown", link = false }).fg
				local h2 = vim.api.nvim_get_hl(0, { name = "@markup.heading.2.markdown", link = false }).fg
				if h1 and h2 and h1 ~= h2 then
					return
				end
				local seen, level = {}, 1
				for _, group in ipairs(heading_fallback_groups) do
					local fg = vim.api.nvim_get_hl(0, { name = group, link = false }).fg
					if fg and not seen[fg] then
						seen[fg] = true
						vim.api.nvim_set_hl(0, "@markup.heading." .. level .. ".markdown", { fg = fg, bold = true })
						level = level + 1
						if level > 6 then
							break
						end
					end
				end
			end
			apply_theme_heading_colors()
			vim.api.nvim_create_autocmd("ColorScheme", { callback = apply_theme_heading_colors })

			-- Keep snacks' code indent guides off in markdown prose.
			vim.b.snacks_indent = false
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
		opts = function(_, opts)
			opts.image = {
				enabled = true,
				convert = {
					magick = {
						-- 120 DPI without pixel-scanning -trim speeds up Ghostscript/ImageMagick
						-- PDF conversion ~2.5-3x for direct buffer opens and systems without pdftoppm.
						pdf = { "-density", 120, "{src}[{page}]", "-background", "white", "-alpha", "remove" },
					},
				},
			}
			opts.scroll = {
				animate = { duration = { step = 10, total = 150 }, easing = "linear" },
				-- Match the 200ms key-repeat delay so holding <C-d>/<C-u> enters repeat cadence immediately.
				animate_repeat = { delay = 250, duration = { step = 5, total = 60 }, easing = "linear" },
			}
			-- <leader>uz reads prose in a centered 100-column strip without a dimmed backdrop overlay.
			opts.zen = {
				toggles = { dim = false },
				on_open = function(win)
					-- snacks.zen syncs the hidden parent window on every CursorMoved, which causes
					-- duplicate snacks.scroll animations on both windows while holding <C-d>/<C-u>.
					local parent = vim.iter(vim.fn.win_findbuf(win.buf)):find(function(w)
						return w ~= win.win and vim.api.nvim_win_get_config(w).relative == ""
					end)
					vim.schedule(function()
						if win:win_valid() then
							vim.api.nvim_clear_autocmds({ group = win.augroup, event = "CursorMoved" })
						end
					end)
					win:on("WinClosed", function()
						if parent and vim.api.nvim_win_is_valid(parent) and win:win_valid() then
							pcall(vim.api.nvim_win_set_cursor, parent, vim.api.nvim_win_get_cursor(win.win))
						end
					end, { win = true })
				end,
			}
			opts.styles = {
				zen = {
					width = 100,
					backdrop = {
						transparent = false,
						blend = 0,
						win = { wo = { winhighlight = "Normal:Normal" } },
					},
				},
			}
			opts.terminal = { win = { wo = { winbar = "" } } }
			opts.explorer = { replace_netrw = true }
			opts.picker = vim.tbl_deep_extend("force", opts.picker or {}, {
				ignored = false,
				config = function(picker_opts)
					require("config.pdf_preview").install()
					return picker_opts
				end,
				actions = {
					preview_scroll_down = function(picker)
						require("config.pdf_preview").scroll(picker, 1)
					end,
					preview_scroll_up = function(picker)
						require("config.pdf_preview").scroll(picker, -1)
					end,
				},
				win = {
					input = {
						keys = {
							["<PageDown>"] = { "preview_scroll_down", mode = { "i", "n" } },
							["<PageUp>"] = { "preview_scroll_up", mode = { "i", "n" } },
						},
					},
					list = {
						keys = {
							["<PageDown>"] = "preview_scroll_down",
							["<PageUp>"] = "preview_scroll_up",
						},
					},
					preview = {
						keys = {
							["<c-f>"] = "preview_scroll_down",
							["<c-b>"] = "preview_scroll_up",
							["<PageDown>"] = "preview_scroll_down",
							["<PageUp>"] = "preview_scroll_up",
						},
					},
				},
				sources = {
					explorer = {
						auto_close = true,
						layout = { layout = { width = 30 } },
					},
				},
			})
			local intro = require("config.matrix_intro")
			opts.dashboard = {
				enabled = true,
				preset = {
					header = intro.shows_on_start() and table.concat(intro.logo, "\n") or "",
				},
				sections = {
					{ section = "header" },
					{ section = "keys", gap = 1, padding = 1 },
					{ section = "startup" },
				},
			}
			return opts
		end,
	},
}
