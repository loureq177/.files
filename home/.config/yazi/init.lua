local has_dir_count, dir_count = pcall(require, "dir-count")
local format_size
local format_mtime

function Linemode:size_and_mtime()
	local size = format_size(self._file)
	local mtime = format_mtime(self._file.cha.mtime)
	local text
	if size ~= "" and mtime ~= "" then
		text = string.format("%s  %11s", size, mtime)
	elseif size ~= "" then
		text = string.format("%s  %11s", size, "")
	elseif mtime ~= "" then
		text = string.format("%11s", mtime)
	else
		return ""
	end

	if self._file.is_hovered then
		return ui.Span(text):bold(false)
	end
	return ui.Span(text):fg("darkgray")
end

-- Keep the status bar quiet: hide directory block size (4K), rainbow perms, and Top/Bot.
Status:children_remove(1, Status.LEFT)
Status:children_remove(2, Status.LEFT)
Status:children_remove(4, Status.RIGHT)
Status:children_remove(5, Status.RIGHT)
Status:children_remove(6, Status.RIGHT)

Status:children_add(function(self)
	if not (self._tab.mode.is_select or self._tab.mode.is_unset) then
		return ""
	end
	local label = self._tab.mode.is_select and " SELECT " or " UNSET "
	local style = self:style()
	return ui.Line {
		ui.Span(label):style(style.main),
		" ",
	}
end, 1000, Status.LEFT)

Status:children_add(function(self)
	local length = #self._current.files
	if length == 0 then
		return ui.Span("0 items "):fg("darkgray")
	end
	local cursor = math.min(self._current.cursor + 1, length)
	return ui.Span(string.format("%d / %d ", cursor, length)):fg("darkgray")
end, 3000, Status.RIGHT)

Header:children_add(function(self)
	if not self._tab.pref.show_hidden then
		return ""
	end
	return ui.Span("hidden  "):fg("darkgray")
end, 500, Header.RIGHT)

format_size = function(file)
	local size = file:size()
	if size then
		return (ya.readable_size(size):gsub("([0-9])([A-Za-z])", "%1 %2"))
	end
	local folder = cx.active:history(file.url)
	local count, capped = folder and #folder.files, false
	if not count and has_dir_count then
		count, capped = dir_count:count(file.url, cx.active.pref.show_hidden)
	end
	if not count then
		return ""
	end
	return capped and (count .. "+ items") or (count == 1 and "1 item" or count .. " items")
end

format_mtime = function(raw_mtime)
	local time = math.floor(raw_mtime or 0)
	if time == 0 then
		return ""
	end
	local now = os.time()
	local today = os.date("%Y-%m-%d", now)
	local day = os.date("%Y-%m-%d", time)
	if day == today then
		return os.date("Today %H:%M", time)
	end
	local yesterday = os.date("%Y-%m-%d", now - 86400)
	if day == yesterday then
		return os.date("Yest %H:%M", time)
	end
	if os.date("%Y", time) == os.date("%Y", now) then
		return os.date("%b %d", time)
	end
	return os.date("%b %d %Y", time)
end
