local MAX_COUNT = 1000

local save = ya.sync(function(st, updates)
	st.counts = st.counts or {}
	for key, entry in pairs(updates) do st.counts[key] = entry or nil end
	ui.render()
end)

local function fetch(_, job)
	return ya.co(function()
		local updates = {}
		for _, file in ipairs(job.files) do
			local entries = fs.read_dir(file.url, { limit = MAX_COUNT + 1 })
			local visible = 0
			for _, entry in ipairs(entries or {}) do
				if not (entry.cha and entry.cha.is_hidden) then visible = visible + 1 end
			end
			updates[tostring(file.url)] = entries and { visible, #entries, #entries > MAX_COUNT } or false
			coroutine.yield(file, {})
		end
		if next(updates) then save(updates) end
	end)
end

local function count(st, url, show_hidden)
	local entry = st.counts and st.counts[tostring(url)]
	if not entry then return nil, false end
	local n = show_hidden and entry[2] or entry[1]
	return entry[3] and math.min(n, MAX_COUNT) or n, entry[3]
end

return { fetch = fetch, count = count }
