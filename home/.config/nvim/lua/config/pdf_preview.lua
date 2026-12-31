-- Fast, cancellable PDF previews and page turning for snacks.picker.
-- Uses poppler's pdftoppm (single-page render) instead of ImageMagick/Ghostscript
-- at 192 DPI with -trim, and cancels stale renders when scrolling rapidly.

local M = {}

local uv = vim.uv or vim.loop
local RENDER_SCALE_PX = 960
local DEBOUNCE_MS = 40

local installed = false
local orig_image_preview = nil

local function is_pdf(path)
	return type(path) == "string" and path:lower():match("%.pdf$") ~= nil
end

local function cancel(state)
	if state.timer then
		if not state.timer:is_closing() then
			state.timer:stop()
			state.timer:close()
		end
		state.timer = nil
	end
	if state.proc then
		pcall(state.proc.kill, state.proc, "sigterm")
		state.proc = nil
	end
	if state.tmp_png then
		pcall(uv.fs_unlink, state.tmp_png)
		state.tmp_png = nil
	end
end

local function cache_png_path(path, stat, page)
	local dir = Snacks.image.config.cache
	vim.fn.mkdir(dir, "p")
	local key = ("%s:%d:%d:%d:p%d:s%d"):format(path, stat.mtime.sec, stat.mtime.nsec or 0, stat.size, page, RENDER_SCALE_PX)
	return ("%s/pdf-%s.png"):format(dir, vim.fn.sha256(key):sub(1, 16))
end

local function render_page(ctx, state, buf, path, cache_png, gen)
	local page = state.page
	local tmp_prefix = ("%s/.tmp-%d-%d"):format(vim.fs.dirname(cache_png), vim.fn.getpid(), gen)
	local tmp_png = tmp_prefix .. ".png"
	state.tmp_png = tmp_png

	local cmd = { "pdftoppm", "-png", "-f", tostring(page), "-l", tostring(page), "-singlefile", "-scale-to", tostring(RENDER_SCALE_PX), "--", path, tmp_prefix }
	local proc
	proc = vim.system(cmd, { text = true }, function(res)
		vim.schedule(function()
			if state.proc == proc then
				state.proc, state.tmp_png = nil, nil
			end
			if state.gen ~= gen or ctx.picker.closed or not vim.api.nvim_buf_is_valid(buf) then
				pcall(uv.fs_unlink, tmp_png)
				return
			end
			ctx.preview:spinner(false)
			if res.code == 0 and uv.fs_stat(tmp_png) then
				local ok = uv.fs_rename(tmp_png, cache_png)
				Snacks.image.buf.attach(buf, { src = ok and cache_png or tmp_png })
				return
			end
			pcall(uv.fs_unlink, tmp_png)
			if page > 1 then
				state.max_page, state.page, state.immediate = page - 1, page - 1, true
				ctx.preview:show(ctx.picker, { force = true })
				ctx.picker:update_titles()
				return
			end
			local err = vim.trim((res.stderr or "") ~= "" and res.stderr or ("pdftoppm exited " .. tostring(res.code)))
			ctx.preview:notify("PDF preview failed: " .. err, "error", { item = false })
		end)
	end)
	state.proc = proc
end

local function preview_pdf(ctx)
	local path = Snacks.picker.util.path(ctx.item)
	if not is_pdf(path) or vim.fn.executable("pdftoppm") ~= 1 then
		return orig_image_preview(ctx)
	end
	local stat = uv.fs_stat(path)
	if not stat then
		ctx.preview:notify("file not found: " .. path, "error", { item = false })
		return
	end

	local state = ctx.preview.state.pdf or { gen = 0 }
	ctx.preview.state.pdf = state
	cancel(state)
	state.gen = state.gen + 1
	local gen = state.gen

	if state.path ~= path or state.mtime ~= stat.mtime.sec or state.size ~= stat.size then
		state.path, state.mtime, state.size, state.page, state.max_page = path, stat.mtime.sec, stat.size, 1, nil
	end
	local immediate = state.immediate == true
	state.immediate = nil

	local buf = ctx.preview:scratch()
	vim.api.nvim_create_autocmd("BufWipeout", {
		buffer = buf,
		once = true,
		callback = function()
			if state.gen == gen then
				cancel(state)
			end
		end,
	})

	local base = ctx.item.preview_title or ctx.item.title or vim.fn.fnamemodify(path, ":t")
	ctx.preview:set_title(state.page > 1 and ("%s (p. %d)"):format(base, state.page) or base)

	local cache_png = cache_png_path(path, stat, state.page)
	if uv.fs_stat(cache_png) then
		Snacks.image.buf.attach(buf, { src = cache_png })
		return
	end

	ctx.preview:spinner(true)
	if immediate then
		render_page(ctx, state, buf, path, cache_png, gen)
		return
	end
	local timer = assert(uv.new_timer())
	state.timer = timer
	timer:start(DEBOUNCE_MS, 0, vim.schedule_wrap(function()
		if state.timer == timer then
			cancel(state)
		end
		if state.gen == gen and not ctx.picker.closed and vim.api.nvim_buf_is_valid(buf) then
			render_page(ctx, state, buf, path, cache_png, gen)
		end
	end))
end

function M.install()
	if installed then
		return
	end
	installed = true
	orig_image_preview = Snacks.picker.preview.image
	Snacks.picker.preview.image = preview_pdf
end

function M.scroll(picker, delta)
	local fallback = delta > 0 and "preview_scroll_down" or "preview_scroll_up"
	local item = picker:current()
	local path = item and Snacks.picker.util.path(item)
	local state = picker.preview and picker.preview.state and picker.preview.state.pdf
	if not (is_pdf(path) and state and state.path == path and picker.preview.win:valid()) then
		return Snacks.picker.actions[fallback](picker)
	end
	local count = vim.fn.mode():sub(1, 1) == "i" and 1 or vim.v.count1
	local target = math.max(1, (state.page or 1) + count * delta)
	if state.max_page then
		target = math.min(state.max_page, target)
	end
	if target == state.page then
		return
	end
	state.page, state.immediate = target, true
	picker.preview:show(picker, { force = true })
	picker:update_titles()
end

return M
