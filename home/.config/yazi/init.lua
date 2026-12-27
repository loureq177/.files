-- Reuse Yazi's built-in size and mtime linemodes without duplicating their formatting.
function Linemode:size_and_mtime()
	local size = self:size()
	local mtime = self:mtime()
	if size == "" then
		return mtime
	elseif mtime == "" then
		return size
	end
	return string.format("%s  %s", size, mtime)
end
