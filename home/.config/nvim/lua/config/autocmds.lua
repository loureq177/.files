vim.api.nvim_create_autocmd("FileType", {
	pattern = { "markdown", "text" },
	callback = function()
		vim.opt_local.spell = false
	end,
})

-- A wrapped line of a bullet hangs under its text, not under the dash.
vim.api.nvim_create_autocmd("FileType", {
	pattern = "markdown",
	callback = function()
		vim.opt_local.wrap = true
		vim.opt_local.linebreak = true
		vim.opt_local.breakindent = true
		vim.opt_local.breakindentopt = "list:-1"
	end,
})

-- A paragraph is one line, as Overleaf writes it: wrapped at words, not run off the screen.
vim.api.nvim_create_autocmd("FileType", {
	pattern = { "tex", "plaintex", "typst", "rst" },
	callback = function()
		vim.opt_local.wrap = true
		vim.opt_local.linebreak = true
		vim.opt_local.breakindent = true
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

-- The tab is named after what Claude is doing, as with Claude in a terminal of its own: nvim keeps
-- the title Claude sets (OSC 0/2) to itself, so it is passed on as the window title, and Rex or
-- Ghostty take the tab's name from there. Without Claude, the tab is the project's directory.
vim.opt.title = true
vim.opt.titlestring = "%{get(g:, 'claude_title', '') != '' ? g:claude_title : fnamemodify(getcwd(), ':t')}"

local function is_claude(buf)
	return vim.api.nvim_buf_get_name(buf):find("claude", 1, true) ~= nil
end

-- Rex shows what a program is doing (working, waiting for you, done) on its tab, from the program
-- status sequence (OSC 7501). Claude sends it to the terminal it runs in, which is nvim's, so nvim
-- answers its feature query on Rex's behalf and passes the reports on to Rex.
local in_rex = vim.env.REX_BLOCK ~= nil
local status_reply = "\27]7501;?:states=idle,working,done,blocked,error:kinds=permission,question,auth\27\\"

vim.api.nvim_create_autocmd("TermRequest", {
	callback = function(ev)
		if not is_claude(ev.buf) then
			return
		end
		local seq = ev.data.sequence
		local title = seq:match("^\27%][02];(.*)$")
		if title then
			vim.g.claude_title = title
			vim.o.titlestring = vim.o.titlestring -- re-evaluate the title now, not at the next redraw
		elseif in_rex and seq:match("^\27%]7501;") then
			if seq == "\27]7501;?" then
				vim.api.nvim_chan_send(vim.bo[ev.buf].channel, status_reply)
			else
				vim.api.nvim_ui_send(seq .. "\27\\")
			end
		end
	end,
})

vim.api.nvim_create_autocmd("TermClose", {
	callback = function(ev)
		if is_claude(ev.buf) then
			vim.g.claude_title = nil
			vim.o.titlestring = vim.o.titlestring
			if in_rex then
				vim.api.nvim_ui_send("\27]7501;state=clear\27\\")
			end
		end
	end,
})
