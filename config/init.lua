-- One merged plugin: gvfs, ucp and no-status setup live in `features`.
require("features"):setup()

-------------------------------------------DISPLAY DISK SPACE
-- Hides the top header panel completely
Header.render = function() return {} end

-------------------------------------------RESTORE TABS
-- Save the open tabs whenever they change and reopen them on the next
-- start, so a tab opened for a plugged USB drive is still there later.
-- Only used when `files` is started without a directory argument.
local state_dir = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/files"
local session_file = state_dir .. "/tabs"
local session_enabled = #rt.args.entries == 0 and not rt.args.chooser_file

-- Remove repeated paths (the same folder opened twice is useless) and
-- report, for every original position, where it ended up.
local function dedupe(paths)
	local seen, unique, map = {}, {}, {}
	for i, path in ipairs(paths) do
		local pos = seen[path]
		if not pos then
			unique[#unique + 1] = path
			pos = #unique
			seen[path] = pos
		end
		map[i] = pos
	end
	return unique, map
end

-- Read the last session right now: the first folder load would otherwise
-- overwrite the file before the restore below gets a chance to run.
local saved_active, saved_paths = 0, {}
if session_enabled then
	local f = io.open(session_file, "r")
	if f then
		local active, paths = 0, {}
		for line in f:lines() do
			local idx = line:match("^active=(%d+)$")
			if idx then
				active = tonumber(idx)
			elseif line ~= "" then
				paths[#paths + 1] = line
			end
		end
		f:close()
		local map
		saved_paths, map = dedupe(paths)
		saved_active = map[active] or 0
	end
end

local function save_session()
	if not session_enabled then
		return
	end
	local active = cx.tabs.idx
	local paths, origins = {}, {}
	for i, tab in ipairs(cx.tabs) do
		local cwd = tostring(tab.current.cwd)
		if cwd:sub(1, 1) == "/" then -- local directories only
			paths[#paths + 1] = cwd
			origins[#origins + 1] = i
		end
	end

	local unique, map = dedupe(paths)
	local active_saved = 0
	for k, tab_idx in ipairs(origins) do
		if tab_idx == active then
			active_saved = map[k]
		end
	end

	local lines = { "active=" .. tostring(active_saved) }
	for _, path in ipairs(unique) do
		lines[#lines + 1] = path
	end

	-- Write to a sibling file first so an interrupted exit never leaves a
	-- truncated session behind.
	local tmp = session_file .. ".tmp"
	local f = io.open(tmp, "w")
	if f then
		local ok = f:write(table.concat(lines, "\n"), "\n")
		f:close()
		if ok then
			os.rename(tmp, session_file)
		else
			os.remove(tmp)
		end
	end
end

-- `load` covers navigating and opening tabs; `tab` covers switching and
-- closing them. (`cd` is already taken by the gvfs plugin.)
if session_enabled then
	ps.sub("load", save_session)
	ps.sub("tab", save_session)
end

local function restore_session()
	local restored, restored_active = 0, 0
	local restored_paths = {}
	for i, path in ipairs(saved_paths) do
		local cha = fs.cha(Url(path))
		if cha and cha.is_dir then
			if restored == 0 then
				ya.emit("cd", { path, raw = true })
			else
				ya.emit("tab_create", { path, raw = true })
			end
			restored = restored + 1
			restored_paths[path] = true
			if i == saved_active then
				restored_active = restored
			end
		end
	end
	if restored > 1 and restored_active > 0 then
		ya.emit("tab_switch", { restored_active - 1 })
	end
	return restored_paths
end

-------------------------------------------AUTO MOUNT USB
-- Mount USB drives with udisks. Drives already plugged in when `files`
-- starts are mounted in the background; drives plugged in later are
-- mounted and opened in a new tab. Nothing else on the system is touched.
if ya.target_os() == "linux" then
	local known -- every block device seen so far, as a set of paths
	local busy = false
	local pending = false
	local starting = true
	local warned = {}

	local function src_set(parts)
		local set = {}
		for _, p in ipairs(parts) do
			set[tostring(p.src)] = true
		end
		return set
	end

	local function has_src(src)
		for _, p in ipairs(fs.partitions()) do
			if tostring(p.src) == src then
				return true
			end
		end
		return false
	end

	-- lsblk info keyed by device path: TYPE, FSTYPE, TRAN, PKNAME and SIZE.
	local function block_info()
		local info = {}
		local out = Command("lsblk"):arg({ "-b", "-p", "-n", "-P", "-o", "NAME,TYPE,FSTYPE,TRAN,PKNAME,SIZE" }):output()
		if not out or not out.status.success then
			return nil
		end
		for line in out.stdout:gmatch("[^\r\n]+") do
			local entry = {}
			for key, value in line:gmatch('(%w+)="(.-)"') do
				entry[key] = value
			end
			if entry.NAME then
				info[entry.NAME] = entry
			end
		end
		return info
	end

	-- True when the device, or the disk it lives on, sits on the USB bus.
	local function is_usb(info, name)
		local seen = {}
		while name and not seen[name] do
			seen[name] = true
			local entry = info[name]
			if not entry then
				return false
			elseif entry.TRAN == "usb" then
				return true
			end
			local parent = entry.PKNAME
			if parent and parent ~= "" then
				name = parent:sub(1, 1) == "/" and parent or ("/dev/" .. parent)
			else
				name = nil
			end
		end
		return false
	end

	-- Only entries that carry a filesystem: a whole disk with just a
	-- partition table is skipped, its partitions show up in the list too.
	-- Tiny helper partitions (UEFI boot entries and the like) are ignored.
	local min_size = 16 * 1024 * 1024
	local function mountable(info, name)
		local entry = info and info[name]
		if not entry then
			return false
		end
		local size = tonumber(entry.SIZE) or 0
		return size >= min_size and (entry.TYPE == "part" or (entry.TYPE == "disk" and entry.FSTYPE ~= ""))
	end

	-- Mount one device with udisks, returning its mount point or nil.
	local function mount(src)
		local out, err
		for attempt = 1, 2 do
			out, err = Command("udisksctl"):arg({ "mount", "-b", src, "--no-user-interaction" }):output()
			if out and out.status.success then
				break
			elseif attempt == 1 then
				ya.sleep(1) -- the device may still be settling
			end
		end

		if not out or not out.status.success then
			local msg = ((out and out.stderr) or tostring(err) or ""):gsub("%s+", " ")
			if has_src(src) and not warned[src] then
				warned[src] = true
				ya.notify {
					title = "USB",
					content = ("could not mount %s: %s"):format(src, msg),
					timeout = 5,
					level = "warn",
				}
			end
			return nil
		end

		-- The mount point can take a moment to show up in the partition list.
		for _ = 1, 5 do
			for _, p in ipairs(fs.partitions()) do
				if tostring(p.src) == src and p.dist then
					return tostring(p.dist)
				end
			end
			ya.sleep(0.2)
		end

		local dist = out.stdout:match("at (.+)")
		return dist and dist:gsub("%s+$", ""):gsub("%.$", "") or nil
	end

	-- A new USB device appeared: mount every new USB partition, and open the
	-- first successful mount in a new tab, leaving the current one untouched
	-- (like Thunar). Non-USB devices are never mounted.
	local function automount()
		local parts = fs.partitions()
		local current = src_set(parts)
		if not known then
			known = current
			return
		end

		local candidates = {}
		for _, p in ipairs(parts) do
			local src = tostring(p.src)
			if not known[src] and not p.dist then
				candidates[#candidates + 1] = src
			end
		end
		if #candidates == 0 then
			known = current
			return
		end

		local info = block_info()
		if not info then
			-- Keep `known` unchanged so the devices are retried on the next
			-- mount event instead of being silently forgotten.
			return
		end
		known = current

		local opened = false
		for _, src in ipairs(candidates) do
			if is_usb(info, src) and mountable(info, src) then
				local dist = mount(src)
				if dist and not opened then
					opened = true
					ya.emit("tab_create", { dist, raw = true })
				end
			end
		end
	end

	local function drain_automount()
		repeat
			pending = false
			local ok, err = pcall(automount)
			if not ok then
				ya.dbg("usb automount: " .. tostring(err))
			end
		until not pending
	end

	local function schedule_automount()
		if busy then
			pending = true
			return
		end
		busy = true
		ya.async(function()
			drain_automount()
			busy = false
		end)
	end

	ya.async(function()
		local ok, err = pcall(function()
			-- Remember what is attached now, so only newly plugged devices
			-- trigger the tab below.
			local parts = fs.partitions()
			known = src_set(parts)

			-- Mount USB drives that were already plugged in at startup.
			local info = block_info()
			if info then
				for _, p in ipairs(parts) do
					local src = tostring(p.src)
					if not p.dist and is_usb(info, src) and mountable(info, src) then
						mount(src)
					end
				end
			end

			-- Restore the tabs last, so a saved USB tab finds its mount point.
			local restored = session_enabled and restore_session() or {}

			-- A USB drive plugged in while files was closed is now mounted but
			-- has no tab yet: open one for it, like a fresh plug would.
			if info and session_enabled then
				local launch_cwd = os.getenv("PWD")
				for _, p in ipairs(fs.partitions()) do
					local src = tostring(p.src)
					local dist = p.dist and tostring(p.dist)
					if dist and dist ~= launch_cwd and is_usb(info, src) and mountable(info, src) and not restored[dist] then
						ya.emit("tab_create", { dist, raw = true })
						break
					end
				end
			end
		end)
		if not ok then
			ya.dbg("usb startup: " .. tostring(err))
		end
		starting = false
		if pending then
			schedule_automount()
		end
	end)

	-- Replay mount events that arrive during startup or while an earlier
	-- automount run is still busy, so a quick plug/unplug is never missed.
	ps.sub("mount", function()
		if starting then
			pending = true
		else
			schedule_automount()
		end
	end)
else
	if session_enabled then
		ya.async(restore_session)
	end
end
