vim.loader.enable()

-- Fast-path hal's compiled github_dark_default cache when ui.lua selects GitHub Dark:
-- avoids loading github-theme's setup/hashing modules (~6-8ms) during startup.
local ui_path = vim.fn.stdpath("config") .. "/after/plugin/ui.lua"
local ui_file = io.open(ui_path, "r")
vim.g._has_desktop_ui = ui_file ~= nil
if ui_file then
	local head = ui_file:read(512) or ""
	ui_file:close()
	local theme = head:match('local%s+theme%s*=%s*"([^"]+)"')
	local variant = head:match('local%s+variant%s*=%s*"([^"]+)"')
	if theme == "github" and variant ~= "light" then
		local compiled = vim.fn.stdpath("cache") .. "/github-theme/github_dark_default_compiled"
		local compiled_stat = vim.uv.fs_stat(compiled)
		local theme_stat = vim.uv.fs_stat(vim.fn.stdpath("config") .. "/lua/plugins/theme.lua")
		if compiled_stat and (not theme_stat or compiled_stat.mtime.sec >= theme_stat.mtime.sec) then
			local argc = vim.fn.argc(-1)
			local is_dashboard = argc == 0 or (argc == 1 and vim.fn.isdirectory(vim.fn.argv(0, -1)) == 1)
			if not is_dashboard then
				pcall(dofile, compiled)
			else
				vim.g.colors_name = "github_dark_default"
				local hi = vim.api.nvim_set_hl
				hi(0, "Normal", { fg = "#e6edf3", bg = "#0d1117" })
				hi(0, "NormalFloat", { fg = "#e6edf3", bg = "#010409" })
				hi(0, "SignColumn", { bg = "#0d1117" })
				hi(0, "SnacksDashboardHeader", { fg = "#58a6ff", bold = true })
				hi(0, "SnacksDashboardKey", { fg = "#f0883e", bold = true })
				hi(0, "SnacksDashboardIcon", { fg = "#bc8cff" })
				hi(0, "SnacksDashboardDesc", { fg = "#e6edf3" })
				hi(0, "SnacksDashboardFooter", { fg = "#8b949e" })
				vim.api.nvim_create_autocmd("User", {
					pattern = "VeryLazy",
					once = true,
					callback = function()
						if vim.g.colors_name == "github_dark_default" and pcall(dofile, compiled) then
							-- The compiled theme runs `hi clear` without emitting ColorScheme;
							-- replay it so plugin highlight links (e.g. Snacks dashboard) survive.
							vim.api.nvim_exec_autocmds("ColorScheme", { modeline = false })
						end
					end,
				})
			end
		else
			-- Cache missing or older than theme.lua: recompile once after startup so the next launch hits fast-path.
			vim.api.nvim_create_autocmd("User", {
				pattern = "VeryLazy",
				once = true,
				callback = function()
					local ok, gh = pcall(require, "github-theme")
					if ok and type(gh.compile) == "function" then
						pcall(gh.compile)
					end
				end,
			})
		end
	end
end

require("config.lazy")
