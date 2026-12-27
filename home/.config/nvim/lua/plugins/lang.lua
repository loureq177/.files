-- Consolidated language, editing, test, and debug specs (replaces 23 LazyVim extra imports
-- that added ~10ms of synchronous spec/handler parsing to every startup).

local PRETTIER_FTS = {
	"css",
	"graphql",
	"handlebars",
	"html",
	"javascript",
	"javascriptreact",
	"json",
	"jsonc",
	"less",
	"markdown",
	"markdown.mdx",
	"scss",
	"typescript",
	"typescriptreact",
	"vue",
	"yaml",
}

return {
	-- Editing & navigation extras (lazy on first file / key / cmd).
	{ "nvim-mini/mini.surround", event = "LazyFile", opts = {} },
	{ "gbprod/yanky.nvim", event = "LazyFile", opts = { highlight = { timer = 150 } }, keys = { { "<leader>p", function() Snacks.picker.yanky() end, mode = { "n", "x" }, desc = "Open Yank History" } } },
	{ "monaqa/dial.nvim", keys = { { "<C-a>", function() return require("dial.map").inc_normal() end, expr = true }, { "<C-x>", function() return require("dial.map").dec_normal() end, expr = true } }, opts = {} },
	{ "smjonas/inc-rename.nvim", cmd = "IncRename", keys = { { "<leader>cr", function() return ":IncRename " .. vim.fn.expand("<cword>") end, expr = true, desc = "Rename (inc-rename)" } }, opts = {} },
	{ "nvim-mini/mini.hipatterns", event = "LazyFile", opts = {} },

	-- Language LSP servers (merged once; nvim-lspconfig itself loads after first frame).
	{
		"neovim/nvim-lspconfig",
		opts = {
			servers = {
				dockerls = {},
				docker_compose_language_service = {},
				eslint = {},
				intelephense = {},
				jsonls = {
					on_new_config = function(cfg)
						cfg.settings.json.schemas = cfg.settings.json.schemas or {}
						vim.list_extend(cfg.settings.json.schemas, require("schemastore").json.schemas())
					end,
					settings = { json = { format = { enable = true }, validate = { enable = true } } },
				},
				kotlin_language_server = {},
				marksman = {},
				taplo = {},
				terraformls = {},
				texlab = {},
				vtsls = {},
				yamlls = {
					on_new_config = function(cfg)
						cfg.settings.yaml.schemas = vim.tbl_deep_extend(
							"force",
							cfg.settings.yaml.schemas or {},
							require("schemastore").yaml.schemas()
						)
					end,
					settings = { yaml = { schemaStore = { enable = false, url = "" } } },
				},
			},
		},
	},

	-- Formatters & linters (merged once; lazy on write/format).
	{
		"stevearc/conform.nvim",
		opts = function(_, opts)
			opts.formatters_by_ft = opts.formatters_by_ft or {}
			for _, ft in ipairs(PRETTIER_FTS) do
				opts.formatters_by_ft[ft] = opts.formatters_by_ft[ft] or { "prettier" }
			end
			opts.formatters_by_ft.terraform = { "terraform_fmt" }
			opts.formatters_by_ft.kotlin = { "ktlint" }
			return opts
		end,
	},
	{
		"mfussenegger/nvim-lint",
		opts = {
			linters_by_ft = {
				dockerfile = { "hadolint" },
				kotlin = { "ktlint" },
				terraform = { "terraform_validate" },
			},
		},
	},

	-- Language-specific plugins (loaded strictly on filetype or command).
	{ "b0o/SchemaStore.nvim", lazy = true },
	{ "catppuccin/nvim", name = "catppuccin", enabled = false },
	{ "mfussenegger/nvim-jdtls", ft = "java" },
	{ "linux-cultist/venv-selector.nvim", cmd = "VenvSelect", ft = "python", opts = {}, keys = { { "<leader>cv", "<cmd>VenvSelect<cr>", ft = "python", desc = "Select VirtualEnv" } } },
	{ "iamcco/markdown-preview.nvim", cmd = { "MarkdownPreviewToggle", "MarkdownPreview", "MarkdownPreviewStop" }, ft = "markdown", build = "cd app && yarn install" },
	{
		"kristijanhusak/vim-dadbod-ui",
		cmd = { "DBUI", "DBUIToggle", "DBUIAddConnection", "DBUIFindBuffer" },
		dependencies = {
			{ "tpope/vim-dadbod", lazy = true },
			{ "kristijanhusak/vim-dadbod-completion", ft = { "sql", "mysql", "plsql" }, lazy = true },
		},
		keys = { { "<leader>D", "<cmd>DBUIToggle<CR>", desc = "Toggle DBUI" } },
	},

	-- Test & debug (loaded strictly on command/key).
	{
		"nvim-neotest/neotest",
		cmd = "Neotest",
		dependencies = {
			"nvim-neotest/nvim-nio",
			"nvim-neotest/neotest-python",
			"V13Axel/neotest-pest",
			"olimorris/neotest-phpunit",
		},
		keys = {
			{ "<leader>tt", function() require("neotest").run.run(vim.fn.expand("%")) end, desc = "Run File (Neotest)" },
			{ "<leader>tr", function() require("neotest").run.run() end, desc = "Run Nearest (Neotest)" },
			{ "<leader>ts", function() require("neotest").summary.toggle() end, desc = "Toggle Summary (Neotest)" },
		},
		opts = function()
			return {
				adapters = {
					require("neotest-python"),
					require("neotest-pest"),
					require("neotest-phpunit"),
				},
			}
		end,
	},
	{
		"mfussenegger/nvim-dap",
		dependencies = {
			{ "rcarriga/nvim-dap-ui", dependencies = { "nvim-neotest/nvim-nio" }, opts = {} },
			{ "theHamsta/nvim-dap-virtual-text", opts = {} },
			{ "jay-babu/mason-nvim-dap.nvim", opts = { automatic_installation = false } },
			{ "mfussenegger/nvim-dap-python", ft = "python" },
		},
		keys = {
			{ "<leader>db", function() require("dap").toggle_breakpoint() end, desc = "Toggle Breakpoint" },
			{ "<leader>dc", function() require("dap").continue() end, desc = "Run/Continue" },
			{ "<leader>du", function() require("dapui").toggle() end, desc = "Dap UI" },
		},
	},
}
