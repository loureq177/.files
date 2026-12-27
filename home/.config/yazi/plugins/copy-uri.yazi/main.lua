--- @sync entry
local M = {}

local collect_file_uris
local write_uri_list

function M.entry(_, job)
	local uris = collect_file_uris()

	-- Emit yank after snapshotting selection because yank clears cx.active.selected.
	if job and job.args and job.args.yank then
		ya.emit("yank", {})
	end

	local wayland_display = os.getenv("WAYLAND_DISPLAY")
	if not wayland_display or wayland_display == "" or #uris == 0 then
		return
	end

	local payload = table.concat(uris, "\r\n") .. "\r\n"
	ya.async(function()
		write_uri_list(payload)
	end)
end

collect_file_uris = function()
	local uris = {}
	for _, file in pairs(cx.active.selected) do
		if file.path then
			uris[#uris + 1] = "file://" .. ya.percent_encode(tostring(file.path))
		end
	end
	if #uris == 0 then
		local hovered = cx.active.current.hovered
		if hovered and hovered.path then
			uris[1] = "file://" .. ya.percent_encode(tostring(hovered.path))
		end
	end
	table.sort(uris)
	return uris
end

write_uri_list = function(payload)
	local child, spawn_err = Command("wl-copy")
		:arg({ "-t", "text/uri-list" })
		:stdin(Command.PIPED)
		:stdout(Command.NULL)
		:stderr(Command.NULL)
		:spawn()
	if not child then
		ya.notify({
			title = "Copy URI",
			content = "Failed to start wl-copy: " .. tostring(spawn_err),
			timeout = 5,
			level = "error",
		})
		return
	end

	child:write_all(payload)
	child:flush()
	-- Close stdin so wl-copy sees EOF, forks its Wayland clipboard server, and exits.
	ya.drop(child:take_stdin())

	local status, wait_err = child:wait()
	if not status or not status.success then
		ya.notify({
			title = "Copy URI",
			content = "wl-copy failed: " .. tostring(wait_err or (status and status.code)),
			timeout = 5,
			level = "error",
		})
	end
end

return M
