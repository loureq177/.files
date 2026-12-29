-- Match markdown blockquotes (including nested quotes and quoted list items) so
-- breakindentopt=list:-1 aligns wrapped lines under the text, leaving column 0 free
-- for render-markdown's repeated quote bar.
local MARKDOWN_QUOTE_LIST_PATTERN = [[\|^\s*\%(>\s*\)\+\%(\d\+\.\s\+\|[-*+]\s\+\)\?]]

-- LazyVim sets linebreak globally and wrap on text/plaintex/typst/gitcommit/markdown;
-- extend with tex/rst and add breakindent for readable wrapped prose.
vim.api.nvim_create_autocmd("FileType", {
	pattern = { "markdown", "text", "tex", "plaintex", "typst", "rst" },
	callback = function(ev)
		vim.opt_local.wrap = true
		vim.opt_local.breakindent = true
		if ev.match == "markdown" or ev.match == "text" then
			vim.opt_local.spell = false
		end
		if ev.match == "markdown" then
			vim.opt_local.breakindentopt = "list:-1"
			if not vim.bo[ev.buf].formatlistpat:find(MARKDOWN_QUOTE_LIST_PATTERN, 1, true) then
				vim.bo[ev.buf].formatlistpat = vim.bo[ev.buf].formatlistpat .. MARKDOWN_QUOTE_LIST_PATTERN
			end
		end
	end,
})

-- texlab's hints ("Unused label") stay in the sign column, not between the lines being read.
vim.api.nvim_create_autocmd("LspAttach", {
	callback = function(ev)
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		if client and client.name == "texlab" then
			local vt = vim.diagnostic.config().virtual_text
			vt = vim.tbl_extend("force", type(vt) == "table" and vt or {}, { severity = { min = vim.diagnostic.severity.WARN } })
			vim.diagnostic.config({ virtual_text = vt }, vim.lsp.diagnostic.get_namespace(client.id))
		end
	end,
})

-- Name the terminal tab (Rex or Ghostty) after the project's directory.
vim.opt.title = true
vim.opt.titlestring = "%{fnamemodify(getcwd(), ':t')}"
