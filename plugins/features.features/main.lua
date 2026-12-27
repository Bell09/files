--- @since 26.5.6
-- features.main -- the bundled feature set, merged into one module.
--
-- file-actions, gvfs, mount, no-status, ouch, thumbnail and ucp all live
-- here as private submodules (each wrapped in its own closure), so their
-- top-level names never leak into the global namespace.
--
-- Dispatch: `plugin features -- <feature> ...` selects a submodule.
--   features -- ouch            compress (entry)
--   features -- ouch peek       archive preview (also the previewer)
--   features -- ucp copy|paste  clipboard (entry sees the action)
--   features -- mount           disk mount menu (entry)
--   features -- gvfs <action>   gvfs actions, e.g. select-then-mount
-- `require("features"):setup()` initialises gvfs, ucp and no-status.

local mods = {}

-- ============================================================================
-- file-actions (file-actions.features/main.lua)
-- ============================================================================
mods["file-actions"] = (function()
	local Popup = {
		Key = {
			cands = {
				{ on = "j", desc = "下一项" },
				{ on = "<Down>", desc = "下一项" },
				{ on = "k", desc = "上一项" },
				{ on = "<Up>", desc = "上一项" },
				{ on = "G", desc = "最后一项" },
				{ on = "g", desc = "第一项" },
				{ on = "<Esc>", desc = "取消" },
				{ on = "<Enter>", desc = "确认" },
			},
			key_to_action = {
				[1] = "next", -- on = "j"
				[2] = "next", -- on = "<Down>"
				[3] = "prev", -- on = "k"
				[4] = "prev", -- on = "<up>"
				[5] = "last", -- on = "G"
				[6] = "first", -- on = "gg"
				[7] = "cancel", -- on = "<Esc>"
				[8] = "confirm", -- on = "<Enter>"
			},
		},
	}

	Popup.Menu = {
		_id = "file-actions",
	}

	function Popup.Menu:new(area)
		--- 界面入口
		--- upstream compatibility note
		self._area = Popup.center_layout(area, self._popup_height)
		return self
	end

	function Popup.Menu:reflow()
		--- upstream compatibility note
		return { self }
	end

	function Popup.Menu:redraw()
		--- upstream compatibility note
		return self.render(self._area, self._popup_items, self._popup_cursor)
	end

	function Popup.Menu:init(item_list, around, onConfirm, onCancel)
		--- 初始化对象
		local newObj = {
			-- 设定滚动偏移量，即光标上下的保留行数
			scroll_offset = 3,
			-- 显示窗口最大项目数
			window_size = 10,
			-- 环绕模式
			around = around or false,
			-- 菜单的项目
			item_list = item_list,
			-- 确认的时候执行这个
			onConfirm = onConfirm or function(cursor)
				return cursor
			end,
			-- 取消的时候执行这个
			onCancel = onCancel or function()
				return
			end,
		}
		self.__index = self
		return setmetatable(newObj, self)
	end

	local miscellaneous = ya.sync(function()
		--- 杂项
		local result = {}
		-- 光标下的文件
		result.cursor_files = {}
		local hovered = cx.active.current.hovered
		-- 空文件夹时 没有光标下的文件
		if hovered and not hovered.url.is_archive then
			table.insert(result.cursor_files, tostring(cx.active.current.hovered.url))
		end

		-- 已选择的文件
		result.selected_files = {}
		for _, url in pairs(cx.active.selected) do
			if not url.is_archive then
				table.insert(result.selected_files, tostring(url))
			end
		end
		-- 动作脚本路径
		result.actions_path = string.format("%s/.config/files/plugins/features.features/actions", os.getenv("HOME"))
		return result
	end)

	function Popup.center_layout(area, height)
		-- 返回在 parent 区域居中的 rect
		-- height 窗口区域高度
		local r = rt.mgr.ratio
		--luacheck: ignore parent_layout preview_layout
		local parent_layout, current_layout, preview_layout = table.unpack(ui
			.Layout()
			-- 配置文件定义的布局
			:direction(ui.Layout.HORIZONTAL)
			:constraints({
				ui.Constraint.Ratio(r.parent, r.all),
				ui.Constraint.Ratio(r.current, r.all),
				ui.Constraint.Ratio(r.preview, r.all),
			})
			:split(area))
		--luacheck: ignore left_margin right_margin
		local left_margin, centered_content_layout, right_margin = table.unpack(ui
			.Layout()
			-- 左中右
			:direction(ui.Layout.HORIZONTAL)
			:constraints({
				ui.Constraint.Ratio(1, 6),
				ui.Constraint.Ratio(4, 6),
				ui.Constraint.Ratio(1, 6),
			})
			:split(current_layout))

		--luacheck: ignore top_margin bottom_margin
		local top_margin, centered_ontent = table.unpack(ui
			.Layout()
			-- 上中没下
			:direction(ui.Layout.VERTICAL)
			:constraints({
				ui.Constraint.Length(1),
				ui.Constraint.Length(height + 2), -- 窗口高度加上Padding
			})
			:split(centered_content_layout))

		return centered_ontent
	end

	function Popup.Menu.render(area, items, cursor)
		-- area : rect
		-- items : 菜单项目
		-- cursor : 窗口中光标的位置
		local list_items = {}
		for i, item in ipairs(items) do
			list_items[#list_items + 1] = ui.Line(item):style(i == cursor and th.indicator.current or nil)
		end
		return {
			-- 清理区域
			ui.Clear(area),
			-- 边框
			ui.Border(ui.Edge.ALL):area(area):type(ui.Border.ROUNDED):style(th.mgr.border_style),
			-- 列表
			ui.List(list_items):area(area:pad(ui.Pad.xy(1, 1))),
		}
	end

	Popup.Menu.draw_popup = ya.sync(function(_, display, height, items, cursor)
		-- 绘制窗口
		-- display : 绘制窗口吗？
		-- height : 窗口高度
		-- items : 菜单项目
		-- cursor : 窗口中光标的位置

		Popup.Menu._popup_height = display and height or nil
		Popup.Menu._popup_items = display and items or nil
		Popup.Menu._popup_cursor = display and cursor or nil

		if display then
			Popup.Menu._modal_children = Popup.Menu._modal_children or Modal:children_add(Popup.Menu, 10)
		else
			Modal:children_remove(Popup.Menu._modal_children)
			Popup.Menu._modal_children = nil
		end
		ui.render()
	end)

	function Popup.Menu:show()
		-- 显示范围 开始
		local window_start = 1
		-- 窗口高度
		local window_height = math.min(self.window_size, #self.item_list)
		-- 显示范围 结束 项目少就不用那么大窗口
		local window_end = window_height
		-- 光标在窗口内的位置
		local window_cursor = 1
		-- 光标实际位置
		local cursor = 1
		while true do
			-- 绘制窗口
			Popup.Menu.draw_popup(
				true,
				window_height,
				{ table.unpack(self.item_list, window_start, window_end) },
				window_cursor
			)

			-- 获取输入
			local key = ya.which({ cands = Popup.Key.cands, silent = true })
			local key_action = Popup.Key.key_to_action[key]

			::handle_key_action::
			-- 根据键入的动作调整光标位置或窗口显示范围
			if key_action == "next" then
				-- 在边界之前光标可以向下
				-- 或者滑窗到底了也允许光标向下
				if window_cursor < (window_height - self.scroll_offset) or window_end == #self.item_list then
					-- 环绕模式
					if self.around and window_cursor == window_height then
						key_action = "first" -- 跳转到顶部
						goto handle_key_action
					else
						-- 保证不出边界
						window_cursor = math.min(window_cursor + 1, window_height)
						cursor = math.min(cursor + 1, #self.item_list)
					end
				-- 到达边界则滚动内容 (调整滑窗)
				-- 滚到底会移动光标不用担心窗口继续滑动
				elseif window_cursor == (window_height - self.scroll_offset) then
					window_start = window_start + 1
					window_end = window_end + 1
					cursor = cursor + 1
				end
			-- 在边界之前光标可以向上
			-- 或者滑窗到顶了也允许光标向上
			elseif key_action == "prev" then
				if window_cursor > (1 + self.scroll_offset) or window_start == 1 then
					-- 环绕模式
					if self.around and window_cursor == 1 then
						key_action = "last" -- 跳转到底部
						goto handle_key_action
					else
						-- 保证不出边界
						window_cursor = math.max(window_cursor - 1, 1)
						cursor = math.max(cursor - 1, 1)
					end
				-- 到达边界则滚动内容 (调整滑窗)
				-- 滚到底会移动光标不用担心窗口继续滑动
				elseif window_cursor == (1 + self.scroll_offset) then
					window_start = window_start - 1
					window_end = window_end - 1
					cursor = cursor - 1
				end
			elseif key_action == "last" then -- 跳转到底部
				window_cursor = window_height
				window_start = #self.item_list - window_height + 1
				window_end = #self.item_list
				cursor = #self.item_list
			elseif key_action == "first" then -- 跳转到顶部
				window_cursor = 1
				window_start = 1
				window_end = window_height
				cursor = 1
			elseif key_action == "confirm" then -- 确认
				-- 恢复界面
				Popup.Menu.draw_popup(false)
				self.onConfirm(cursor)
				break
			elseif key_action == "cancel" or key_action == nil then -- 取消或未定义的输入
				-- 恢复界面
				Popup.Menu.draw_popup(false)
				self.onCancel()
				break
			end
		end
	end

	local entry = function(_, job)
		-- 插件参数
		local flags = { around = false, debug = false }
		for k, v in pairs(job.args) do
			flags[k] = v
		end

		local sync_state = miscellaneous()
		-- 没选择文件 光标下也没文件
		if #sync_state.cursor_files == 0 and #sync_state.selected_files == 0 then
			return
		end

		-- 没选择文件 使用光标下的文件
		if #sync_state.selected_files == 0 then
			sync_state.selected_files = sync_state.cursor_files
		end

		-- 获取文件 MIME
		local selected_mimetype_set = {}
		-- stylua: ignore
		local file_child, file_err = Command("file")
			:arg({ "-bL", "--mime-type" })
			:arg(sync_state.selected_files)
			:stdout(Command.PIPED)
			:spawn()

		if flags.debug and file_err then
			ya.err("file_err:" .. tostring(file_err))
		end

		while true do
			local line, event = file_child:read_line()
			if event == 0 then
				local mimetype = string.gsub(line, "%s$", "")
				selected_mimetype_set[mimetype] = true
			elseif event == 2 then
				break
			end
		end


		-- 获取动作列表
		-- stylua: ignore
		local action_child, action_err = Command("sh")
			:cwd(ya.quote(sync_state.actions_path))
			:arg({"-c","ls -d */" })
			:stdout(Command.PIPED)
			:spawn()

		if flags.debug and action_err then
			ya.err("action_err:" .. tostring(action_err))
		end

		local action_paths = {}
		local action_names = {}
		while true do
			local line, event = action_child:read_line()
			if event == 0 then
				local action_path = string.gsub(line, "/%s$", "")
				-- 加载动作脚本配置信息
				local action_config = dofile(string.format("%s/%s/info.lua", sync_state.actions_path, action_path))
				-- 单一文件
				if action_config.single_or_multi == "single" and #sync_state.selected_files ~= 1 then
					goto continue_get_action
				end
				-- 多个文件
				if action_config.single_or_multi == "multi" and #sync_state.selected_files == 1 then
					goto continue_get_action
				end
				-- 检查不允许的MIME类型
				if action_config.disableMimes ~= nil then
					for _, mimetype in pairs(action_config.disableMimes) do
						if selected_mimetype_set[mimetype] then
							-- 直接跳过
							goto continue_get_action
						end
					end
				end
				-- 检查允许的MIME类型列表 有并且不是空的
				if action_config.enableMimes ~= nil and #action_config.enableMimes ~= 0 then
					-- 将允许表转换为集合便于快速查找
					local enableMimes_set = {}
					for _, mimetype in pairs(action_config.enableMimes) do
						enableMimes_set[mimetype] = true
					end
					for selected_mimetype in pairs(selected_mimetype_set) do
						-- 文件MIME在允许范围外
						if not enableMimes_set[selected_mimetype] then
							goto continue_get_action
						end
					end
				end
				-- 没有允许表或所选文件都在允许范围内 直接添加
				table.insert(action_names, action_config.name)
				table.insert(action_paths, action_path)
			elseif event == 2 then
				break
			end
			::continue_get_action::
		end

		-- 动作列表是空的
		if #action_paths == 0 then
			ya.notify({
				title = "Action Script Not Found ",
				content = "No action script available for this file type.",
				timeout = 6.0,
				level = "warn",
			})
			return
		end

		local onConfirm = function(cursor)
			local mod = dofile(string.format("%s/%s/init.lua", sync_state.actions_path, action_paths[cursor]))
			mod:init({
				-- 脚本工作目录
				workpath = sync_state.actions_path .. "/" .. action_paths[cursor],
				-- 所选文件
				selected = sync_state.selected_files,
				-- 插件的参数
				flags = flags,
			})
		end

		local menu = Popup.Menu:init(action_names, flags.around, onConfirm)
		menu:show()
	end

	return { entry = entry }
end)()

-- ============================================================================
-- gvfs (gvfs.features/main.lua)
-- ============================================================================
mods["gvfs"] = (function()
	--- @since 25.5.31

	local M = {}
	local SHELL = os.getenv("SHELL") or ""
	local HOME = os.getenv("HOME") or ""
	local PLUGIN_NAME = "gvfs"

	local USER_ID = ya.uid()
	local USER_NAME = tostring(ya.user_name(USER_ID))
	local XDG_RUNTIME_DIR = os.getenv("XDG_RUNTIME_DIR") or ("/run/user/" .. USER_ID)

	local GVFS_ROOT_MOUNTPOINT = XDG_RUNTIME_DIR and (XDG_RUNTIME_DIR .. "/gvfs") or (HOME .. "/.gvfs")
	local GVFS_ROOT_MOUNTPOINT_FILE = "/run/media/" .. USER_NAME
	local SECRET_TOOL = "secret-tool"
	local GPG_TOOL = "gpg"
	local PASS_TOOL = "pass"
	local SECRET_VAULT_VERSION = "1"
	local path_separator = package.config:sub(1, 1)

	---@enum NOTIFY_MSG
	local NOTIFY_MSG = {
		CANT_CREATE_SAVE_FOLDER = "Can't create save folder: %s",
		CANT_SAVE_DEVICES = "Can't write to save file: %s",
		CMD_NOT_FOUND = 'Command "%s" not found. Make sure it is installed.',
		MOUNT_SUCCESS = 'Mounted: "%s"',
		MOUNT_ERROR = "Mount error: %s",
		CANT_REMOUNT_DEVICE = "This device can't be remounted or already mounted: %s",
		CANT_AUTOMOUNT = "This device can't be automounted: %s",
		UNMOUNT_ERROR = "Unmount error: %s",
		READING_GVFS_MOUNTED_FOLDER_ERROR = "Reading gvfs mounted folder error: %s",
		UNMOUNT_SUCCESS = 'Unmounted: "%s"',
		EJECT_SUCCESS = 'Ejected "%s", it can safely be removed',
		LIST_DEVICES_EMPTY = "No device or URI found.",
		REMOVED_MOUNT_URI = "Device or URI removed: %s",
		ADDED_MOUNT_URI = "Device or URI added: %s",
		UPDATED_MOUNT_URI = "Device or URI updated: %s",
		DEVICE_IS_DISCONNECTED = "Device or URI is disconnected",
		CANT_ACCESS_PREV_CWD = "Device or URI is disconnected or Previous directory is removed",
		URI_CANT_BE_EMPTY = "URI can't be empty",
		URI_IS_INVALID = "URI is invalid",
		UNSUPPORTED_SCHEME = "Unsupported scheme %s",
		UNSUPPORTED_MANUALLY_MOUNT_SCHEME = "%s scheme is mounted automatically via GNOME Online Accounts (GOA)",
		DISPLAY_NAME_CANT_BE_EMPTY = "Display name can't be empty",
		MOUNT_ERROR_PASSWORD = 'Failed to mount "%s", please check your password',
		MOUNT_ERROR_USERNAME = 'Failed to mount "%s", please check your username',
		HEADLESS_DETECTED = "GVFS plugin can only run on DBUS session. Check github HEADLESS_WORKAROUND.md to enable DBUS session",
		LIST_MOUNTS_EMPTY = "List mounts URI is empty",
		RETRIVE_PASSWORD_SUCCESS = "Retrieved password from secret vault",
		SAVE_PASSWORD_SUCCESS = "Saved password to secret vault",
		SAVE_PASSWORD_FAILED = "Save password failed: %s",
		SECRET_VAULT_LOCKED = "Secret vault is locked%s",
		PASS_INIT_GPG_ID = 'Please run "pass init <KEY_ID>" to initialize your GPG key first. \nCheck SECURE_SAVED_PASSWORD.md for the fix',
		MISSING_PUBLIC_KEY_GPG_KEY = "GPG key is missing public key\nCheck SECURE_SAVED_PASSWORD.md for the fix",
		AUTOMOUNT_WHEN_CD_STATE = "%s automount when cd for: %s",
	}

	---@enum PASSWORD_VAULT
	local PASSWORD_VAULT = {
		KEYRING = "keyring",
		PASS = "pass",
	}

	---@enum DEVICE_CONNECT_STATUS
	local DEVICE_CONNECT_STATUS = {
		MOUNTED = 1,
		NOT_MOUNTED = 2,
	}

	---@enum SCHEME
	local SCHEME = {
		MTP = "mtp",
		SMB = "smb",
		SFTP = "sftp",
		SSH = "ssh", -- Alias for sftp
		NFS = "nfs",
		GPHOTO2 = "gphoto2",
		FTP = "ftp",
		FTPS = "ftps",
		FTPIS = "ftpis",
		GOOGLE_DRIVE = "google-drive",
		ONE_DRIVE = "onedrive",
		DNS_SD = "dns-sd",
		DAV = "dav",
		DAVS = "davs",
		DAVSD = "dav+sd",
		DAVSSD = "davs+sd",
		AFP = "afp",
		AFC = "afc",
		FILE = "file",
	}

	---@enum STATE_KEY
	local STATE_KEY = {
		PREV_CWD = "PREV_CWD",
		WHICH_KEYS = "WHICH_KEYS",
		CMD_FOUND = "CMD_FOUND",
		DBUS_SESSION = "DBUS_SESSION",
		ROOT_MOUNTPOINT = "ROOT_MOUNTPOINT",
		SAVE_PATH = "SAVE_PATH",
		SAVE_PATH_AUTOMOUNTS = "SAVE_PATH_AUTOMOUNTS",
		MOUNTS = "MOUNTS",
		AUTOMOUNTS = "AUTOMOUNTS",
		SAVE_PASSWORD_AUTOCONFIRM = "SAVE_PASSWORD_AUTOCONFIRM",
		PASSWORD_VAULT = "PASSWORD_VAULT",
		KEY_GRIP = "KEY_GRIP",
		INPUT_POSITION = "INPUT_POSITION",
		TASKS_LOAD_GDRIVE_FOLDER = "TASKS_LOAD_GDRIVE_FOLDER",
		TASKS_LOAD_GDRIVE_FOLDER_RUNNING = "TASKS_LOAD_GDRIVE_FOLDER_RUNNING",
		BLACKLIST_DEVICES = "BLACKLIST_DEVICES",
		CACHED_LOCAL_PATH_DEVICE = "CACHED_LOCAL_PATH_DEVICE",
		AUTO_MOUNT_STARTED = "AUTO_MOUNT_STARTED",
	}

	---@enum ACTION
	local ACTION = {
		SELECT_THEN_MOUNT = "select-then-mount",
		JUMP_TO_DEVICE = "jump-to-device",
		JUMP_BACK_PREV_CWD = "jump-back-prev-cwd",
		SELECT_THEN_UNMOUNT = "select-then-unmount",
		REMOUNT_KEEP_CWD_UNCHANGED = "remount-current-cwd-device",
		ADD_MOUNT = "add-mount",
		EDIT_MOUNT = "edit-mount",
		REMOVE_MOUNT = "remove-mount",
		LOAD_GDRIVE_FOLDER = "load-gdrive-folder",
		CACHE_LOCAL_PATH_DEVICE = "cache-local-path-device",
		AUTOMOUNT_WHEN_CD = "automount-when-cd",
		MOUNT_THEN_JUMP_SUBFOLDER = "mount-then-jump-subfolder",
	}

	---@class (exact) GdriveMountedFolderAttribute
	---@field display_name string
	---@field is_symlink "FALSE" | "TRUE"
	---@field name string
	---@field type string
	---@field size number
	---@field modified number
	---@field created number
	---@field access number
	---@field can_read boolean
	---@field can_write boolean
	---@field can_execute boolean
	---@field can_delete boolean
	---@field can_trash boolean
	---@field can_rename boolean

	---@class (exact) ChildrenFolderGioInfo
	---@field display_name string
	---@field uri string
	---@field unix_mount string
	---@field name string
	---@field type string
	---@field local_path string
	---@field attributes GdriveMountedFolderAttribute

	---@class (exact) Device
	---@field name string
	---@field class string?
	---@field mounts Mount[]
	---@field scheme SCHEME
	---@field bus integer?
	---@field device integer?
	---@field uuid string?
	---@field encrypted_uuid string?
	---@field service_domain string?
	---@field ["unix-device"] string?
	---@field owner string?
	---@field activation_root string?
	---@field uri string
	---@field is_manually_added boolean?
	---@field can_mount "1"|"0"|nil
	---@field can_unmount "1"|"0"
	---@field can_eject "1"|"0"
	---@field should_automount "1"|"0"
	---@field remote_path string?

	---@class (exact) Mount
	---@field name string
	---@field class string?
	---@field uri string
	---@field scheme SCHEME
	---@field bus integer?
	---@field device integer?
	---@field uuid string?
	---@field ["unix-device"] string?
	---@field owner string?
	---@field default_location string?
	---@field can_unmount "1"|"0"|nil
	---@field can_eject "1"|"0"|nil
	---@field is_shadowed "1"|"0"|nil

	-- Encode binary string to hex (e.g., "\xED" => "\\xED")
	local function hex_encode(s)
		return (s:gsub(".", function(c)
			return string.format("\\x%02X", c:byte())
		end))
	end

	-- Decode hex-encoded string (e.g., "\\xED" => "\xED")
	local function hex_decode(s)
		return (s:gsub("\\x(%x%x)", function(hex)
			return string.char(tonumber(hex, 16))
		end))
	end

	local function hex_encode_table(t)
		local out = {}
		for k, v in pairs(t) do
			local new_k = type(k) == "string" and hex_encode(k) or k
			local new_v
			if type(v) == "table" then
				new_v = hex_encode_table(v)
			elseif type(v) == "string" then
				new_v = hex_encode(v)
			else
				new_v = v
			end
			out[new_k] = new_v
		end
		return out
	end

	local function hex_decode_table(t)
		local out = {}
		for k, v in pairs(t) do
			local new_k = type(k) == "string" and hex_decode(k) or k
			local new_v
			if type(v) == "table" then
				new_v = hex_decode_table(v)
			elseif type(v) == "string" then
				new_v = hex_decode(v)
			else
				new_v = v
			end
			out[new_k] = new_v
		end
		return out
	end

	local _state = {}
	local set_state_table = ya.sync(function(_, table, key, value)
		if type(table) == "string" and type(key) == "string" then
			if not _state[table] then
				_state[table] = {}
			end
			_state[table][key] = value
		end
	end)
	local set_state = ya.sync(function(_, key, value)
		_state[key] = value
	end)

	local get_state = ya.sync(function(_, key)
		return _state[key]
	end)

	local enqueue_task = ya.sync(function(_, task_name, task_data)
		if not _state[task_name] or type(_state[task_name]) ~= "table" then
			_state[task_name] = {}
		end
		for _, _task_data in ipairs(_state[task_name]) do
			if _task_data.folder_to_load == task_data.folder_to_load then
				return
			end
		end
		table.insert(_state[task_name], task_data)
	end)

	local dequeue_task = ya.sync(function(_, task_name)
		if not _state[task_name] or type(_state[task_name]) ~= "table" then
			return {}
		end
		return table.remove(_state[task_name])
	end)

	---@param is_password boolean?
	local function show_input(title, is_password, value)
		local input_value, input_pw_event = ya.input({
			title = title,
			value = value or "",
			obscure = is_password or false,
			pos = get_state(STATE_KEY.INPUT_POSITION),
			-- TODO: compatibility shim
			position = get_state(STATE_KEY.INPUT_POSITION),
		})
		if input_pw_event ~= 1 then
			return nil, nil
		end
		return input_value, input_pw_event
	end

	local function error(s, ...)
		ya.notify({ title = PLUGIN_NAME, content = string.format(s, ...), timeout = 3, level = "error" })
	end

	local function info(s, ...)
		ya.notify({ title = PLUGIN_NAME, content = string.format(s, ...), timeout = 3, level = "info" })
	end

	---run any command
	---@param cmd string
	---@param args string[]
	---@param _stdin? Stdio|nil
	---@return Error|nil, Output|nil
	local function run_command(cmd, args, _stdin)
		local stdin = _stdin or Command.INHERIT
		local child, cmd_err = Command(cmd)
			:arg(args)
			:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
			:stdin(stdin)
			:stdout(Command.PIPED)
			:stderr(Command.PIPED)
			:spawn()

		if not child then
			error("Failed to start `%s` with error: `%s`", cmd, cmd_err)
			return cmd_err, nil
		end

		local output, out_err = child:wait_with_output()
		if not output then
			error("Cannot read `%s` output, error: `%s`", cmd, out_err)
			return out_err, nil
		else
			return nil, output
		end
	end

	local function is_in_dbus_session()
		local dbus_session = get_state(STATE_KEY.DBUS_SESSION)
		if dbus_session == nil then
			local cha, _ = fs.cha(Url(XDG_RUNTIME_DIR))
			dbus_session = cha and true or false
			set_state(STATE_KEY.DBUS_SESSION, dbus_session)
		end
		return dbus_session
	end

	local function is_cmd_exist(cmd)
		local cmd_found = get_state(STATE_KEY.CMD_FOUND .. cmd)
		if cmd_found == nil then
			local _, output = run_command("which", { cmd })
			cmd_found = output and output.status and output.status.success
			set_state(STATE_KEY.CMD_FOUND .. cmd, cmd_found)
		end
		return cmd_found
	end

	local function pathJoin(...)
		-- Detect OS path separator ('\' for Windows, '/' for Unix)
		local separator = package.config:sub(1, 1)
		local parts = { ... }
		local filteredParts = {}
		-- Remove empty strings or nil values
		for _, part in ipairs(parts) do
			if part and part ~= "" then
				table.insert(filteredParts, part)
			end
		end
		-- Join the remaining parts with the separator
		local path = table.concat(filteredParts, separator)
		-- Normalize any double separators (e.g., "folder//file" → "folder/file")
		path = path:gsub(separator .. "+", separator)

		return path
	end

	local function is_folder_exist(path)
		local err, output = run_command("[", { "-d", path, "]" })
		return output and output.status and output.status.success
	end

	local function tbl_remove_empty(tbl)
		local cleaned = {}
		for _, v in pairs(tbl) do
			if v ~= nil and v ~= "" then
				table.insert(cleaned, v)
			end
		end
		return cleaned
	end

	local current_dir = ya.sync(function()
		return tostring(cx.active.current.cwd.path or cx.active.current.cwd)
	end)

	---@enum PUBSUB_KIND
	local PUBSUB_KIND = {
		cd = "cd",
		hover = "hover",
		mounts_changed = PLUGIN_NAME .. "-" .. "mounts-changed",
		automounts_changed = PLUGIN_NAME .. "-" .. "automounts-changed",
		unmounted = PLUGIN_NAME .. "-" .. "unmounted",
	}

	--- broadcast through pub sub to other instances
	---@param _ table state
	---@param pubsub_kind PUBSUB_KIND
	---@param data any
	---@param to number default = 0 to all instances
	local broadcast = ya.sync(function(_, pubsub_kind, data, to)
		ps.pub_to(to or 0, pubsub_kind, data)
	end)

	local is_dir = function(dir_path)
		local cha, err = fs.cha(Url(dir_path))
		return not err and cha and cha.is_dir
	end

	---split string by char
	---@param s string
	---@return string[]
	local function string_to_array(s)
		local array = {}
		for i = 1, #s do
			table.insert(array, s:sub(i, i))
		end
		return array
	end

	local function is_literal_string(str)
		return str and str:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
	end

	local function tbl_deep_clone(original)
		if type(original) ~= "table" then
			return original
		end

		local copy = {}
		for key, value in pairs(original) do
			copy[tbl_deep_clone(key)] = tbl_deep_clone(value)
		end

		return copy
	end

	local function path_quote(path)
		if not path or path == "" then
			return path
		end
		local result = "'" .. string.gsub(tostring(path), "'", "'\\''") .. "'"
		return result
	end

	local get_hovered_path = ya.sync(function()
		local h = cx.active.current.hovered.path or cx.active.current.hovered
		if h then
			return tostring(h.url)
		end
	end)

	local function is_secret_vault_available_keyring(unlock_vault_dialog)
		local res, err = Command(SECRET_TOOL)
			:arg({
				"search",
				PLUGIN_NAME,
				SECRET_VAULT_VERSION,
				unlock_vault_dialog and "--unlock" or nil,
			})
			:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
			:stderr(Command.PIPED)
			:stdout(Command.PIPED)
			:output()

		if err or (res and res.stderr and res.stderr:match("^secret%-tool")) then
			return false
		end
		return true
	end

	local function build_secret_vault_entry_gpg(protocol, user, domain, prefix, port, service_domain)
		protocol = protocol and ("/" .. protocol) or ""
		user = user and ("/" .. user) or ""
		domain = domain and ("/" .. domain) or ""
		prefix = prefix and ("/" .. prefix) or ""
		port = port and ("/" .. port) or ""
		service_domain = service_domain and ("/" .. service_domain) or ""
		return PLUGIN_NAME .. "/" .. SECRET_VAULT_VERSION .. protocol .. user .. domain .. port .. prefix .. service_domain
	end

	local function is_secret_vault_available_gpg(unlock_vault_dialog, is_second_run)
		local test_vault_entry = build_secret_vault_entry_gpg("test")
		local res, err = Command(SHELL)
			:arg({
				"-c",
				"gpg-connect-agent 'keyinfo " .. get_state(STATE_KEY.KEY_GRIP) .. "' /bye",
			})
			:stderr(Command.PIPED)
			:stdout(Command.PIPED)
			:output()

		if res then
			-- Case unlocked
			if res.stdout:match(".* KEYINFO [^ ]+ .+ .+ .+ 1 ") or res.stdout:match(".* KEYINFO [^ ]+ .+ .+ .+ .+ C ") then
				return true
			elseif unlock_vault_dialog and res.stdout:match(".* KEYINFO [^ ]+ .+ .+ .+ - ") then
				-- Display gpg unlock TUI window
				-- TODO: compatibility shim
				local permit = (ui.hide or ya.hide)()
				-- Wrap in shell to capture exit code
				local full_cmd = string.format("bash -c '%s; echo __EXIT__$?__'", "pass " .. test_vault_entry .. " 2>&1")
				local handle = io.popen(full_cmd)
				local output = handle:read("*a")
				handle:close()

				-- Extract exit code
				local exit_code = tonumber(output:match("__EXIT__(%d+)__"))
				output = output:gsub("__EXIT__%d+__", ""):gsub("%s+$", "") -- clean output
				permit:drop()
				if output:match("Error: .* is not in the password store") then
					res, err = Command(SHELL)
						:arg({
							"-c",
							("printf '%s\n%s\n' " .. path_quote("test") .. " " .. path_quote("test") .. " | ")
								.. PASS_TOOL
								.. " insert "
								.. " -f "
								.. path_quote(test_vault_entry),
						})
						:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
						:stderr(Command.PIPED)
						:stdout(Command.PIPED)
						:output()
					if res and res.stderr:match("Error: You must run:") and res.stderr:match("pass init your%-gpg%-id") then
						error(NOTIFY_MSG.PASS_INIT_GPG_ID)
						return false
					end
					if
						res
						and res.stderr:match("encryption failed: No public key")
						and res.stderr:match("Password encryption aborted")
					then
						error(NOTIFY_MSG.MISSING_PUBLIC_KEY_GPG_KEY)
						return false
					end

					if is_second_run or err or (res and res.status and not res.status.success) then
						return false
					end
					return is_secret_vault_available_gpg(unlock_vault_dialog, true)
				end
				return exit_code == 0
			end
		end
		return false
	end

	local function is_secret_vault_available(unlock_vault_dialog)
		if get_state(STATE_KEY.PASSWORD_VAULT) == PASSWORD_VAULT.KEYRING then
			return is_secret_vault_available_keyring(unlock_vault_dialog)
		elseif get_state(STATE_KEY.PASSWORD_VAULT) == PASSWORD_VAULT.PASS then
			return is_secret_vault_available_gpg(unlock_vault_dialog)
		end
		return nil
	end

	local function save_password_keyring(password, protocol, user, domain, prefix, port, service_domain)
		if not user or not password or not protocol or not domain then
			return false
		end

		local res, err = Command(SHELL)
			:arg({
				"-c",
				("printf %s " .. path_quote(password) .. " | ")
					.. SECRET_TOOL
					.. " store "
					.. " --label "
					.. path_quote(
						protocol
							.. "://"
							.. user
							.. "@"
							.. domain
							.. (port and (":" .. port) or "")
							.. (prefix and ("/" .. prefix) or "")
							.. (service_domain and ("/" .. service_domain) or "")
					)
					.. " "
					.. PLUGIN_NAME
					.. " "
					.. SECRET_VAULT_VERSION
					.. " protocol "
					.. protocol
					.. " user "
					.. path_quote(user)
					.. " domain "
					.. path_quote(domain)
					.. (port and (" port " .. port) or "")
					.. (prefix and (" prefix " .. path_quote(prefix)) or "")
					.. (service_domain and (" service_domain " .. path_quote(service_domain)) or ""),
			})
			:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
			:stderr(Command.PIPED)
			:stdout(Command.PIPED)
			:output()
		if res and res.stderr then
			if res.stderr:match("secret%-tool: Cannot get secret of a locked object") then
				error(NOTIFY_MSG.SECRET_VAULT_LOCKED)
				return false
			elseif res.stderr:match("secret%-tool: The name is not activatable") then
				error(NOTIFY_MSG.HEADLESS_DETECTED)
				return false
			elseif res.stderr:match("secret%-tool: Cannot autolaunch D%-Bus") then
				error(NOTIFY_MSG.HEADLESS_DETECTED)
				return false
			end
		end
		if err or (res and not res.status.success and res.stderr) then
			error(NOTIFY_MSG.SAVE_PASSWORD_FAILED, res and res.stderr or err)
			return false
		end
		info(NOTIFY_MSG.SAVE_PASSWORD_SUCCESS)
		return true
	end

	local function save_password_gpg(password, protocol, user, domain, prefix, port, service_domain)
		if not user or not password or not protocol or not domain then
			return false
		end

		local res, err = Command(SHELL)
			:arg({
				"-c",
				("printf '%s\n%s\n' " .. path_quote(password) .. " " .. path_quote(password) .. " | ")
					.. PASS_TOOL
					.. " insert "
					.. " -f "
					.. path_quote(build_secret_vault_entry_gpg(protocol, user, domain, prefix, port, service_domain)),
			})
			:stderr(Command.PIPED)
			:stdout(Command.PIPED)
			:output()

		if err or (res and res.status and not res.status.success) then
			error(NOTIFY_MSG.SAVE_PASSWORD_FAILED, res and res.stderr or err)
			return false
		end

		info(NOTIFY_MSG.SAVE_PASSWORD_SUCCESS)
		return true
	end

	local function save_password(password, protocol, user, domain, prefix, port, service_domain)
		if get_state(STATE_KEY.PASSWORD_VAULT) == PASSWORD_VAULT.KEYRING then
			return save_password_keyring(password, protocol, user, domain, prefix, port, service_domain)
		elseif get_state(STATE_KEY.PASSWORD_VAULT) == PASSWORD_VAULT.PASS then
			return save_password_gpg(password, protocol, user, domain, prefix, port, service_domain)
		end
		return false
	end

	local function lookup_password_keyring(protocol, user, domain, prefix, port, service_domain)
		if not user or not protocol or not domain then
			return nil
		end
		local res, err = Command(SECRET_TOOL)
			:arg(tbl_remove_empty({
				"lookup",
				PLUGIN_NAME,
				SECRET_VAULT_VERSION,
				"protocol",
				protocol,
				"user",
				user,
				"domain",
				domain,
				port and "port" or nil,
				port and port or nil,
				prefix and "prefix" or nil,
				prefix and prefix or nil,
				service_domain and "service_domain" or nil,
				service_domain and service_domain or nil,
			}))
			:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
			:stderr(Command.PIPED)
			:stdout(Command.PIPED)
			:output()
		if not err and res and res.status and res.status.success then
			return res.stdout
		end

		return nil
	end

	local function lookup_password_gpg(protocol, user, domain, prefix, port, service_domain)
		if not user or not protocol or not domain then
			return nil
		end
		local res, err = Command(PASS_TOOL)
			:arg({
				build_secret_vault_entry_gpg(protocol, user, domain, prefix, port, service_domain),
			})
			:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
			:stderr(Command.PIPED)
			:stdout(Command.PIPED)
			:output()
		if not err and res and res.status and res.status.success then
			return res.stdout
		end

		return nil
	end

	local function lookup_password(protocol, user, domain, prefix, port, service_domain)
		if get_state(STATE_KEY.PASSWORD_VAULT) == PASSWORD_VAULT.KEYRING then
			return lookup_password_keyring(protocol, user, domain, prefix, port, service_domain)
		elseif get_state(STATE_KEY.PASSWORD_VAULT) == PASSWORD_VAULT.PASS then
			return lookup_password_gpg(protocol, user, domain, prefix, port, service_domain)
		end
		return nil
	end

	local function clear_password_keyring(protocol, user, domain, prefix, port, service_domain)
		local res, err = Command(SECRET_TOOL)
			:arg(tbl_remove_empty({
				"clear",
				PLUGIN_NAME,
				SECRET_VAULT_VERSION,
				protocol and "protocol" or nil,
				protocol and protocol or nil,
				user and "user" or nil,
				user and user or nil,
				domain and "domain" or nil,
				domain and domain or nil,
				port and "port" or nil,
				port and port or nil,
				prefix and "prefix" or nil,
				prefix and prefix or nil,
				service_domain and "service_domain" or nil,
				service_domain and service_domain or nil,
			}))
			:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
			:stderr(Command.PIPED)
			:stdout(Command.PIPED)
			:output()
		if res and res.stderr and not res.status.success then
			if res.stderr:match("secret%-tool: Cannot get secret of a locked object") then
				error(NOTIFY_MSG.SECRET_VAULT_LOCKED)
				return false
			elseif res.stderr:match("secret%-tool: The name is not activatable") then
				error(NOTIFY_MSG.HEADLESS_DETECTED)
				return false
			elseif res.stderr:match("secret%-tool: Cannot autolaunch D%-Bus") then
				error(NOTIFY_MSG.HEADLESS_DETECTED)
				return false
			end
		end

		if not err and res and res.status and res.status.success then
			return true
		end
		return false
	end

	local function clear_password_gpg(protocol, user, domain, prefix, port, service_domain)
		local res, err = Command(PASS_TOOL)
			:arg({
				"rm",
				"-r",
				"-f",
				build_secret_vault_entry_gpg(protocol, user, domain, prefix, port, service_domain),
			})
			:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
			:stderr(Command.PIPED)
			:stdout(Command.PIPED)
			:output()
		if not err and res and res.status and res.status.success then
			return true
		end
		return false
	end

	local function clear_password(protocol, user, domain, prefix, port, service_domain)
		if get_state(STATE_KEY.PASSWORD_VAULT) == PASSWORD_VAULT.KEYRING then
			return clear_password_keyring(protocol, user, domain, prefix, port, service_domain)
		elseif get_state(STATE_KEY.PASSWORD_VAULT) == PASSWORD_VAULT.PASS then
			return clear_password_gpg(protocol, user, domain, prefix, port, service_domain)
		end
		return false
	end

	local function extract_info_from_uri(s)
		local user
		local domain
		local port
		local service_domain

		-- Attempt 1: Look for user@domain:port first (if it exists)
		local scheme, temp_user, temp_domain_part = s:match("^([^:]+)://([^@/]+)@([^/]+)")
		if temp_user and temp_domain_part then
			-- If user@domain found, the domain might be followed by a comma
			-- We want the part before the first comma or slash in the domain part
			user = temp_user
			-- domain:port
			domain, port = temp_domain_part:match("^([^:/]+):([^:/]+)")
			if not port or port == "" then
				port = nil
				domain = temp_domain_part:match("^[^/]+") or temp_domain_part
			end
		else
			-- Attempt 2: No user@domain, so try to get domain from the start (before first comma or slash)
			scheme, temp_domain_part = s:match("^([^:]+)://([^/]+)")
			if temp_domain_part then
				domain, port = temp_domain_part:match("^([^:/]+):([^:/]+)")
				if not port or port == "" then
					port = nil
					domain = temp_domain_part:match("^[^/]+") or temp_domain_part
				end
			end
		end

		local ssl = (s:match("^davs") or s:match("^ftps") or s:match("^ftpis") or s:match("^https")) and true or false
		local prefix = s:match(".*" .. (is_literal_string(domain) or "") .. (port and ":" .. port or "") .. "/(.+)$") or nil
		if user then
			local _service_domain, _user = user:match("^([^;]+);(.+)")
			user = _service_domain and _user or user
			service_domain = _service_domain and _service_domain
		end
		return scheme, domain, user, ssl, prefix, port, service_domain
	end

	local function is_mountpoint_belong_to_volume(mount, volume)
		return mount.is_shadowed ~= "1"
			and mount.scheme
			and mount.scheme == volume.scheme
			and (
				(mount.uri and mount.uri == volume.uri)
				or (mount.uuid and mount.uuid == volume.uuid)
				or (mount["unix-device"] and mount["unix-device"] == volume["unix-device"])
				or (mount.bus and mount.device and mount.bus == volume.bus and mount.device == volume.device)
				-- Case fstab with `x-gvfs-show`
				or (mount.name and mount.name == volume.name and mount.scheme == SCHEME.FILE)
			)
	end

	--- Parser for gvfs mounted gdrive folder info
	---@param data string
	---@return ChildrenFolderGioInfo[]
	local function parse_gdrive_mountpoint_info(data)
		---@type table[]
		local result = {}
		---@type table?
		local current_item = nil

		-- Iterate over each line of the input data.
		for line in data:gmatch("([^\r\n]+)") do
			-- First, try to match an indented attribute line, e.g., "  standard::type: 2"
			local indent, attr_key, attr_value = line:match("^(%s+)[^:]+::([^:]+):%s+(.+)$")

			if indent and attr_key and attr_value then
				-- This is an attribute line. Add it to the current item's attribute sub-table.
				if current_item then
					-- Ensure the 'attributes' sub-table exists.
					current_item.attributes = current_item.attributes or {}

					-- Clean the key (e.g., "standard::type" -> "standard_type") and assign the value.
					local clean_attr_key = attr_key:match("^%s*(.-)%s*$"):gsub("[%s%-]", "_")
					if clean_attr_key == "can_read" then
						current_item.attributes[clean_attr_key] = attr_value == "TRUE"
					elseif clean_attr_key == "can_write" then
						current_item.attributes[clean_attr_key] = attr_value == "TRUE"
					elseif clean_attr_key == "can_execute" then
						current_item.attributes[clean_attr_key] = attr_value == "TRUE"
					elseif clean_attr_key == "can_delete" then
						current_item.attributes[clean_attr_key] = attr_value == "TRUE"
					elseif clean_attr_key == "can_trash" then
						current_item.attributes[clean_attr_key] = attr_value == "TRUE"
					elseif clean_attr_key == "can_rename" then
						current_item.attributes[clean_attr_key] = attr_value == "TRUE"
					else
						current_item.attributes[clean_attr_key] = attr_value
					end
				end
			else
				-- If it's not an attribute, try to match a top-level key-value pair.
				-- The value part `(.*)` allows for keys with no value, like "attributes:".
				local key, value = line:match("^%s*([^:]+):%s*(.*)$")

				if key then
					-- Clean the key by trimming whitespace and replacing spaces with underscores.
					local clean_key = key:match("^%s*(.-)%s*$"):gsub("%s", "_")

					-- The "display_name" key marks the beginning of a new item block.
					if clean_key == "display_name" then
						-- If we were processing a previous item, add it to the result list.
						if current_item then
							table.insert(result, current_item)
						end
						-- Start a new table for the new item.
						current_item = {}
					end

					-- Add the property to the current item, provided we are inside an item block
					-- and the key has a value.
					if current_item and value and value ~= "" then
						current_item[clean_key] = value
					end
				end
			end
		end

		-- After the loop, if there's a pending item, add it to the results.
		if current_item then
			table.insert(result, current_item)
		end

		return result
	end

	local function get_gdrive_children_folder_info(parent_folder)
		if not parent_folder then
			return
		end
		parent_folder = tostring(parent_folder)
		if
			parent_folder:match(
				"^" .. is_literal_string(get_state(STATE_KEY.ROOT_MOUNTPOINT) .. "/google-drive:host=gmail.com")
			)
		then
			local output, err = Command(SHELL)
				:arg({
					"-c",
					"gio info -a standard::display-name,standard::name,time::modified,time::created,time::access,standard::type,standard::is-symlink,standard::size,access::can-read,access::can-write,access::can-execute,access::can-delete,access::can-delete,access::can-rename "
						.. path_quote(parent_folder)
						.. "/*",
				})
				:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
				:env("LC_ALL", "C")
				:stderr(Command.PIPED)
				:stdout(Command.PIPED)
				:output()
			if err then
				error(NOTIFY_MSG.READING_GVFS_MOUNTED_FOLDER_ERROR, tostring(err))
				return nil
			end
			if output and output.status.code == 0 then
				return parse_gdrive_mountpoint_info(output.stdout)
			end
		end
	end

	--- Display real folder name using virtual files/folders
	---@param children_folder_info ChildrenFolderGioInfo[]
	local function display_virtual_children(cwd, children_folder_info)
		if children_folder_info == nil or #children_folder_info == 0 then
			return
		end
		local id = ya.id("ft")
		local files = {}

		ya.emit("update_files", { op = fs.op("part", { id = id, url = Url(cwd), files = {} }) })

		for _, gdrive_mountpoint_info in ipairs(children_folder_info) do
			if id ~= nil and id ~= "" then
				-- TODO: WORKAROUND: cwd prefix `search://` can't be joined
				-- local url = Url(cwd):join(gdrive_mountpoint_info.display_name)
				local url =
					Url(tostring(cwd.path or cwd) .. path_separator .. tostring(gdrive_mountpoint_info.display_name))

				local kind = gdrive_mountpoint_info.type == "directory" and 1
					or (
						gdrive_mountpoint_info.type == "regular" and 0
						or (gdrive_mountpoint_info.type == "shortcut" and 4 or 16)
					)

				-- Fix for Google AI Studio using max unsigned 64-bit integer value
				if gdrive_mountpoint_info.attributes.access == "18446744073709551615" then
					gdrive_mountpoint_info.attributes.access = nil
				end
				if gdrive_mountpoint_info.attributes.modified == "18446744073709551615" then
					gdrive_mountpoint_info.attributes.modified = nil
				end
				if gdrive_mountpoint_info.attributes.created == "18446744073709551615" then
					gdrive_mountpoint_info.attributes.created = nil
				end
				table.insert(
					files,
					File({
						url = url,
						cha = Cha({
							kind = kind,
							mode = tonumber(kind == 1 and "40700" or "100644", 8),
							len = tonumber(gdrive_mountpoint_info.attributes.size or "0"),
							atime = gdrive_mountpoint_info.attributes.access,
							mtime = gdrive_mountpoint_info.attributes.modified,
							ctime = gdrive_mountpoint_info.attributes.created,
							btime = gdrive_mountpoint_info.attributes.modified,
						}),
					})
				)
			end
		end

		ya.emit("update_files", { op = fs.op("part", { id = id, url = Url(cwd), files = files }) })
		ya.emit("update_files", { op = fs.op("done", { id = id, url = Url(cwd), cha = fs.cha(Url(cwd), false) }) })
	end

	local function parse_devices(raw_input)
		local volumes = {}
		local mounts = {}
		local predefined_mounts = tbl_deep_clone(get_state(STATE_KEY.MOUNTS)) or {}
		local blacklist_devices = get_state(STATE_KEY.BLACKLIST_DEVICES) or {}
		---@type Device?
		local current_volume = nil
		---@type Mount?
		local current_mount = nil

		for m = #predefined_mounts, 1, -1 do
			local pm = predefined_mounts[m]
			if pm.uri then
				-- replace ssh:// with sftp://
				if pm.scheme == SCHEME.SSH then
					pm.scheme = SCHEME.SFTP
					pm.uri = pm.uri:gsub("^ssh://", "sftp://")
				end
				-- keep remote path, for jumping. Only scheme that doesn't support remote path
				if
					pm.scheme == SCHEME.SFTP
					or pm.scheme == SCHEME.FTP
					or pm.scheme == SCHEME.FTPS
					or pm.scheme == SCHEME.FTPIS
					or pm.scheme == SCHEME.DNS_SD
					or pm.scheme == SCHEME.AFC
				then
					pm.remote_path = pm.uri:match("^[%w+]+://[^/]+/(.+)$") or ""
					-- Remove remote path
					pm.uri = pm.uri:gsub("^(%a+://[^/]+).*", "%1")
				end
			end
		end

		for line in raw_input:gmatch("[^\r\n]+") do
			local clean_line = line:match("^%s*(.-)%s*$")

			-- Match volume(0)
			local volume_name = clean_line:match("^Volume%(%d+%):%s*(.+)$")
			if line:match("^Drive%(%d+%):") then
				current_mount = nil
				current_volume = nil
			elseif volume_name then
				current_mount = nil
				current_volume = { name = volume_name, mounts = {} }
				table.insert(volumes, current_volume)

			-- Match mount(0)
			elseif clean_line:match("^Mount%(%d+%):") then
				current_mount = nil
				local mount_indent, mount_name, mount_uri = line:match("^(%s*)Mount%(%d+%):%s*(.-)%s*->%s*(.+)$")
				if not mount_name then
					mount_name = clean_line:match("^Mount%(%d+%):%s*(.+)$")
				end

				if not mount_indent or #mount_indent == 0 then
					current_volume = nil
				end
				current_mount = { name = mount_name or "", uri = mount_uri or "" }

				local mount_base_uri = mount_uri:gsub("/+$", "")
				local mount_uri_port = mount_base_uri:match(":%d+$")
				for m = #predefined_mounts, 1, -1 do
					local predefined_mount_base_uri = predefined_mounts[m].uri:gsub("/+$", "")
					if
						predefined_mount_base_uri == mount_base_uri
						or (
							not mount_uri_port
							and predefined_mount_base_uri:gsub(":%d+$", "") == mount_base_uri:gsub(":%d+$", "")
						)
					then
						current_mount = table.remove(predefined_mounts, m)
					end
				end

				if not current_mount.scheme then
					for _, value in pairs(SCHEME) do
						if mount_uri:match("^" .. is_literal_string(value) .. ":") then
							current_mount.scheme = value
						end
					end
				end

				-- Case mtp/gphoto2 usb bus dev
				if mount_uri then
					local protocol, bus, device = mount_uri:match("^(%w+)://%[usb:(%d+),(%d+)%]/")
					-- Attach to mount or volume
					if protocol and (protocol == SCHEME.MTP or protocol == SCHEME.GPHOTO2) and bus and device then
						current_mount.bus = bus
						current_mount.device = device
					end
					-- file:///run/media/huyhoang/6412-E4B2
					local owner, label_or_uuid = mount_uri:match("^file:///run/media/(.+)/(.+)")
					if owner and label_or_uuid then
						current_mount.owner = owner
						current_mount.uuid = current_volume and (current_volume.uuid or current_volume["unix-device"])
							or label_or_uuid
						current_mount["unix-device"] = current_volume and current_volume["unix-device"]
					end
				end
				table.insert(mounts, current_mount)

			-- Match key=value metadata
			else
				local key, value = clean_line:match("^(%S+)%s*=%s*(.+)$")
				if not key or not value then
					key, value = clean_line:match("^(%S+)%s*:%s*'(.-)'$")
					if key == "uuid" and value then
						current_volume.encrypted_uuid = value
					end
				end
				if key and value then
					-- Attach to mount or volume
					local target = current_mount or current_volume
					if target then
						if key ~= "name" or not target[key] then
							target[key] = value
						end
					end
				else
					local bus, device = line:match(".*:%s*'/dev/bus/usb/(%d+)/(%d+)'")
					-- Attach to mount or volume
					if bus and device then
						local target = current_mount or current_volume
						if target then
							target.bus = bus
							target.device = device
						end
					end
				end
			end
		end

		-- Remove shadowed mounts and attach mount points to volumes
		for i = #volumes, 1, -1 do
			local v = volumes[i]
			if v.activation_root then
				v.uri = v.activation_root
			end

			if not v.uuid and v.class == "device" and v["unix-device"] then
				v.uuid = v["unix-device"]
				v.scheme = SCHEME.FILE
				-- Attach scheme to volume
			elseif (v.can_mount == "0") or v.uuid and not v.uuid:match("([^:]+)://(.+)") then
				-- NOTE: can_mount == "0" means that the volume is mounted fstab
				v.scheme = SCHEME.FILE
			else
				for _, value in pairs(SCHEME) do
					if
						(v.uri and v.uri:match("^" .. is_literal_string(value) .. ":"))
						or (v.uuid and v.uuid:match("^" .. is_literal_string(value) .. "://"))
					then
						v.scheme = value
					end
				end
			end
			-- NOTE: Remove volumes without scheme (fstab)
			if volumes[i] and not v.scheme then
				table.remove(volumes, i)
			end

			-- Attach mount points to volume, then remove it from mounts array
			for j = #mounts, 1, -1 do
				if is_mountpoint_belong_to_volume(mounts[j], v) then
					table.insert(v.mounts, table.remove(mounts, j))
				end
			end
		end

		-- Remove shadowed mounts and attach unmapped mounts to itself
		for _, m in ipairs(mounts) do
			if m.is_shadowed ~= "1" and m.uri then
				m.mounts = { tbl_deep_clone(m) }
				table.insert(volumes, m)
			end
		end

		for _, m in ipairs(predefined_mounts) do
			m.mounts = { tbl_deep_clone(m) }
			table.insert(volumes, m)
		end

		if #blacklist_devices > 0 then
			for i = #volumes, 1, -1 do
				local v = volumes[i]
				for _, bl_device in pairs(blacklist_devices) do
					if type(bl_device) == "string" and v.name == bl_device then
						table.remove(volumes, i)
					elseif type(bl_device) == "table" then
						for bl_device_prop, bl_device_value in pairs(bl_device) do
							if v[bl_device_prop] ~= bl_device_value then
								goto skip_bl_device
							end
						end
						table.remove(volumes, i)
					end
					::skip_bl_device::
				end
			end
		end
		return volumes
	end

	---@param device Device
	---@return string|nil
	local function get_mounted_path(device)
		if not device then
			return nil
		end
		if device.uri or (#device.mounts > 0 and device.mounts[1].uri) then
			local res, err = Command(SHELL)
				:arg({
					"-c",
					"gio info "
						.. path_quote(device.uri or (#device.mounts > 0 and device.mounts[1].uri))
						.. ' | grep -E "^local path: "',
				})
				:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
				:env("LC_ALL", "C")
				:stderr(Command.PIPED)
				:stdout(Command.PIPED)
				:output()
			if err or not res or (res.status and not res.status.success) then
				return nil
			end
			local path = res.stdout and res.stdout:match("^local path: (.+)$")
			return path and (path:gsub("\n", "")) or nil
		end
		return nil
	end

	local function can_device_umount(device)
		if device and device.mounts and #device.mounts > 0 then
			for _, mount in ipairs(device.mounts) do
				if mount.can_unmount == "1" or mount.can_eject == "1" then
					return true
				end
			end
		end
	end

	---@param device Device
	local function is_mounted(device)
		if can_device_umount(device) then
			return true
		end
		local mountpath = get_mounted_path(device)
		return mountpath and is_folder_exist(mountpath)
	end

	---mount device
	---@param opts {device: Device, username?:string, password?: string, service_domain?: string, is_pw_saved?: boolean, skipped_secret_vault?: boolean,max_retry?: integer, retries?: integer, anonymous?: boolean}
	---@return boolean
	local function mount_device(opts)
		local device = opts.device
		local max_retry = opts.max_retry or 3
		local retries = opts.retries or 0
		local password = opts.password
		local is_pw_saved = opts.is_pw_saved
		local skipped_secret_vault = opts.skipped_secret_vault
		local username = opts.username
		local anonymous = opts.anonymous
		local service_domain = opts.service_domain
		local error_msg = nil

		local auths = ""
		local auth_string_format = ""
		if password or username then
			if username then
				auths = path_quote(username)
				auth_string_format = auth_string_format .. "%s\n"
			end
			if service_domain then
				auths = auths .. " " .. path_quote(service_domain)
				auth_string_format = auth_string_format .. "%s\n"
			end
			if password then
				auths = auths .. " " .. path_quote(password)
				auth_string_format = auth_string_format .. "%s\n"
			end
		end

		local res, err = Command(SHELL)
			:arg({
				"-c",
				(auth_string_format ~= "" and "printf " .. path_quote(auth_string_format) .. " " .. auths .. " | " or "")
					.. " gio mount "
					.. (anonymous and "-a " or "")
					.. (device.uuid and ("-d " .. device.uuid) or path_quote(device.uri)),
			})
			:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
			:env("LC_ALL", "C")
			:stderr(Command.PIPED)
			:stdout(Command.PIPED)
			:output()

		local mount_success = res and res.status and res.status.success

		if mount_success then
			info(NOTIFY_MSG.MOUNT_SUCCESS, device.name)
			if password and not is_pw_saved and not skipped_secret_vault and is_secret_vault_available() then
				local confirmed_save_password = get_state(STATE_KEY.SAVE_PASSWORD_AUTOCONFIRM)
					or ya.confirm({
						title = ui.Line("Remember password?"):style(th.confirm.title),
						body = ui.Text({
							ui.Line(""),
							ui.Line("Press Yes to save password to secret vault."):style(th.confirm.content),
							ui.Line(""),
						})
							:align(ui.Align.CENTER)
							:wrap(ui.Wrap.YES),
						-- TODO: compatibility shim
						content = ui.Text({
							ui.Line(""),
							ui.Line("Press Yes to save password to secret vault."):style(th.confirm.content),
							ui.Line(""),
						})
							:align(ui.Align.CENTER)
							:wrap(ui.Wrap.YES),
						pos = { "center", w = 70, h = 10 },
					})

				if confirmed_save_password then
					if device.uuid then
						-- case hard drive
						save_password(password, device.scheme, device.uuid, device.uuid)
					else
						local scheme, domain, user, _, prefix, port, _service_domain = extract_info_from_uri(device.uri)
						save_password(
							password,
							scheme,
							username or user,
							domain,
							prefix,
							port,
							service_domain or (username or user or ""):match("^([^;]+);") or _service_domain
						)
					end
				end
			end
			return true
		elseif res and res.status.code == 2 then
			if res.stderr:match(".*volume doesn’t implement mount.*") then
				error_msg = string.format(NOTIFY_MSG.HEADLESS_DETECTED)
				retries = max_retry
			end
			if res.stderr:match(".*is already mounted.*") then
				return true
			end

			local stdout = res.stdout
			if stdout:find("\nUser: \n") or stdout:find("\nUser %[.*%]: \n") then
				if opts.quiet then
					return false
				elseif retries < max_retry then
					username, _ = show_input(
						"Enter username "
							.. (device.name and ("(" .. device.name .. ")") or (device.uri and ("(" .. device.uri .. ")") or ""))
							.. ":",
						false,
						username or stdout:match("User %[(.*)%]:") or ""
					)
					if username == nil then
						return false
					elseif username == "" then
						-- Case using anonymous user
						anonymous = true
					end
				else
					error_msg = string.format(
						NOTIFY_MSG.MOUNT_ERROR_USERNAME,
						(device.name or "NO_NAME") .. " (" .. (device.scheme or "UNKNOWN_SCHEME") .. ")"
					)
				end
			end
			if
				(device.scheme == SCHEME.SMB or device.scheme == SCHEME.DNS_SD or device.scheme == SCHEME.DAVSD)
				and (
					stdout:find("\nDomain: \n")
					or stdout:find("\nDomain %[.*%]: \n")
					or stdout:find("\nUser: \n")
					or stdout:find("\nUser %[.*%]: \n")
				)
			then
				if opts.quiet then
					return false
				elseif retries < max_retry then
					service_domain, _ = show_input(
						"Enter Domain "
							.. (device.name and ("(" .. device.name .. ")") or (device.uri and ("(" .. device.uri .. ")") or ""))
							.. ":",
						false,
						service_domain or stdout:match("Domain %[(.*)%]:") or "WORKGROUP"
					)
					if service_domain == nil then
						return false
					end
				else
					error_msg = string.format(
						NOTIFY_MSG.MOUNT_ERROR_USERNAME,
						(device.name or "NO_NAME") .. " (" .. device.scheme .. ")"
					)
				end
			end
			if
				not anonymous
				and (
					stdout:find("Password: \n")
					or stdout:find("\nUser: \n")
					or stdout:find("\nUser %[.*%]: \n")
					or stdout:find("\nDomain: \n")
					or stdout:find("\nDomain %[.*%]: \n")
				)
			then
				if username ~= opts.username or (username == nil and is_pw_saved == nil) then
					-- Prevent showing gpg passphrase twice
					if not skipped_secret_vault and not is_secret_vault_available(true) then
						skipped_secret_vault = true
					end
					if not skipped_secret_vault then
						if device.uuid then
							-- case hard drive
							password = lookup_password(device.scheme, device.uuid, device.uuid)
						else
							local scheme, domain, user, _, prefix, port, _service_domain = extract_info_from_uri(device.uri)
							password = lookup_password(
								scheme,
								username or user,
								domain,
								prefix,
								port,
								service_domain or (username or user or ""):match("^([^;]+);") or _service_domain
							)
						end
						is_pw_saved = password ~= nil
						if is_pw_saved then
							info(NOTIFY_MSG.RETRIVE_PASSWORD_SUCCESS)
						end
					end
				end
				if opts.quiet and not is_pw_saved then
					return false
				elseif retries < max_retry then
					if not is_pw_saved then
						password, _ = show_input(
							"Enter password "
								.. (device.name and ("(" .. device.name .. ")") or (device.uri and ("(" .. device.uri .. ")") or ""))
								.. ":",
							true
						)
						if password == nil then
							return false
						end
					end
				else
					error_msg = string.format(
						NOTIFY_MSG.MOUNT_ERROR_PASSWORD,
						(device.name or "NO_NAME") .. " (" .. device.scheme .. ")"
					)
				end
			end
		end
		-- show notification after get max retry
		if retries >= max_retry then
			if not opts.quiet then
				error(
					tostring(error_msg or (res and not res.status.success and res.stderr) or err or "Error: Unknown"):gsub(
						"%%",
						"%%%%"
					)
				)
			end
			return false
		end

		-- Increase retries every run
		retries = retries + 1
		return mount_device({
			device = device,
			retries = retries,
			max_retry = max_retry,
			password = password,
			is_pw_saved = is_pw_saved,
			skipped_secret_vault = skipped_secret_vault,
			username = username,
			service_domain = service_domain,
			anonymous = anonymous,
			quiet = opts.quiet,
		})
	end

	--- Return list of connected devices
	---@return Device[]
	local function list_gvfs_device()
		---@type Device[]
		local devices = {}
		local _, res = run_command("gio", { "mount", "-li" })
		if res and res.status then
			if res.status.success then
				devices = parse_devices(res.stdout)
			end
		end
		return devices
	end

	---Return list of mounted devices
	---@param status DEVICE_CONNECT_STATUS
	---@param filter? function
	---@return Device[]
	local function list_gvfs_device_by_status(status, filter)
		local devices = list_gvfs_device()

		local devices_filtered = {}
		for _, d in ipairs(devices) do
			if filter and not filter(d) then
				goto continue
			end
			local mounted = is_mounted(d)

			if status == DEVICE_CONNECT_STATUS.MOUNTED and mounted then
				table.insert(devices_filtered, d)
			end
			if status == DEVICE_CONNECT_STATUS.NOT_MOUNTED and not mounted then
				table.insert(devices_filtered, d)
			end
			::continue::
		end
		return devices_filtered
	end

	--- Unmount a mounted device/uri
	---@param device Device
	---@param eject boolean? eject = true if user want to safty unplug the device
	---@param force boolean? Ignore outstanding file operations when unmounting or ejecting
	---@return boolean
	local function unmount_gvfs(device, eject, force, max_retry, retries)
		if not device then
			return true
		end
		max_retry = max_retry or 3
		retries = retries or 0

		local unmount_method = "-u"
		if eject then
			unmount_method = "-e"
		end
		for _, mount in ipairs(device.mounts ~= nil and device.mounts or { device }) do
			local cmd_err, res =
				run_command("gio", tbl_remove_empty({ "mount", unmount_method, force and "-f" or nil, mount.uri }))
			if cmd_err or (res and not res.status.success) then
				if eject and res and res.stderr:find("mount doesn.*t implement .*eject.* or .*eject_with_operation.*") then
					return unmount_gvfs(device, false, force)
				end
				if retries >= max_retry then
					error(NOTIFY_MSG.UNMOUNT_ERROR, tostring(res and (res.stderr or res.stdout)))
					return false
				end
				return unmount_gvfs(device, eject, force, max_retry, retries + 1)
			end
			if not cmd_err and res and res.status.success then
				if eject then
					info(NOTIFY_MSG.EJECT_SUCCESS, mount.name)
				else
					info(NOTIFY_MSG.UNMOUNT_SUCCESS, mount.name)
				end
			end
			return true
		end
	end

	---show which key to select device from list
	---@param devices Device|Mount[]
	---@return number|nil
	local function select_device_which_key(devices)
		local which_keys = get_state(STATE_KEY.WHICH_KEYS)
			or "1234567890qwertyuiopasdfghjklzxcvbnm-=[]\\;',./!@#$%^&*()_+{}|:\"<>?"
		local allow_key_array = string_to_array(which_keys)
		local cands = {}

		for idx, d in ipairs(devices) do
			if idx > #allow_key_array then
				break
			end
			table.insert(cands, {
				on = tostring(allow_key_array[idx]),
				desc = (d.name or "NO_NAME") .. " (" .. (d.scheme or "UNKNOWN_SCHEME") .. ")",
			})
		end

		if #cands == 0 then
			return
		end
		local selected_idx = ya.which({
			cands = cands,
		})

		if selected_idx and selected_idx > 0 then
			return selected_idx
		end
	end

	---@param path string
	---@return string?
	local function get_gio_uri_from_local_path(path)
		local root_mountpoint = get_state(STATE_KEY.ROOT_MOUNTPOINT)
		if
			not path:match("^" .. is_literal_string(root_mountpoint) .. "(.+)$")
			and not path:match("^" .. is_literal_string(GVFS_ROOT_MOUNTPOINT_FILE) .. "(.+)$")
		then
			return nil
		end
		local path_info, err = Command(SHELL)
			:arg({
				"-c",
				"gio info " .. path_quote(path) .. ' | grep "^uri:"',
			})
			:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
			:env("LC_ALL", "C")
			:stderr(Command.PIPED)
			:stdout(Command.PIPED)
			:output()
		if not path_info or err or (path_info and path_info.status and not path_info.status.success) then
			return nil
		end
		local path_uri = path_info.stdout:match("^uri: (.+)$"):gsub("\n", "")
		if not path_uri then
			return nil
		end

		return path_uri
	end

	---@param path string
	---@param state_key STATE_KEY.CACHED_LOCAL_PATH_DEVICE|STATE_KEY.AUTOMOUNTS|string
	---@param devices Device[]?
	---@return Device?
	local function get_device_from_local_path(path, state_key, devices)
		local local_path = path:match("^" .. is_literal_string(get_state(STATE_KEY.ROOT_MOUNTPOINT)) .. "/[^/]+")
			or path:match("^" .. is_literal_string(GVFS_ROOT_MOUNTPOINT_FILE) .. "/[^/]+")
		-- NOTE: Get cached gio uri or get it from command "gio info"
		---@type Device?
		local cached_device = get_state(state_key)[local_path]
		local device_props_to_compare = {
			"class",
			"label",
			"scheme",
			"encrypted_uuid",
			"service_domain",
			"uri",
			"remote_path",
		}
		local mount_props_to_compare = {
			"class",
			"uri",
			"scheme",
			"uuid",
			"remote_path",
			"name",
		}
		if cached_device then
			if not devices then
				devices = list_gvfs_device()
			end
			local matched_device = nil
			for _, device in ipairs(devices) do
				matched_device = device
				for _, prop in ipairs(device_props_to_compare) do
					if cached_device[prop] ~= device[prop] then
						matched_device = nil
						goto jump_to_compare_mounts
					end
				end
				if matched_device then
					return matched_device
				end
				::jump_to_compare_mounts::
				for _, mount in ipairs(device.mounts) do
					matched_device = device
					for _, prop in ipairs(mount_props_to_compare) do
						if cached_device[prop] ~= mount[prop] then
							matched_device = nil
							break
						end
					end
				end
			end
			return matched_device
		else
			local gio_uri = get_gio_uri_from_local_path(path)
			if not gio_uri then
				return nil
			end
			if not devices then
				devices = list_gvfs_device()
			end
			for _, device in ipairs(devices) do
				if device.uri and gio_uri:match("^" .. is_literal_string(device.uri) .. ".*") then
					return device
				end
				for _, mount in ipairs(device.mounts) do
					if mount.uri and gio_uri:match("^" .. is_literal_string(mount.uri) .. ".*") then
						return device
					end
				end
			end
			return nil
		end
		return nil
	end

	-- gvfs.features/assets/automount.sh, embedded; written out on use.
	local AUTOMOUNT_SH = [==[
	#!/bin/sh

	# Iterate over all automount units
	for unit in $(systemctl list-units --type=automount --no-legend | awk '{print $1}'); do
	  # Extract the mount path from the unit name
	  path=$(systemctl show -p Where --value "$unit")

	  # Skip certain system directories
	  case "$path" in
	  /proc* | /sys* | /dev*) continue ;;
	  esac

	  # Derive the corresponding .mount unit name from the path
	  mount_unit=$(systemd-escape -p --suffix=mount "$path")

	  # Check if the .mount unit is active (i.e., the filesystem is mounted)
	  if systemctl is-active --quiet "$mount_unit"; then
	    continue
	  fi

	  # If not mounted, log and then access the directory to trigger the automount
	  ls "$path" >/dev/null 2>&1 &
	done
	]==]

	--- Jump to device mountpoint
	---@param device Device?
	local function jump_to_device_mountpoint_action(device, retry, automount)
		if automount then
			-- Trigger Automount
			local assets_dir = Url(HOME .. "/.config/files/plugins/features.features/assets")
			fs.create("dir_all", assets_dir)
			local automount_script = tostring(assets_dir:join("automount.sh"))
			fs.write(Url(automount_script), AUTOMOUNT_SH)
			run_command("chmod", { "+x", automount_script })
			run_command(automount_script, {})
		end
		if not device then
			local list_devices = list_gvfs_device_by_status(DEVICE_CONNECT_STATUS.MOUNTED)
			device = #list_devices == 1 and list_devices[1] or nil
			if not device then
				local selected_device_idx = select_device_which_key(list_devices)
				if not selected_device_idx then
					return
				end
				device = list_devices[selected_device_idx]
			end
		end
		if not device then
			info(NOTIFY_MSG.LIST_DEVICES_EMPTY)
			return
		end
		local mnt_path = get_mounted_path(device)
		if not mnt_path and not retry then
			-- case hard drive encrypted -> mount uuid changed
			local matched_devices = list_gvfs_device_by_status(DEVICE_CONNECT_STATUS.MOUNTED, function(d)
				return (device.uuid and (d.encrypted_uuid == device.uuid or d.uuid == device.uuid))
					or (device.uri and d.uri == device.uri)
			end)
			if #matched_devices >= 1 then
				device = matched_devices[1]
				return jump_to_device_mountpoint_action(device, true, automount)
			end
		end

		if mnt_path then
			set_state(STATE_KEY.PREV_CWD, current_dir())
			if device.remote_path then
				mnt_path = pathJoin(mnt_path, device.remote_path)
			end
			ya.emit("cd", { mnt_path, raw = true })
		else
			error(NOTIFY_MSG.DEVICE_IS_DISCONNECTED)
		end
	end

	--- Jump to previous directory
	local function jump_to_prev_cwd_action()
		local prev_cwd = get_state(STATE_KEY.PREV_CWD)
		if not prev_cwd then
			return
		end
		if is_dir(prev_cwd) then
			set_state(STATE_KEY.PREV_CWD, current_dir())
			ya.emit("cd", { prev_cwd, raw = true })
		else
			error(NOTIFY_MSG.CANT_ACCESS_PREV_CWD)
		end
	end

	--- mount action
	---@param opts { jump: boolean?, device: Device? }?
	local function mount_action(opts)
		local selected_device
		-- Let user select a device if device is not specified
		if not opts or not opts.device then
			local list_devices = list_gvfs_device_by_status(DEVICE_CONNECT_STATUS.NOT_MOUNTED, function(d)
				return true
			end)
			-- NOTE: Automatically select the first device if there is only one device
			selected_device = #list_devices == 1 and list_devices[1] or nil
			if not selected_device then
				local selected_device_idx = select_device_which_key(list_devices)
				if not selected_device_idx then
					return
				end
				selected_device = list_devices[selected_device_idx]
			end

			if #list_devices == 0 then
				-- If every devices are mounted, then jump to the first one
				local root_mountpoint = get_state(STATE_KEY.ROOT_MOUNTPOINT)
				local list_devices_mounted = list_gvfs_device_by_status(DEVICE_CONNECT_STATUS.MOUNTED, function(d)
					if d.scheme == SCHEME.FILE then
						return (
							d.mounts
							and #d.mounts >= 1
							and d.mounts[1].uri
							and (
								d.mounts[1].uri:match("^" .. is_literal_string("file://" .. root_mountpoint) .. "(.+)$")
								or d.mounts[1].uri:match(
									"^" .. is_literal_string("file://" .. GVFS_ROOT_MOUNTPOINT_FILE) .. "(.+)$"
								)
							)
						)
					end
					return true
				end)
				selected_device = #list_devices_mounted >= 1 and list_devices_mounted[1] or nil
				if not selected_device then
					info(NOTIFY_MSG.LIST_DEVICES_EMPTY)
					return
				end
				--NOTE: Fall-safe x-gvfs-show
				local status, err = Command(SHELL)
					:arg({
						"-c",
						"gio info " .. path_quote(
							selected_device.uri or (#selected_device.mounts > 0 and selected_device.mounts[1].uri)
						) .. ' | grep -E "^unix mount:.*x-gvfs-show.*"',
					})
					:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
					:env("LC_ALL", "C")
					:stderr(Command.PIPED)
					:stdout(Command.PIPED)
					:status()
				if err then
					error(NOTIFY_MSG.UNMOUNT_ERROR, tostring(err))
					return
				end
				if status and status.code == 0 then
					error(NOTIFY_MSG.UNMOUNT_ERROR, "Can't unmount device mounted through /etc/fstab")
					return
				end

				jump_to_device_mountpoint_action(selected_device)
				return true
			end
		else
			selected_device = opts.device
		end
		if not selected_device then
			return
		end

		local success = mount_device({
			device = selected_device,
		})

		if success and opts and opts.jump then
			jump_to_device_mountpoint_action(selected_device)
		end
		return success
	end

	local save_tab_hovered = ya.sync(function()
		local hovered_item_per_tab = {}
		for _, tab in ipairs(cx.tabs) do
			local is_virtual = Url(tab.current.cwd).scheme and Url(tab.current.cwd).scheme.is_virtual
			table.insert(hovered_item_per_tab, {
				id = (type(tab.id) == "number" or type(tab.id) == "string") and tab.id or tab.id.value,
				cwd = tostring((is_virtual and tab.current.cwd or tab.current.cwd.path) or tab.current.cwd),
			})
		end
		return hovered_item_per_tab
	end)

	local redirect_unmounted_tab_to_home = ya.sync(function(_, unmounted_url, notify)
		if not unmounted_url or unmounted_url == "" then
			return
		end
		-- broadcast to other instances
		if notify then
			broadcast(PUBSUB_KIND.unmounted, hex_encode(unmounted_url))
		end
		for _, tab in ipairs(cx.tabs) do
			local is_virtual = Url(tab.current.cwd).scheme and Url(tab.current.cwd).scheme.is_virtual
			if ((is_virtual and tab.current.cwd or tab.current.cwd.path) or tab.current.cwd):starts_with(unmounted_url) then
				ya.emit("cd", {
					HOME,
					tab = (type(tab.id) == "number" or type(tab.id) == "string") and tab.id or tab.id.value,
					raw = true,
				})
			end
		end
	end)

	--- unmount action
	--- @param device Device?
	--- @param eject boolean? eject = true if user want to safty unplug the device
	--- @param force boolean? Ignore outstanding file operations when unmounting or ejecting
	local function unmount_action(device, eject, force)
		local selected_device
		if not device then
			local root_mountpoint = get_state(STATE_KEY.ROOT_MOUNTPOINT)

			local list_devices = list_gvfs_device_by_status(DEVICE_CONNECT_STATUS.MOUNTED, function(d)
				if d.scheme == SCHEME.FILE then
					return (
						d.mounts
						and #d.mounts >= 1
						and d.mounts[1].uri
						and (
							d.mounts[1].uri:match("^" .. is_literal_string("file://" .. root_mountpoint) .. "(.+)$")
							or d.mounts[1].uri:match(
								"^" .. is_literal_string("file://" .. GVFS_ROOT_MOUNTPOINT_FILE) .. "(.+)$"
							)
						)
					)
				end
				return true
			end)
			-- NOTE: Automatically select the first device if there is only one device
			selected_device = #list_devices == 1 and list_devices[1] or nil
			if not selected_device then
				local selected_device_idx = select_device_which_key(list_devices)
				if not selected_device_idx then
					return
				end
				selected_device = list_devices[selected_device_idx]
			end

			if not selected_device and #list_devices == 0 then
				info(NOTIFY_MSG.LIST_DEVICES_EMPTY)
				return
			end
			--NOTE: Fall-safe x-gvfs-show
			if selected_device then
				local status, err = Command(SHELL)
					:arg({
						"-c",
						"gio info " .. path_quote(
							selected_device.uri or (#selected_device.mounts > 0 and selected_device.mounts[1].uri)
						) .. ' | grep -E "^unix mount:.*x-gvfs-show.*"',
					})
					:env("XDG_RUNTIME_DIR", XDG_RUNTIME_DIR)
					:env("LC_ALL", "C")
					:stderr(Command.PIPED)
					:stdout(Command.PIPED)
					:status()
				if err then
					error(NOTIFY_MSG.UNMOUNT_ERROR, tostring(err))
					return
				end
				if status and status.code == 0 then
					error(NOTIFY_MSG.UNMOUNT_ERROR, "Can't unmount device mounted through /etc/fstab")
					return
				end
			end
		end
		if device then
			selected_device = device
		end
		if not selected_device then
			return
		end

		local mount_path = get_mounted_path(selected_device)
		if selected_device.uuid and mount_path then
			redirect_unmounted_tab_to_home(mount_path, true)
		end
		local success = unmount_gvfs(selected_device, eject, force)
		if success and not selected_device.uuid and mount_path then
			redirect_unmounted_tab_to_home(mount_path, true)
			-- cd to home for all tabs within the device, and then restore the tabs location
		end
	end

	---@param state_key STATE_KEY.CACHED_LOCAL_PATH_DEVICE|STATE_KEY.AUTOMOUNTS|string
	---@param jump_location string?
	---@param tab_id number?
	local function remount_keep_cwd_unchanged_action(state_key, jump_location, tab_id, hide_cant_remount_message)
		local cwd = jump_location or current_dir()
		local root_mountpoint = get_state(STATE_KEY.ROOT_MOUNTPOINT)
		if
			not cwd:match("^" .. is_literal_string(root_mountpoint) .. "(.+)$")
			and not cwd:match("^" .. is_literal_string(GVFS_ROOT_MOUNTPOINT_FILE) .. "(.+)$")
		then
			return nil
		end

		local devices = list_gvfs_device()
		local current_tab_device = get_device_from_local_path(cwd, state_key, devices)
		if not current_tab_device then
			info(NOTIFY_MSG.DEVICE_IS_DISCONNECTED)
			return
		end
		if is_mounted(current_tab_device) then
			if not hide_cant_remount_message then
				info(NOTIFY_MSG.CANT_REMOUNT_DEVICE, current_tab_device.name)
			end
			return current_tab_device
		end
		local tabs = save_tab_hovered()
		local saved_matched_tabs = {}
		-- cd to home for all tabs within the device, and then restore the tabs location
		if state_key == STATE_KEY.CACHED_LOCAL_PATH_DEVICE then
			for _, tab in ipairs(tabs) do
				local tab_device = get_device_from_local_path(tostring(tab.cwd), state_key, devices)
				if tab_device and tab_device.name == current_tab_device.name then
					table.insert(saved_matched_tabs, tab)
					ya.emit("cd", {
						root_mountpoint,
						tab = tab.id,
						raw = true,
					})
				end
			end
		end
		mount_action({ jump = false, device = current_tab_device })
		if state_key == STATE_KEY.CACHED_LOCAL_PATH_DEVICE then
			for _, tab in ipairs(saved_matched_tabs) do
				ya.emit("cd", {
					tostring(tab.cwd),
					tab = tab.id,
					raw = true,
				})
			end
		else
			if jump_location then
				local jump_location_cha, _ = fs.cha(Url(jump_location))
				ya.emit((jump_location_cha and jump_location_cha.is_dir) and "cd" or "reveal", {
					tostring(jump_location),
					no_dummy = true,
					raw = true,
					tab = tab_id,
				})
			end
		end
		return current_tab_device
	end

	local save_automount_devices = function()
		local automounts = get_state(STATE_KEY.AUTOMOUNTS)

		local save_path = Url(get_state(STATE_KEY.SAVE_PATH_AUTOMOUNTS))
		-- create parent directories
		local save_path_created, err_create = fs.create("dir_all", save_path.parent)

		if err_create then
			error(NOTIFY_MSG.CANT_CREATE_SAVE_FOLDER, tostring(save_path.parent))
		end

		-- save mounts to file
		if save_path_created then
			local _, err_write = fs.write(save_path, ya.json_encode(hex_encode_table(automounts)))
			if err_write then
				error(NOTIFY_MSG.CANT_SAVE_DEVICES, tostring(save_path))
			end
		end

		-- trigger update to other instances
		broadcast(PUBSUB_KIND.automounts_changed, hex_encode_table(automounts))
	end

	local save_mounts = function()
		local mounts = get_state(STATE_KEY.MOUNTS)
		local mounts_to_save = {}
		for idx = #mounts, 1, -1 do
			if mounts[idx].is_manually_added then
				-- save name, uri, scheme, is_manually_added
				table.insert(mounts_to_save, 1, {
					name = mounts[idx].name,
					uri = mounts[idx].uri,
					scheme = mounts[idx].scheme,
					is_manually_added = mounts[idx].is_manually_added,
				})
			end
		end

		local save_path = Url(get_state(STATE_KEY.SAVE_PATH))
		-- create parent directories
		local save_path_created, err_create = fs.create("dir_all", save_path.parent)

		if err_create then
			error(NOTIFY_MSG.CANT_CREATE_SAVE_FOLDER, tostring(save_path.parent))
		end

		-- save mounts to file
		if save_path_created then
			local _, err_write = fs.write(save_path, ya.json_encode(hex_encode_table(mounts)))
			if err_write then
				error(NOTIFY_MSG.CANT_SAVE_DEVICES, tostring(save_path))
			end
		end

		-- trigger update to other instances
		broadcast(PUBSUB_KIND.mounts_changed, hex_encode_table(mounts))
	end

	local read_hex_decoded_file_content = function(save_path)
		local file = io.open(save_path, "r")
		if file == nil then
			return {}
		end
		local encoded_data = file:read("*all")
		file:close()
		return hex_decode_table(ya.json_decode(encoded_data))
	end

	---@param is_edit boolean?
	local function add_or_edit_mount_action(is_edit)
		---@type any
		local mount = {
			is_manually_added = true,
		}

		local selected_idx = nil

		if is_edit then
			local mounts = get_state(STATE_KEY.MOUNTS)
			if #mounts == 0 then
				info(NOTIFY_MSG.LIST_MOUNTS_EMPTY)
				return
			end
			selected_idx = select_device_which_key(mounts)
			if not selected_idx then
				return
			end
			mount = tbl_deep_clone(mounts[selected_idx])
		end

		mount.uri, _ = show_input("Enter mount URI:", false, mount.uri)
		if mount.uri == nil then
			return
		end
		mount.uri = mount.uri:gsub("^%s*(.-)%s*$", "%1")
		if mount.uri == nil then
			return
		elseif mount.uri == "" then
			error(NOTIFY_MSG.URI_CANT_BE_EMPTY)
		end
		mount.uri = mount.uri:gsub("/$", "")
		-- sftp://test@192.168.1.2
		-- ftp://huyhoang@192.168.1.2:9999/
		local _scheme, uri = string.match(mount.uri, "([^:]+)://(.+)")
		local scheme
		if not _scheme or not uri then
			error(NOTIFY_MSG.URI_IS_INVALID)
			return
		end
		for _, value in pairs(SCHEME) do
			if _scheme == value and value ~= SCHEME.FILE then
				scheme = value
			end
		end

		mount.scheme = scheme
		if not scheme then
			error(NOTIFY_MSG.UNSUPPORTED_SCHEME, tostring(_scheme))
			return
		end
		if scheme == SCHEME.GOOGLE_DRIVE or scheme == SCHEME.ONE_DRIVE then
			error(NOTIFY_MSG.UNSUPPORTED_MANUALLY_MOUNT_SCHEME, tostring(_scheme))
			return
		end
		if scheme == SCHEME.SMB then
			mount.service_domain = mount.uri:match("^smb://([^;]+);")
			if not mount.service_domain then
				mount.service_domain, _ = show_input("Enter SMB domain:", false, "WORKGROUP")
			end
			if not mount.service_domain then
				return
			end
		end
		mount.name, _ = show_input("Enter display name:", false, mount.name or uri)

		if mount.name == nil then
			return
		end

		if mount.name == "" or not mount.name then
			error(NOTIFY_MSG.DISPLAY_NAME_CANT_BE_EMPTY)
			return
		end

		local mounts = get_state(STATE_KEY.MOUNTS)
		if selected_idx then
			if is_mounted(mounts[selected_idx]) then
				unmount_action(mounts[selected_idx], false, true)
			end
			if mount.uri ~= mounts[selected_idx].uri then
				local old_scheme, old_domain, old_user, _, old_prefix, old_port, old_service_domain =
					extract_info_from_uri(mounts[selected_idx].uri)
				if old_domain and old_scheme and is_secret_vault_available(true) then
					clear_password(
						old_scheme,
						old_user,
						old_domain,
						old_prefix,
						old_port,
						old_service_domain or mounts[selected_idx].service_domain
					)
				end
			end
			mounts[selected_idx] = mount
			info(NOTIFY_MSG.UPDATED_MOUNT_URI, mount.name)
		else
			table.insert(mounts, mount)
			info(NOTIFY_MSG.ADDED_MOUNT_URI, mount.name)
		end
		set_state(STATE_KEY.MOUNTS, mounts)
		save_mounts()
	end

	local function load_gdrive_folder_action()
		if
			get_state(STATE_KEY.TASKS_LOAD_GDRIVE_FOLDER_RUNNING)
			or not get_state(STATE_KEY.TASKS_LOAD_GDRIVE_FOLDER)
			or #get_state(STATE_KEY.TASKS_LOAD_GDRIVE_FOLDER) == 0
		then
			return
		end
		set_state(STATE_KEY.TASKS_LOAD_GDRIVE_FOLDER_RUNNING, true)
		local data = dequeue_task(STATE_KEY.TASKS_LOAD_GDRIVE_FOLDER)
		local folder_to_load_raw = data.folder_to_load
		local self_load = data.self_load
		local folder_to_load = Url(folder_to_load_raw)

		local gdrive_mountpoint_children_info = get_gdrive_children_folder_info(folder_to_load_raw)
		if gdrive_mountpoint_children_info then
			display_virtual_children(folder_to_load, gdrive_mountpoint_children_info)
		end
		-- TODO: parent
		if self_load then
			-- ya.sleep(0.5)
			-- if folder_to_load.parent and folder_to_load.parent.parent then
			-- 	local gdrive_children_info_parents = get_gdrive_children_folder_info(folder_to_load.parent.parent)
			-- 	if gdrive_children_info_parents then
			-- 		display_virtual_children(folder_to_load.parent.parent, gdrive_children_info_parents)
			-- 	end
			-- end
			-- TODO: Load preview
			-- ya.sleep(0.5)
			-- local hovered_folder_cwd = current_hovered_folder_cwd()
			-- if hovered_folder_cwd then
			-- 	local gdrive_children_info_parents = get_gdrive_children_folder_info(hovered_folder_cwd)
			-- 	if gdrive_children_info_parents then
			-- 		display_virtual_children(hovered_folder_cwd, gdrive_children_info_parents)
			-- 	end
			-- end
		end
		-- ya.sleep(0.5)
		set_state(STATE_KEY.TASKS_LOAD_GDRIVE_FOLDER_RUNNING, false)
		load_gdrive_folder_action()
	end

	local function cache_local_path_device_action(local_path)
		local device_matched = get_device_from_local_path(local_path, STATE_KEY.CACHED_LOCAL_PATH_DEVICE)
		if device_matched then
			set_state_table(STATE_KEY.CACHED_LOCAL_PATH_DEVICE, local_path, device_matched)
		end
	end

	---@param enabled boolean?
	local function toggle_automount_when_cd_action(enabled)
		local hovered_path = get_hovered_path()
		local is_virtual = Url(hovered_path).scheme and Url(hovered_path).scheme.is_virtual
		if is_virtual then
			return
		end
		local local_path = hovered_path:match("^" .. is_literal_string(get_state(STATE_KEY.ROOT_MOUNTPOINT)) .. "/[^/]+")
			or hovered_path:match("^" .. is_literal_string(GVFS_ROOT_MOUNTPOINT_FILE) .. "/[^/]+")
		if local_path then
			if not enabled then
				set_state_table(STATE_KEY.AUTOMOUNTS, local_path, nil)
			else
				local device_matched = get_device_from_local_path(local_path, STATE_KEY.AUTOMOUNTS)
				if device_matched then
					if device_matched.mounts and #device_matched.mounts > 0 and not can_device_umount(device_matched) then
						info(NOTIFY_MSG.CANT_AUTOMOUNT, device_matched.name)
						return
					end
					--
					set_state_table(STATE_KEY.AUTOMOUNTS, local_path, device_matched)
				end
			end
			info(NOTIFY_MSG.AUTOMOUNT_WHEN_CD_STATE, enabled and "Enabled" or "Disabled", tostring(local_path))
			save_automount_devices()
		end
	end
	local function remove_mount_action()
		local mounts = get_state(STATE_KEY.MOUNTS)
		if #mounts == 0 then
			info(NOTIFY_MSG.LIST_MOUNTS_EMPTY)
			return
		end

		local selected_idx = select_device_which_key(mounts)
		if not selected_idx then
			return
		end

		local mount = mounts[selected_idx]
		if not mount then
			return
		end

		if is_mounted(mount) then
			unmount_action(mount, false, true)
		end
		-- run_command("gio", { "mount", "-u", mount.uri })
		local old_scheme, old_domain, old_user, _, old_prefix, old_port, old_service_domain =
			extract_info_from_uri(mounts[selected_idx].uri)
		if old_domain and old_scheme and is_secret_vault_available(true) then
			clear_password(
				old_scheme,
				old_user,
				old_domain,
				old_prefix,
				old_port,
				old_service_domain or mount.service_domain
			)
		end
		local removed_mount = table.remove(mounts, selected_idx)
		set_state(STATE_KEY.MOUNTS, mounts)
		info(NOTIFY_MSG.REMOVED_MOUNT_URI, removed_mount.name)
		save_mounts()
	end

	---setup function in files/init.lua
	---@param opts {}
	function M:setup(opts)
		local st = _state

		if opts and opts.key_grip then
			st[STATE_KEY.KEY_GRIP] = opts.key_grip
		end
		st[STATE_KEY.INPUT_POSITION] = (opts and type(opts.input_position) == "table") and opts.input_position
			or { "top-center", y = 3, w = 60 }

		if opts and opts.save_password_autoconfirm == true then
			st[STATE_KEY.SAVE_PASSWORD_AUTOCONFIRM] = true
		end
		if opts and opts.password_vault then
			st[STATE_KEY.PASSWORD_VAULT] = (
				opts and (opts.password_vault == PASSWORD_VAULT.KEYRING or opts.password_vault == PASSWORD_VAULT.PASS)
			) and opts.password_vault
		else
			-- TODO: REMOVE: backwards compatibility
			if opts and opts.enabled_keyring == true then
				st[STATE_KEY.PASSWORD_VAULT] = PASSWORD_VAULT.KEYRING
			end
		end

		if opts and opts.which_keys and type(opts.which_keys) == "string" then
			st[STATE_KEY.WHICH_KEYS] = opts.which_keys
		end
		local save_path = os.getenv("HOME") .. "/.config/files/gvfs.private"
		if type(opts) == "table" then
			save_path = opts.save_path or save_path
		end

		local save_path_automounts = os.getenv("HOME") .. "/.config/files/gvfs_automounts.private"
		if type(opts) == "table" then
			save_path_automounts = opts.save_path_automounts or save_path_automounts
		end
		st[STATE_KEY.SAVE_PATH] = save_path
		st[STATE_KEY.SAVE_PATH_AUTOMOUNTS] = save_path_automounts

		-- NOTE: Use pathJoin to avoid double slashes and end with a slash
		if opts and opts.root_mountpoint and type(opts.root_mountpoint) == "string" then
			st[STATE_KEY.ROOT_MOUNTPOINT] = pathJoin(opts.root_mountpoint)
		else
			st[STATE_KEY.ROOT_MOUNTPOINT] = pathJoin(GVFS_ROOT_MOUNTPOINT)
		end
		st[STATE_KEY.BLACKLIST_DEVICES] = (opts and opts.blacklist_devices and type(opts.blacklist_devices) == "table")
				and opts.blacklist_devices
			or {}

		st[STATE_KEY.MOUNTS] = read_hex_decoded_file_content(get_state(STATE_KEY.SAVE_PATH))
		st[STATE_KEY.AUTOMOUNTS] = read_hex_decoded_file_content(get_state(STATE_KEY.SAVE_PATH_AUTOMOUNTS)) or {}

		st[STATE_KEY.CACHED_LOCAL_PATH_DEVICE] = {}

		ps.sub(PUBSUB_KIND.cd, function(payload)
			local cwd = cx.active.current.cwd
			if not cwd then
				return
			end

			local cwd_raw = tostring(cwd)
			if
				cwd_raw:match(
					"^" .. is_literal_string(get_state(STATE_KEY.ROOT_MOUNTPOINT) .. "/google-drive:host=gmail.com")
				)
			then
				enqueue_task(STATE_KEY.TASKS_LOAD_GDRIVE_FOLDER, { folder_to_load = cwd_raw, self_load = true })
				local args = ya.quote(ACTION.LOAD_GDRIVE_FOLDER)
				ya.emit("plugin", {
					self._id,
					args,
				})
			end
			local local_path = cwd_raw:match("^" .. is_literal_string(st[STATE_KEY.ROOT_MOUNTPOINT]) .. "/[^/]+")
				or cwd_raw:match("^" .. is_literal_string(GVFS_ROOT_MOUNTPOINT_FILE) .. "/[^/]+")

			if local_path then
				if not st[STATE_KEY.CACHED_LOCAL_PATH_DEVICE][local_path] then
					local args = ya.quote(ACTION.CACHE_LOCAL_PATH_DEVICE) .. " " .. ya.quote(local_path)
					ya.emit("plugin", {
						self._id,
						args,
					})
				end
				if st[STATE_KEY.AUTOMOUNTS][local_path] and not st[STATE_KEY.AUTOMOUNTS][local_path].locked_automount then
					st[STATE_KEY.AUTOMOUNTS][local_path].locked_automount = true
					local args = ya.quote(ACTION.MOUNT_THEN_JUMP_SUBFOLDER)
						.. " "
						.. ya.quote(cwd_raw)
						.. " "
						.. ya.quote(local_path)
						.. " "
						.. ya.quote(payload.tab)
					ya.emit("plugin", {
						self._id,
						args,
					})
				end
			end
		end)

		-- ps.sub(PUBSUB_KIND.hover, function()
		-- 	local cwd = current_hovered_folder_cwd()
		-- 	if not cwd then
		-- 		return
		-- 	end
		-- 	local cwd_raw = tostring(cwd)
		-- 	if
		-- 		cwd_raw:match(
		-- 			"^" .. is_literal_string(get_state(STATE_KEY.ROOT_MOUNTPOINT) .. "/google-drive:host=gmail.com")
		-- 		)
		-- 	then
		-- 		enqueue_task(STATE_KEY.TASKS_LOAD_GDRIVE_FOLDER, { folder_to_load = cwd_raw, self_load = false })
		-- 		local args = ya.quote(ACTION.LOAD_GDRIVE_FOLDER)
		-- 		ya.emit("plugin", {
		-- 			self._id,
		-- 			args,
		-- 		})
		-- 	end
		-- end)
		ps.sub_remote(PUBSUB_KIND.mounts_changed, function(mounts)
			set_state(STATE_KEY.MOUNTS, hex_decode_table(mounts))
		end)

		ps.sub_remote(PUBSUB_KIND.automounts_changed, function(automounts)
			set_state(STATE_KEY.AUTOMOUNTS, hex_decode_table(automounts))
		end)

		ps.sub_remote(PUBSUB_KIND.unmounted, function(unmounted_url)
			redirect_unmounted_tab_to_home(hex_decode(unmounted_url))
		end)

		-- Detect phones, tablets, cameras and other portable devices (Android
		-- MTP, PTP/gphoto2, iOS AFC) as soon as they are connected, mount them
		-- through gvfs and open the mount in a new tab.
		if not (type(opts) == "table" and opts.auto_mount_mtp == false) and not st[STATE_KEY.AUTO_MOUNT_STARTED] then
			st[STATE_KEY.AUTO_MOUNT_STARTED] = true
			local auto_mount_schemes = {
				[SCHEME.MTP] = true,
				[SCHEME.GPHOTO2] = true,
				[SCHEME.AFC] = true,
			}

			local function device_key(device)
				if device.uri and device.uri ~= "" then
					return device.uri
				elseif device.bus and device.device then
					return tostring(device.scheme) .. ":" .. tostring(device.bus) .. ":" .. tostring(device.device)
				end
				return device.name
			end

			ya.async(function()
				local seen = {}
				local failed_at = {}
				local retry_delay = 10
				while true do
					if is_cmd_exist("gio") and is_in_dbus_session() then
						local found = {}
						local now = os.time()
						for _, device in ipairs(list_gvfs_device()) do
							if auto_mount_schemes[device.scheme] then
								local key = device_key(device)
								if key and not found[key] then
									found[key] = true
									if not seen[key] and (not failed_at[key] or now - failed_at[key] >= retry_delay) then
										local path
										if is_mounted(device) then
											path = get_mounted_path(device)
										elseif mount_device({ device = device, quiet = true, max_retry = 0 }) then
											path = get_mounted_path(device)
										end
										if path then
											seen[key] = true
											failed_at[key] = nil
											ya.emit("tab_create", { path, raw = true })
										else
											failed_at[key] = now
										end
									end
								end
							end
						end
						-- Forget disconnected devices so reconnecting mounts again.
						for key in pairs(seen) do
							if not found[key] then
								seen[key] = nil
							end
						end
						for key in pairs(failed_at) do
							if not found[key] then
								failed_at[key] = nil
							end
						end
					end
					ya.sleep(3)
				end
			end)
		end
	end

	---@param job {args: unknown[], args: {jump: boolean?, eject: boolean?, force: boolean?, automount: boolean?, disabled: boolean?}}
	function M:entry(job)
		if not is_cmd_exist("gio") then
			error(NOTIFY_MSG.CMD_NOT_FOUND, "gio")
			return
		end
		-- Fallback to pass if in headless session
		if not is_in_dbus_session() then
			error(NOTIFY_MSG.HEADLESS_DETECTED)
			return
		end

		if get_state(STATE_KEY.PASSWORD_VAULT) == PASSWORD_VAULT.KEYRING then
			if not is_cmd_exist(SECRET_TOOL) then
				set_state(STATE_KEY.PASSWORD_VAULT, nil)
			end
		end
		if get_state(STATE_KEY.PASSWORD_VAULT) == PASSWORD_VAULT.PASS then
			if not is_cmd_exist(GPG_TOOL) or not is_cmd_exist(PASS_TOOL) or get_state(STATE_KEY.KEY_GRIP) == nil then
				set_state(STATE_KEY.PASSWORD_VAULT, nil)
			end
		end
		local action = job.args[1]
		-- Select a device then mount
		if action == ACTION.SELECT_THEN_MOUNT then
			local jump = job.args.jump or false
			mount_action({ jump = jump })
			-- select a device then unmount
		elseif action == ACTION.SELECT_THEN_UNMOUNT then
			local eject = job.args.eject or false
			local force = job.args.force or false
			unmount_action(nil, eject, force)
			-- remount device within current cwd
		elseif action == ACTION.REMOUNT_KEEP_CWD_UNCHANGED then
			remount_keep_cwd_unchanged_action(STATE_KEY.CACHED_LOCAL_PATH_DEVICE)
			-- select a device then go to its mounted point
		elseif action == ACTION.JUMP_TO_DEVICE then
			local automount = job.args.automount or false
			jump_to_device_mountpoint_action(nil, nil, automount)
		elseif action == ACTION.JUMP_BACK_PREV_CWD then
			jump_to_prev_cwd_action()
		elseif action == ACTION.ADD_MOUNT then
			add_or_edit_mount_action()
		elseif action == ACTION.EDIT_MOUNT then
			add_or_edit_mount_action(true)
		elseif action == ACTION.REMOVE_MOUNT then
			remove_mount_action()
		elseif action == ACTION.AUTOMOUNT_WHEN_CD then
			local enabled = not job.args.disabled
			toggle_automount_when_cd_action(enabled)

		-- NOTE: compatibility shim
		elseif action == ACTION.LOAD_GDRIVE_FOLDER then
			load_gdrive_folder_action()
		elseif action == ACTION.CACHE_LOCAL_PATH_DEVICE then
			local local_path = job.args[2]
			if fs.cha(Url(local_path)) then
				cache_local_path_device_action(local_path)
			end
		elseif action == ACTION.MOUNT_THEN_JUMP_SUBFOLDER then
			local subfolder_path = job.args[2]
			local local_path = job.args[3]
			local tab_id = job.args[4]
			local local_path_cha, _ = fs.cha(Url(local_path))
			local cached_device = get_state(STATE_KEY.AUTOMOUNTS)[local_path]
			if local_path_cha and local_path_cha.is_dir then
				-- NOTE: Skip automount
				cached_device.locked_automount = false
				set_state_table(STATE_KEY.AUTOMOUNTS, local_path, cached_device)
				return
			end
			if cached_device then
				-- Update cached device with new data
				local new_cached_device =
					remount_keep_cwd_unchanged_action(STATE_KEY.AUTOMOUNTS, subfolder_path, tab_id, true)
				if new_cached_device then
					cached_device = new_cached_device
				end
			end
			cached_device.locked_automount = false
			set_state_table(STATE_KEY.AUTOMOUNTS, local_path, cached_device)
		end
		-- TODO: compatibility shim
		(ui.render or ya.render)()
	end

	return M
end)()

-- ============================================================================
-- mount (mount.features/main.lua (+ cross.lua, sudo.lua inlined))
-- ============================================================================
mods["mount"] = (function()
	local mount_mod

	local sudo_mod = {}

	--- Verify if `sudo` is already authenticated
	--- @return boolean
	--- @return Error?
	function sudo_mod.sudo_already()
		local status, err = Command("sudo"):arg({ "--validate", "--non-interactive" }):status()
		return status and status.success or false, err
	end

	--- Run a program with `sudo` privilege
	--- @param program string
	--- @param args table
	--- @return Output? output
	--- @return Error? err
	function sudo_mod.run_with_sudo(program, args)
		local cmd = Command("sudo")
			:arg({ "--stdin", "--user", "#" .. ya.uid(), "--", program })
			:arg(args)
			:stdin(Command.PIPED)
			:stdout(Command.PIPED)
			:stderr(Command.PIPED)

		if M.sudo_already() then
			return cmd:output()
		end

		local value, event = ya.input {
			pos = { "top-center", y = 3, w = 40 },
			title = string.format("Password for `sudo %s`:", program),
			obscure = true,
		}
		if not value or event ~= 1 then
			return nil, Err("Sudo password input cancelled")
		end

		local child, err = cmd:spawn()
		if not child or err then
			return nil, err
		end

		child:write_all(value .. "\n")
		child:flush()
		local output, err = child:wait_with_output()
		if not output or err then
			return nil, err
		elseif output.status.success or M.sudo_already() then
			return output
		else
			return nil, Err("Incorrect sudo password")
		end
	end

	local cross_mod = {}

	--- @param type "mount"|"unmount"|"eject"
	--- @param partition table
	function cross_mod.operate(type, partition)
		if not partition then
			return
		elseif not partition.sub then
			return -- TODO: mount/unmount main disk
		end

		local cmd, output, err
		if ya.target_os() == "macos" then
			cmd, output, err = "diskutil", cross_mod.diskutil(type, partition.src)
		elseif ya.target_os() == "linux" then
			if type == "eject" and partition.src:match("^/dev/sr%d+") then
				cross_mod.udisksctl("unmount", partition.src)
				cmd, output, err = "eject", cross_mod.eject(partition.src)
			elseif type == "eject" then
				cross_mod.udisksctl("unmount", partition.src)
				cmd, output, err = "udisksctl", cross_mod.udisksctl("power-off", partition.src)
			else
				cmd, output, err = "udisksctl", cross_mod.udisksctl(type, partition.src)
			end
		end

		if not cmd then
			cross_mod.fail("mount.features is not currently supported on your platform")
		elseif not output then
			cross_mod.fail("Failed to spawn `%s`: %s", cmd, err)
		elseif not output.status.success then
			cross_mod.fail("Failed to %s `%s`: %s", type, partition.src, output.stderr)
		end
	end

	--- @param type "mount"|"unmount"|"eject"
	--- @param src string
	--- @return Output? output
	--- @return Error? err
	function cross_mod.diskutil(type, src) return Command("diskutil"):arg({ type, src }):output() end

	--- @param type "mount"|"unmount"|"power-off"
	--- @param src string
	--- @return Output? output
	--- @return Error? err
	function cross_mod.udisksctl(type, src)
		local args = { type, "-b", src, "--no-user-interaction" }
		local output, err = Command("udisksctl"):arg(args):output()

		if not output or err then
			return nil, err
		elseif output.stderr:find("org.freedesktop.UDisks2.Error.NotAuthorizedCanObtain", 1, true) then
			local tx, rx = table.unpack(mount_mod.permit)
			tx:send(true)
			ya.emit("which:dismiss", {})
			local output, err = sudo_mod.run_with_sudo("udisksctl", args)
			rx:recv()
			return output, err
		else
			return output
		end
	end

	--- @param src string
	--- @return Output? output
	--- @return Error? err
	function cross_mod.eject(src) return Command("eject"):arg({ "--traytoggle", src }):output() end

	function cross_mod.fail(...) ya.notify { title = "Mount", content = string.format(...), timeout = 10, level = "error" } end

	--- @since 26.5.6

	local toggle_ui = ya.sync(function(_)
		if mount_mod.children then
			Modal:children_remove(mount_mod.children)
			mount_mod.children = nil
		else
			mount_mod.children = Modal:children_add(mount_mod, 10)
		end
		ui.render()
	end)

	local subscribe = ya.sync(function()
		ps.unsub("mount")
		ps.sub("mount", function()
			-- TODO: use `ya.async()`
			ya.emit("plugin", { "features", "mount refresh" })
		end)
	end)

	local update_partitions = ya.sync(function(_, partitions)
		mount_mod.partitions = partitions
		mount_mod.cursor = math.max(0, math.min(mount_mod.cursor or 0, #mount_mod.partitions - 1))
		ui.render()
	end)

	local active_partition = ya.sync(function(_) return mount_mod.partitions[mount_mod.cursor + 1] end)

	local update_cursor = ya.sync(function(_, cursor)
		if #mount_mod.partitions == 0 then
			mount_mod.cursor = 0
		else
			mount_mod.cursor = ya.clamp(0, mount_mod.cursor + cursor, #mount_mod.partitions - 1)
		end
		ui.render()
	end)

	mount_mod = {
		keys = {
			{ on = "q", run = "quit" },
			{ on = "<Esc>", run = "quit" },
			{ on = "<Enter>", run = { "enter", "quit" } },

			{ on = "k", run = "up" },
			{ on = "j", run = "down" },
			{ on = "l", run = { "enter", "quit" } },

			{ on = "<Up>", run = "up" },
			{ on = "<Down>", run = "down" },
			{ on = "<Right>", run = { "enter", "quit" } },

			{ on = "m", run = "mount" },
			{ on = "u", run = "unmount" },
			{ on = "e", run = "eject" },
		},
		permit = table.pack(ya.chan("mpsc", 1)),
	}

	function mount_mod:new(area)
		self:layout(area)
		return self
	end

	function mount_mod:layout(area)
		local chunks = ui.Layout()
			:constraints({
				ui.Constraint.Percentage(10),
				ui.Constraint.Percentage(80),
				ui.Constraint.Percentage(10),
			})
			:split(area)

		local chunks = ui.Layout()
			:direction(ui.Layout.HORIZONTAL)
			:constraints({
				ui.Constraint.Percentage(10),
				ui.Constraint.Percentage(80),
				ui.Constraint.Percentage(10),
			})
			:split(chunks[2])

		self._area = chunks[2]
	end

	function mount_mod:entry(job)
		if job.args[1] == "refresh" then
			return update_partitions(self.obtain())
		end

		toggle_ui()
		update_partitions(self.obtain())
		subscribe()

		local tx1, rx1 = ya.chan("mpsc")
		local tx2, rx2 = ya.chan("mpsc")
		local producer = function()
			self.permit[1]:send(true)
			while true do
				self.permit[2]:recv()
				local idx = ya.which { cands = self.keys, silent = true }
				self.permit[1]:send(true)

				local cand = self.keys[idx] or { run = {} }
				for _, r in ipairs(type(cand.run) == "table" and cand.run or { cand.run }) do
					tx1:send(r)
					if r == "quit" then
						toggle_ui()
						return
					end
				end
			end
		end

		local consumer1 = function()
			repeat
				local run = rx1:recv()
				if run == "quit" then
					tx2:send(run)
					break
				elseif run == "up" then
					update_cursor(-1)
				elseif run == "down" then
					update_cursor(1)
				elseif run == "enter" then
					local active = active_partition()
					if active and active.dist then
						ya.emit("cd", { active.dist })
					end
				else
					tx2:send(run)
				end
			until not run
		end

		local consumer2 = function()
			repeat
				local run = rx2:recv()
				if run == "quit" then
					break
				elseif run == "mount" then
					cross_mod.operate("mount", active_partition())
				elseif run == "unmount" then
					cross_mod.operate("unmount", active_partition())
				elseif run == "eject" then
					cross_mod.operate("eject", active_partition())
				end
			until not run
		end

		ya.join(producer, consumer1, consumer2)
	end

	function mount_mod:reflow() return { self } end

	function mount_mod:redraw()
		local rows = {}
		for _, p in ipairs(self.partitions or {}) do
			if not p.sub then
				rows[#rows + 1] = ui.Row { p.main }
			elseif p.sub == "" then
				rows[#rows + 1] = ui.Row { p.main, p.label or "", p.dist or "", p.fstype or "" }
			else
				rows[#rows + 1] = ui.Row { "  " .. p.sub, p.label or "", p.dist or "", p.fstype or "" }
			end
		end

		return {
			ui.Clear(self._area),
			ui.Border(ui.Edge.ALL)
				:area(self._area)
				:type(ui.Border.ROUNDED)
				:style(ui.Style():fg("blue"))
				:title(ui.Line("Mount"):align(ui.Align.CENTER)),
			ui.Table(rows)
				:area(self._area:pad(ui.Pad(1, 2, 1, 2)))
				:header(ui.Row({ "Src", "Label", "Dist", "FSType" }):style(ui.Style():bold()))
				:row(self.cursor)
				:row_style(ui.Style():fg("blue"):underline())
				:widths {
					ui.Constraint.Length(20),
					ui.Constraint.Length(20),
					ui.Constraint.Percentage(70),
					ui.Constraint.Length(20),
				},
		}
	end

	function mount_mod.obtain()
		local tbl = {}
		local last
		for _, p in ipairs(fs.partitions()) do
			local main, sub = mount_mod.split(p.src)
			if main and last ~= main then
				if p.src == main then
					last, p.main, p.sub, tbl[#tbl + 1] = p.src, p.src, "", p
				else
					last, tbl[#tbl + 1] = main, { src = main, main = main, sub = "" }
				end
			end
			if sub then
				if tbl[#tbl].sub == "" and tbl[#tbl].main == main then
					tbl[#tbl].sub = nil
				end
				p.main, p.sub, tbl[#tbl + 1] = main, sub, p
			end
		end
		table.sort(mount_mod.fillin(tbl), function(a, b)
			if a.main == b.main then
				return (a.sub or "") < (b.sub or "")
			else
				return a.main > b.main
			end
		end)
		return tbl
	end

	function mount_mod.split(src)
		local pats = {
			{ "^/dev/sd[a-z]", "%d+$" }, -- /dev/sda1
			{ "^/dev/nvme%d+n%d+", "p%d+$" }, -- /dev/nvme0n1p1
			{ "^/dev/mmcblk%d+", "p%d+$" }, -- /dev/mmcblk0p1
			{ "^/dev/disk%d+", ".+$" }, -- /dev/disk1s1
			{ "^/dev/sr%d+", ".+$" }, -- /dev/sr0
			{ "^/dev/fd%d+", ".+$" }, -- /dev/fd0
			{ "^/dev/md%d+", "p%d+$" }, -- /dev/md0p1
			{ "^/dev/nbd%d+", "p%d+$" }, -- /dev/nbd0p1
			{ "^/dev/bcache%d+", "p%d+$" }, -- /dev/bcache0p1
			{ "^/dev/mapper/", ".+$" }, -- /dev/mapper/<name>
		}
		for _, p in ipairs(pats) do
			local main = src:match(p[1])
			if main then
				return main, src:sub(#main + 1):match(p[2])
			end
		end
	end

	function mount_mod.fillin(tbl)
		if ya.target_os() ~= "linux" then
			return tbl
		end

		local sources, indices = {}, {}
		for i, p in ipairs(tbl) do
			if p.sub and not p.fstype then
				sources[#sources + 1], indices[p.src] = p.src, i
			end
		end
		if #sources == 0 then
			return tbl
		end

		local output, err = Command("lsblk"):arg({ "-p", "-o", "name,fstype", "-J" }):arg(sources):output()
		if err then
			ya.dbg("Failed to fetch filesystem types for unmounted partitions: " .. err)
			return tbl
		end

		local t = ya.json_decode(output and output.stdout or "")
		for _, p in ipairs(t and t.blockdevices or {}) do
			tbl[indices[p.name]].fstype = p.fstype
		end
		return tbl
	end

	function mount_mod:click() end

	function mount_mod:scroll() end

	function mount_mod:touch() end

	return mount_mod
end)()

-- ============================================================================
-- no-status (no-status.features/main.lua)
-- ============================================================================
mods["no-status"] = (function()
	--- @since 25.2.7

	local function setup()
		local old_layout = Tab.layout

		Status.redraw = function() return {} end
		Tab.layout = function(self, ...)
			self._area = ui.Rect { x = self._area.x, y = self._area.y, w = self._area.w, h = self._area.h + 1 }
			return old_layout(self, ...)
		end
	end

	return { setup = setup }
end)()

-- ============================================================================
-- ouch (ouch.features/main.lua)
-- ============================================================================
mods["ouch"] = (function()
	local M = {}

	-- Extract the tree prefix (if any) from a line
	local function get_tree_prefix(line)
	  local _, prefix_len = line:find("─ ", 1, true)
	  if prefix_len then
	    return line:sub(1, prefix_len)
	  else
	    return ""
	  end
	end

	-- Add a filetype icon to a line
	local function line_with_icon(line)
	  line = line:gsub("[\r\n]+$", "") -- Trailing newlines mess with filetype detection

	  local tree_prefix = get_tree_prefix(line)
	  local url = line:sub(#tree_prefix + 1)
	  local file = File({
	    url = Url(url),
	    cha = Cha {
	      mode = tonumber(url:sub(-1) == "/" and "40700" or "100644", 8),
	      kind = url:sub(-1) == "/" and 1 or 0, -- Compatibility with older engines
	    }
	  })
	  local icon = th.icon:match(file)

	  if icon then
	    line =  ui.Line { tree_prefix, ui.Span(icon.text .. " "):style(icon.style), url }
	  end

	  return line
	end

	function M:peek(job)
	  local cmd = Command("ouch"):arg("l")
	  if not job.args.list_view then
	    cmd:arg("-t")
	  end
	  cmd:arg({ "-y", tostring(job.file.url) })
	      :stdout(Command.PIPED)
	      :stderr(Command.PIPED)

	  local child = cmd:spawn()
	  local limit = job.area.h
	  local archive_icon = job.args.archive_icon or "\u{1f4c1} "
	  local file_name = string.match(tostring(job.file.url), ".*[/\\](.*)")
	  local lines = { string.format(" %s%s", archive_icon, file_name) }
	  local num_skip = 0
	  repeat
	    local line, event = child:read_line()
	    if event == 1 then
	      ya.err(tostring(event))
	    elseif event ~= 0 then
	      break
	    end

	    if line:find('Archive', 1, true) ~= 1 and line:find('[INFO]', 1, true) ~= 1 then
	      if num_skip >= job.skip then
	        if job.args.show_file_icons then
	          if line:find ('[ERROR]', 1, true) == 1 then
	            -- On error, disable file icons for the rest of the output
	            job.args.show_file_icons = false
	          elseif line:find ('[WARNING]', 1, true) ~= 1 then
	            -- Show icons for non-warning lines only
	            line = line_with_icon(line)
	          end
	        end

	        line = ui.Line { " ", line } -- One space padding
	        table.insert(lines, line)
	      else
	        num_skip = num_skip + 1
	      end
	    end
	  until #lines >= limit

	  child:start_kill()
	  if job.skip > 0 and #lines < limit then
	    ya.emit(
	      "peek",
	      { tostring(math.max(0, job.skip - (limit - #lines))), only_if = tostring(job.file.url), upper_bound = "" }
	    )
	  else
	    ya.preview_widget(job, { ui.Text(lines):area(job.area) })
	  end
	end

	function M:seek(job)
	  local h = cx.active.current.hovered
	  if h and h.url == job.file.url then
	    local step = math.floor(job.units * job.area.h / 10)
	    ya.emit("peek", {
	      math.max(0, cx.active.preview.skip + step),
	      only_if = tostring(job.file.url),
	    })
	  end
	end

	-- Check if file exists
	local function file_exists(name)
	  local f = io.open(name, "r")
	  if f ~= nil then
	    io.close(f)
	    return true
	  else
	    return false
	  end
	end

	-- Get the files that need to be compressed and infer a default archive name
	local get_compression_target = ya.sync(function()
	  local tab = cx.active
	  local default_name
	  local paths = {}
	  if #tab.selected == 0 then
	    if tab.current.hovered then
	      local name = tab.current.hovered.name
	      default_name = name
	      table.insert(paths, name)
	    else
	      return
	    end
	  else
	    default_name = tab.current.cwd.name
	    for _, file in pairs(tab.selected) do
	      table.insert(paths, tostring(file.url))
	    end
	    -- The compression targets are aquired, now unselect them
	    ya.emit("escape", {})
	  end
	  return paths, default_name
	end)

	local function invoke_compress_command(paths, name)
	  if name:sub(1, 1) == "-" then
	    name = "./" .. name
	  end

	  local cmd_output, err_code = Command("ouch")
	      :arg({ "c", "-y", "--" })
	      :arg(paths)
	      :arg(name)
	      :stderr(Command.PIPED)
	      :output()
	  if err_code ~= nil then
	    ya.notify({
	      title = "Failed to run ouch command",
	      content = "Status: " .. err_code,
	      timeout = 5.0,
	      level = "error",
	    })
	  elseif not cmd_output.status.success then
	    ya.notify({
	      title = "Compression failed: status code " .. cmd_output.status.code,
	      content = cmd_output.stderr,
	      timeout = 5.0,
	      level = "error",
	    })
	  end
	end

	function M:entry(job)
	  local default_fmt = job.args[1]
	  if default_fmt == nil then
	    default_fmt = "zip"
	  end

	  ya.emit("escape", { visual = true })

	  -- Get the files that need to be compressed and infer a default archive name
	  local paths, default_name = get_compression_target()

	  -- Get archive name from user
	  local output_name, name_event = ya.input({
	    title = "Create archive:",
	    value = default_name .. "." .. default_fmt,
	    pos = { "top-center", y = 3, w = 40 },
	  })
	  if name_event ~= 1 then
	    return
	  end

	  -- Get confirmation if file exists
	  if file_exists(output_name) then
	    local confirm, confirm_event = ya.input({
	      title = "Overwrite " .. output_name .. "? (y/N)",
	      pos = { "top-center", y = 3, w = 40 },
	    })
	    if not (confirm_event == 1 and confirm:lower() == "y") then
	      return
	    end
	  end

	  invoke_compress_command(paths, output_name)
	end

	return M
end)()

-- ============================================================================
-- thumbnail (thumbnail.features/main.lua)
-- ============================================================================
mods["thumbnail"] = (function()
	--- @since 25.2.26

	-- Common image extensions
	local IMAGE_EXTENSIONS = {
		jpg = true, jpeg = true, png = true, gif = true, bmp = true,
		webp = true, svg = true, ico = true, tiff = true, tif = true,
		heic = true, heif = true, avif = true, jxl = true
	}

	local function is_image_file(filename)
		local ext = filename:match("%.([^%.]+)$")
		if ext then
			return IMAGE_EXTENSIONS[ext:lower()] or false
		end
		return false
	end

	local get_image_files = ya.sync(function()
		local current_pane = cx.active.current
		local hovered_item = current_pane.hovered
		local files = current_pane.files
		local selected_items = cx.active.selected

	  -- Full URLs to image files or directories
		local target_urls = {}
		local selection_kind = nil

		-- Order of operations
		-- 1. Selections
		-- 2. Hovered if is_dir
		-- 3. Current working directory respecting filters

		if #selected_items > 0 then
			-- Something was selected
			for _, item in pairs(selected_items) do
				-- Get the Urls as strings to selected items
				table.insert(target_urls, tostring(item))
				selection_kind = "selection"
			end
		elseif hovered_item and hovered_item.cha.is_dir then
			-- If a directory is hovered, get string url
			table.insert(target_urls, tostring(hovered_item.url))
				selection_kind = "hover"
		else
			-- Get all image files from the current pane (respects filters)
			for _, file in ipairs(files) do
				if not file.cha.is_dir then
					local filename = tostring(file.url)
					if is_image_file(filename) then
						table.insert(target_urls, filename)
					end
				end
			end
			selection_kind = "folder"
		end

		return target_urls, selection_kind
	end)

	return {
		entry = function()
			ya.mgr_emit("escape", { visual = true })

			local image_files, selection_kind = get_image_files()

			if #image_files == 0 then
				return ya.notify({
					title = "Swayimg Gallery",
					content = "No image files found in the " .. selection_kind,
					level = "warn",
					timeout = 5,
				})
			end

			-- Build command with all filtered image files
			local cmd = Command("swayimg"):arg("--gallery")
			for _, image_file in ipairs(image_files) do
				cmd = cmd:arg(image_file)
			end

			local status, err = cmd:spawn():wait()

			if not status or not status.success then
				ya.notify({
					title = "Swayimg Gallery",
					content = string.format("Failed to open gallery: %s", status and status.code or err),
					level = "error",
					timeout = 5,
				})
			end
		end,
	}
end)()

-- ============================================================================
-- ucp (ucp.features/main.lua)
-- ============================================================================
mods["ucp"] = (function()
	--[[
	================================================================================
	UNIVERSAL COPY PASTE PLUGIN FOR FILES
	================================================================================

	Contents:

	- Helpers
	- Entry
	- Copy
	- Paste Images
	- Paste List
	- Paste Text To File
	- Paste Entry


	USAGE:
	- Copy: plugin ucp copy [notify]
	- Paste: plugin ucp paste [notify]

	[notify] is optional and will show a notification when the action is successful or failed.

	              ┌─────────────────┐
	              │ M:paste_entry() │
	              └─────────────────┘
	                      │
	                      ∨
	              ┌─────────────────┐           ┌─────────────────┐           ┌─────────────────┐
	              │     check_y()   │           │                 │           │                 │
	              │                 │           │                 │           │                 │
	              │  Does files have │    YES    │  Are these      │    YES    │  Paste using    │
	              │  yanked files   │──────────>│  files cut? 	  │──────────>│  native files    │
	              │  in app state?  │           │                 │           │  command        │
	              │                 │           │                 │           │                 │
	              │                 │           │                 │           │       END       │
	              └─────────────────┘           └─────────────────┘           └─────────────────┘
	                      │                              │
	                NO    │                              │ NO
	                      ∨                              ∨
	              ┌─────────────────┐           ┌─────────────────┐
	           	  │  				│	     handle_file_list_paste()
	              │ Able to extract │           │                 │
	              │ file list from  │    YES    │ Check for       │
	              │ text/uri-list   │──────────>│ collisions and  │
	              │ or              │           │ paste using fs  │
	              │ code/file-list? │           │                 │
	              │ 				│           │       END       │
	              └─────────────────┘           └─────────────────┘
	                      │
	                NO    │
	                      ∨
	              ┌─────────────────┐           ┌─────────────────┐
	         	  │ 				│	        handle_image_paste()
	              │                 │           │                 │
	              │  Clipboard has  │    YES    │ Determines image│
	              │  mimetype       │──────────>│ format and      │
	              │  image/*?       │           │ assigns timestamp
	              │                 │           │ before pasting  │
	              │                 │           │ to file     END │
	              └─────────────────┘           └─────────────────┘
	                      │
	                NO    │
	                      ∨
	              ┌─────────────────┐           ┌─────────────────┐
	              │                 │           handle_text_paste()
	              │                 │           │                 │
	              │  Clipboard has  │    YES    │ Suggest pasting │
	              │  any text?      │──────────>│ into new file   │
	              │                 │           │                 │
	              │                 │           │                 │
	              │                 │           │       END       │
	              └─────────────────┘           └─────────────────┘
	                      │
	                NO    │
	                      ∨
	              ┌─────────────────┐
	              │ Display:        │
	              │ Clipboard does  │
	              │ not contain any │
	              │ supported       │
	              │ mimetypes  END  │
	              └─────────────────┘

	================================================================================
	]]

	local M = {}
	local PackageName = "ucp"

	--==============================================================================
	-- Helpers BEGIN
	--==============================================================================

	---@enum STATE
	local STATE = {
		INPUT_POSITION = "input_position",
		OVERWRITE_CONFIRM_POSITION = "overwrite_confirm_position",
		HIDE_NOTIFY = "hide_notify",
	}

	local _state = {}

	local set_state = ya.sync(function(_, key, value)
		_state[key] = value
	end)

	local get_state = ya.sync(function(_, key)
		return _state[key]
	end)

	local function warn(s, ...)
		if get_state(STATE.HIDE_NOTIFY) then
			return
		end
		ya.notify({ title = PackageName, content = string.format(s, ...), timeout = 3, level = "warn" })
	end

	--==============================================================================
	-- Helpers END
	--==============================================================================

	--==============================================================================
	-- Entry BEGIN
	--==============================================================================

	function M:entry(job)
		local action = job.args[1]

		ya.dbg("Action", tostring(action), table.concat(job.args or {}, ", "))

		if not action then
			ya.err("No action, defaulting to paste")
			return M:paste_entry(job)
		end

		if action == "copy" then
			ya.dbg("Calling copy_entry")
			return M:copy_entry(job)
		elseif action == "paste" then
			ya.dbg("Calling paste_entry")
			return M:paste_entry(job)
		else
			warn("Unknown action, requires copy or paste argument")
			return
		end
	end

	function M:setup(opts)
		if opts and opts.hide_notify and type(opts.hide_notify) == "boolean" then
			set_state(STATE.HIDE_NOTIFY, opts.hide_notify)
		else
			set_state(STATE.HIDE_NOTIFY, false)
		end
		if opts and opts.input_position and type(opts.input_position) == "table" then
			set_state(STATE.INPUT_POSITION, opts.input_position)
		else
			set_state(STATE.INPUT_POSITION, { "center", w = 70 })
		end
		if opts and opts.overwrite_confirm_position and type(opts.overwrite_confirm_position) == "table" then
			set_state(STATE.OVERWRITE_CONFIRM_POSITION, opts.overwrite_confirm_position)
		else
			set_state(STATE.OVERWRITE_CONFIRM_POSITION, { "center", w = 70, h = 10 })
		end
	end

	--==============================================================================
	-- Entry END
	--==============================================================================

	--==============================================================================
	-- Copy BEGIN
	--==============================================================================

	-- Get selected or hovered files using ya.sync
	local selected_or_hovered = ya.sync(function()
		local tab, paths = cx.active, {}
		for _, u in pairs(tab.selected) do
			paths[#paths + 1] = tostring(u.url)
		end
		if #paths == 0 and tab.current.hovered then
			paths[1] = tostring(tab.current.hovered.url)
		end
		return paths
	end)

	-- Entry function for copying selected files to clipboard
	function M:copy_entry(job)
		ya.dbg("copy_entry called")

		local show_notify = false
		for _, arg in ipairs(job.args or {}) do
			if arg == "notify" then
				show_notify = true
				break
			end
		end

		--support for visual mode, we call it escape before selected_or_hovered, so all files become available in tab.selected
		ya.emit("escape", { visual = true })

		-- Get selected or hovered files first
		local urls = selected_or_hovered()
		ya.dbg("urls:", table.concat(urls, ", "))
		ya.dbg("urls length:", #urls)

		if #urls == 0 then
			if show_notify then
				ya.warn("No file selected")
			end
			return
		end

		-- Call yank to highlight selected files for visual feedback
		ya.emit("yank", {})

		-- Format the URLs for `text/uri-list` specification
		local function encode_uri(uri)
			return uri:gsub("([^%w%-%._~:/])", function(c)
				return string.format("%%%02X", string.byte(c))
			end)
		end

		local file_list_formatted = ""
		for _, path in ipairs(urls) do
			-- Each file path must be URI-encoded and prefixed with "file://"
			file_list_formatted = file_list_formatted .. "file://" .. encode_uri(path) .. "\r\n"
		end

		ya.dbg("file_list_formatted: %s", file_list_formatted)

		-- Try different clipboard commands based on platform
		local status, err = nil, nil

		-- Try wl-copy first (Wayland) with text/uri-list target
		ya.dbg("Attempting wl-copy with text/uri-list target...")
		status, err = Command("wl-copy"):arg("--type"):arg("text/uri-list"):arg(file_list_formatted):spawn():wait()
		ya.dbg(
			"wl-copy text/uri-list result: status=%s, err=%s",
			status and tostring(status.success) or "nil",
			err or "nil"
		)

		-- If wl-copy fails, try pbcopy (macOS)
		if not status or not status.success then
			ya.dbg("wl-copy failed, trying pbcopy...")
			-- For macOS, use the same text/uri-list format
			status, err = Command("pbcopy"):arg(file_list_formatted):spawn():wait()
			ya.dbg("pbcopy result: status=%s, err=%s", status and tostring(status.success) or "nil", err or "nil")
		end

		-- If both fail, try xclip (X11) with text/uri-list
		if not status or not status.success then
			ya.dbg("pbcopy failed, trying xclip...")
			-- xclip supports text/uri-list format
			status, err = Command("xclip")
				:arg("-selection")
				:arg("clipboard")
				:arg("-t")
				:arg("text/uri-list")
				:arg(file_list_formatted)
				:spawn()
				:wait()
			ya.dbg("xclip result: status=%s, err=%s", status and tostring(status.success) or "nil", err or "nil")
		end

		if show_notify then
			if status and status.success then
				ya.notify({
					title = PackageName,
					content = "Successfully copied the file(s) to system clipboard",
					level = "info",
					timeout = 5,
				})
			else
				ya.notify({
					title = PackageName,
					content = string.format("Could not copy selected file(s) %s", status and status.code or err),
					level = "error",
					timeout = 5,
				})
			end
		end
	end

	--==============================================================================
	-- Copy END
	--==============================================================================

	--==============================================================================
	-- Paste Helpers BEGIN
	--==============================================================================

	local function pathJoin(...)
		-- Detect OS path separator ('\' for Windows, '/' for Unix)
		local separator = package.config:sub(1, 1)
		local parts = { ... }
		local filteredParts = {}
		-- Remove empty strings or nil values
		for _, part in ipairs(parts) do
			if part and part ~= "" then
				table.insert(filteredParts, part)
			end
		end
		-- Join the remaining parts with the separator
		local path = table.concat(filteredParts, separator)
		-- Normalize any double separators (e.g., "folder//file" → "folder/file")
		path = path:gsub(separator .. "+", separator)

		return path
	end

	local get_cwd = ya.sync(function()
		return tostring(cx.active.current.cwd)
	end)

	local get_current_tab_id = ya.sync(function()
		return tostring(cx.active.id.value)
	end)

	--==============================================================================
	-- Paste Helpers END
	--==============================================================================

	--==============================================================================
	-- Paste Images BEGIN
	--==============================================================================

	-- Get all available image formats from clipboard
	local function get_clipboard_image_targets()
		-- Try macOS first
		local handle = io.popen("osascript -e 'return (clipboard info) as string' 2>/dev/null")
		if handle then
			local info = handle:read("*a")
			handle:close()

			if info and info:match("picture") then
				-- macOS has image in clipboard, return a generic image target
				-- We'll detect the actual format when getting the data
				return "image/png image/jpeg image/tiff image/gif"
			end
		end

		-- Try Linux clipboard tools
		handle = io.popen("xclip -selection clipboard -o -t TARGETS 2>/dev/null || wl-paste --list-types 2>/dev/null")
		if not handle then
			return nil
		end

		local targets = handle:read("*a")
		handle:close()

		if targets and targets:match("image/") then
			return targets
		end

		return nil
	end

	-- Detect best image format from clipboard (with priority)
	local function get_best_image_format(targets)
		if not targets then
			return nil
		end

		-- svg differs from pattern image/jpeg -> .jpeg
		if targets:match("image/svg%+xml") then
			return "svg"
			-- common pattern image/jpeg -> .jpeg
		elseif targets:match("image/") then
			local format = targets:match("image/([%w-]+)")
			if format then
				return format
			else
				-- fallback to png
				warn("Could not determine image format!")
				return "png"
			end
		end

		-- For macOS, if we detect an image but can't determine format, default to png
		if targets:match("image/png image/jpeg image/tiff image/gif") then
			return "png"
		end

		return nil
	end

	-- Get image data from clipboard
	local function get_clipboard_image_data(format)
		local mime_type = "image/" .. format
		if format == "svg" then
			mime_type = "image/svg+xml"
		end

		-- Try macOS clipboard first
		local handle = io.popen("osascript -e 'return (clipboard info) as string' 2>/dev/null")
		if handle then
			local info = handle:read("*a")
			handle:close()

			if info and info:match("picture") then
				-- macOS has image in clipboard, save it to a temporary file and read it
				local temp_file = "/tmp/files_clipboard_image." .. format
				local save_cmd = string.format(
					"osascript -e 'set the clipboard to (read (POSIX file \"%s\") as «class PNGf»)' 2>/dev/null || osascript -e 'set the clipboard to (read (POSIX file \"%s\") as «class JPEG»)' 2>/dev/null",
					temp_file,
					temp_file
				)

				-- First, try to get the image data using pbpaste with different formats
				local pbpaste_cmd =
					"pbpaste -Prefer png 2>/dev/null || pbpaste -Prefer jpeg 2>/dev/null || pbpaste 2>/dev/null"
				handle = io.popen(pbpaste_cmd)
				if handle then
					local data = handle:read("*a")
					handle:close()
					if data and #data > 0 then
						return data
					end
				end
			end
		end

		-- Try X11 clipboard (xclip)
		handle = io.popen(string.format("xclip -selection clipboard -o -t %s 2>/dev/null", mime_type))
		if handle then
			local data = handle:read("*a")
			handle:close()
			if data and #data > 0 then
				return data
			end
		end

		-- Try Wayland clipboard (wl-paste)
		handle = io.popen(string.format("wl-paste -t %s 2>/dev/null", mime_type))
		if handle then
			local data = handle:read("*a")
			handle:close()
			if data and #data > 0 then
				return data
			end
		end

		return nil
	end

	-- Handle image paste (image/ mimetype)
	function M:handle_image_paste(image_targets, no_hover, show_notify)
		-- Get best format as suggestion
		local suggested_format = get_best_image_format(image_targets)
		if not suggested_format then
			ya.err("Could not determine image format!")
			return
		end

		-- Generate a default filename with beautiful timestamp
		local timestamp = os.date("%Y-%m-%d_%H-%M-%S")
		local file_name = string.format("pasted_%s.%s", timestamp, suggested_format)

		-- Get the image data from clipboard using the detected format
		local clipboard_content = get_clipboard_image_data(suggested_format)
		if not clipboard_content or #clipboard_content == 0 then
			ya.err("Failed to get image data from clipboard!")
			return
		end

		M:save_file_with_conflict_handling(file_name, clipboard_content, no_hover, show_notify)
	end

	--==============================================================================
	-- Paste Images END
	--==============================================================================

	--==============================================================================
	-- Paste List BEGIN
	--==============================================================================
	local function escape_lua_pattern(s)
		return s:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
	end

	-- handle code/file-list clipboard mimetype
	local function handle_code_file_list_paste(content)
		ya.dbg("Found code/file-list target, attempting to read...")
		-- Try code/file-list format (VS Code and other editors)
		local code_handle = io.popen("xclip -selection clipboard -o -t code/file-list 2>/dev/null")
		if code_handle then
			local code_content = code_handle:read("*a")
			code_handle:close()

			ya.dbg("code/file-list content: %s", code_content or "empty")

			local file_paths = {}
			for file_path in code_content:gmatch("[^\r\n]+") do
				-- Handle file:// URIs
				if file_path:match("^file://") then
					-- Extract path from file:// URI and URL decode
					local path = file_path:gsub("^file://", "")
					path = path:gsub("%%(%x%x)", function(hex)
						return string.char(tonumber(hex, 16))
					end)
					table.insert(file_paths, path)
					-- Handle direct paths
				elseif file_path:match("^/") or file_path:match("^%.%/") then
					table.insert(file_paths, file_path)
				end
			end
			if #file_paths > 0 then
				ya.dbg("Found %d file paths in code/file-list", #file_paths)
				return file_paths
			end
		end
	end

	local function handle_text_uri_list_paste(content)
		ya.dbg("Found text/uri-list target as fallback, attempting to read...")
		local uri_handle = io.popen(
			"xclip -selection clipboard -o -t text/uri-list 2>/dev/null || wl-paste -t text/uri-list 2>/dev/null")
		if uri_handle then
			local uri_content = uri_handle:read("*a")
			uri_handle:close()

			ya.dbg("text/uri-list content:", uri_content or "empty")

			local file_paths = {}
			for file_path in uri_content:gmatch("file://([^\r\n]+)") do
				-- URL decode the path
				local decoded_path = file_path:gsub("%%(%x%x)", function(hex)
					return string.char(tonumber(hex, 16))
				end)
				table.insert(file_paths, decoded_path)
			end
			if #file_paths > 0 then
				ya.dbg("Found file paths in text/uri-list", #file_paths)
				return file_paths
			end
		end
	end

	-- Detect if clipboard contains file URIs and extract all paths
	local function get_clipboard_file_uris()
		-- Try macOS pbpaste first
		local handle = io.popen("pbpaste 2>/dev/null")
		if handle then
			local content = handle:read("*a")
			handle:close()

			if content and content:match("^/") then
				-- macOS pbpaste returns file paths directly when files are copied
				local file_paths = {}
				for file_path in content:gmatch("[^\r\n]+") do
					-- Only include absolute paths (starting with /)
					if file_path:match("^/") then
						table.insert(file_paths, file_path)
					end
				end
				if #file_paths > 0 then
					return file_paths
				end
			end
		end

		-- Try to get file URI from clipboard (common in Linux file managers)
		handle = io.popen("xclip -selection clipboard -o -t TARGETS 2>/dev/null || wl-paste --list-types 2>/dev/null")
		if not handle then
			return nil
		end

		local targets = handle:read("*a")
		handle:close()

		-- Check for code/file-list target specifically
		if targets and targets:match("code/file%-list") then
			return handle_code_file_list_paste(targets)
			-- Check for text/uri-list
		elseif targets and targets:match("text/uri%-list") then
			return handle_text_uri_list_paste(targets)
		end

		return nil
	end

	-- Extract filename from a full path
	local function get_filename_from_path(path)
		-- Remove trailing slashes
		path = path:gsub("/$", "")
		-- Extract filename (everything after the last separator)
		local separator = package.config:sub(1, 1)
		local filename = path:match("[^" .. separator .. "]+$")
		return filename or path
	end

	-- Recursively copy a directory and all its contents
	local function copy_directory(source_dir, target_dir, no_hover)
		-- Create target directory
		if target_dir.parent then
			fs.create("dir_all", target_dir.parent)
		end
		fs.create("dir", target_dir)

		local source_dir_escaped = tostring(source_dir):gsub("'", "'\\''")
		local source_files = io.popen("find '" .. source_dir_escaped .. "' -type f 2>/dev/null")
		if not source_files then
			return false
		end

		local success = true
		for line in source_files:lines() do
			-- Get relative path from source directory
			local rel_path = line:gsub("^" .. escape_lua_pattern(tostring(source_dir)) .. "/", "")
			local target_file_path = Url(pathJoin(tostring(target_dir), rel_path))

			-- Read source file content
			local source_content_file = io.open(line, "rb")
			if source_content_file then
				local content = source_content_file:read("*a")
				source_content_file:close()

				-- Ensure parent directories exist
				if target_file_path.parent then
					fs.create("dir_all", target_file_path.parent)
				end

				-- Write the file
				local wrote = fs.write(target_file_path, content)
				if not wrote then
					success = false
				end
			else
				success = false
			end
		end
		source_files:close()

		if success and not no_hover then
			ya.emit("reveal", { tostring(target_dir), tab = get_current_tab_id(), no_dummy = true, raw = true })
		end

		return success
	end

	-- Check if a path is a directory
	local function is_directory(path)
		local path_escaped = tostring(path):gsub("'", "'\\''")
		local check = io.popen("test -d '" .. path_escaped .. "' && echo dir || echo file 2>/dev/null")
		if check then
			local result = check:read("*a")
			check:close()
			return result:match("dir")
		end
		return false
	end

	-- Check if two paths resolve to the same location (handles symlinks and relative paths)
	local function paths_resolve_to_same(source_path, target_path)
		local source_str = tostring(source_path):gsub("'", "'\\''")
		local target_str = tostring(target_path):gsub("'", "'\\''")

		-- Use realpath to resolve both paths to their absolute, canonical forms
		local cmd = string.format("realpath '%s' 2>/dev/null", source_str)
		local source_handle = io.popen(cmd)
		local resolved_source = nil
		if source_handle then
			resolved_source = source_handle:read("*a"):gsub("%s+$", "") -- trim whitespace
			source_handle:close()
		end

		cmd = string.format("realpath '%s' 2>/dev/null", target_str)
		local target_handle = io.popen(cmd)
		local resolved_target = nil
		if target_handle then
			resolved_target = target_handle:read("*a"):gsub("%s+$", "") -- trim whitespace
			target_handle:close()
		end

		-- Compare resolved paths if both resolved successfully
		if resolved_source and resolved_target then
			return resolved_source == resolved_target
		end

		-- Fallback: simple string comparison if realpath failed
		return tostring(source_path) == tostring(target_path)
	end

	-- Handle directory collision by placing file inside directory and overwriting matching contents
	local function handle_directory_collision(dir_path, source_file_uri, source_file_content, no_hover)
		local source_filename = get_filename_from_path(source_file_uri)
		-- Place the file inside the directory
		local target_file = Url(pathJoin(tostring(dir_path), source_filename))

		-- Check if target file exists in the directory
		local exists, _ = fs.cha(target_file)
		if exists then
			-- Try to remove it (could be file or subdirectory)
			local removed, err = fs.remove("file", target_file)
			if not removed and err and tostring(err):match("Is a directory") then
				-- Target is also a directory, recursively overwrite contents
				-- Check if source is also a directory
				local source_uri_esc = tostring(source_file_uri):gsub("'", "'\\''")
				local source_dir_check = io.popen("test -d '" .. source_uri_esc .. "' && echo dir || echo file 2>/dev/null")
				if source_dir_check then
					local result = source_dir_check:read("*a")
					source_dir_check:close()

					if result:match("dir") then
						-- Both are directories, recursively overwrite contents
						local source_files = io.popen("find '" .. source_uri_esc .. "' -type f 2>/dev/null")
						if source_files then
							local success = true
							for line in source_files:lines() do
								-- Get relative path from source directory
								local rel_path = line:gsub("^" .. escape_lua_pattern(source_file_uri) .. "/", "")
								local target_file_path = Url(pathJoin(tostring(target_file), rel_path))

								-- Read source file content
								local source_content_file = io.open(line, "rb")
								if source_content_file then
									local content = source_content_file:read("*a")
									source_content_file:close()

									-- Remove existing file if it exists
									local exists_file, _ = fs.cha(target_file_path)
									if exists_file then
										fs.remove("file", target_file_path)
									end

									-- Ensure parent directories exist
									if target_file_path.parent then
										fs.create("dir_all", target_file_path.parent)
									end

									-- Write the file
									fs.write(target_file_path, content)
								else
									success = false
								end
							end
							source_files:close()
							if success and not no_hover then
								ya.emit(
									"reveal",
									{ tostring(target_file), tab = get_current_tab_id(), no_dummy = true, raw = true }
								)
							end
							return success
						end
					end
				end
				-- If source is a file trying to overwrite a directory, put file inside the directory
				if target_file.parent then
					fs.create("dir_all", target_file.parent)
				end
				fs.write(target_file, source_file_content)
				if not no_hover then
					ya.emit("reveal", { tostring(target_file), tab = get_current_tab_id(), no_dummy = true, raw = true })
				end
				return true
			elseif removed then
				-- Was a file, now removed, write the new file
				if target_file.parent then
					fs.create("dir_all", target_file.parent)
				end
				fs.write(target_file, source_file_content)
				if not no_hover then
					ya.emit("reveal", { tostring(target_file), tab = get_current_tab_id(), no_dummy = true, raw = true })
				end
				return true
			else
				return false
			end
		else
			-- File doesn't exist in directory, just create it
			if target_file.parent then
				fs.create("dir_all", target_file.parent)
			end
			fs.write(target_file, source_file_content)
			if not no_hover then
				ya.emit("reveal", { tostring(target_file), tab = get_current_tab_id(), no_dummy = true, raw = true })
			end
			return true
		end
	end

	-- Handle file list paste (code/file-list mimetype)
	function M:handle_file_list_paste(file_uris, no_hover, show_notify)
		ya.dbg("file_uris: ", table.concat(file_uris, ", "))

		local success_count = 0

		local bulk_action = nil -- nil, "overwrite_all", "copy_all", "cancel_all"

		for i, file_uri in ipairs(file_uris) do
			-- Extract filename from the URI path
			local file_name = get_filename_from_path(file_uri)

			-- Check if source is a directory
			local is_dir = is_directory(file_uri)

			if is_dir then
				-- Handle directory copy
				local dir_path = Url(pathJoin(get_cwd(), file_name))
				local cha, _ = fs.cha(dir_path)
				if cha then
					-- Directory exists, ask user what to do (unless bulk action is set)
					local action = nil

					if bulk_action == "cancel_all" then
						-- Skip all remaining files
						break
					elseif bulk_action == "overwrite_all" then
						action = 1 -- Overwrite
					elseif bulk_action == "copy_all" then
						action = 2 -- Create copy
					else
						-- Show bottom menu with directory info
						action = ya.which({
							cands = {
								{ desc = string.format("Directory: %s", file_name), on = "|" },
								{ desc = string.format("Progress: %d/%d", i, #file_uris), on = "|" },
								{ desc = "", on = "|" },
								{ desc = "Overwrite", on = "o" },
								{ desc = "Merge contents", on = "m" },
								{ desc = "Create copy (_copy)", on = "c" },
								{ desc = "Skip directory", on = "q" },
								{ desc = "Overwrite All", on = "O" },
								{ desc = "Create copy All", on = "C" },
								{ desc = "Cancel All", on = "Q" },
							},
						})

						-- Adjust action index since first three items are info only
						if action and action > 3 then
							action = action - 3
						elseif action and action <= 3 then
							action = nil
						end

						-- Set bulk actions is selected
						if action == 4 then
							bulk_action = "overwrite_all"
							action = 1
						elseif action == 5 then
							bulk_action = "copy_all"
							action = 2
						elseif action == 6 then
							bulk_action = "cancel_all"
							break
						end
					end

					if action == 1 then -- Overwrite
						-- Check if source and destination are the same directory
						if paths_resolve_to_same(file_uri, dir_path) then
							warn("Source and destination are the same", tostring(dir_path))
							-- Skip this directory, continue with next item
						else
							-- Remove existing directory recursively using system command
							local dir_path_str = tostring(dir_path):gsub("'", "'\\''")
							local remove_cmd = io.popen("rm -rf '" .. dir_path_str .. "' 2>&1")
							if remove_cmd then
								local err_output = remove_cmd:read("*a")
								remove_cmd:close()
								-- If removal succeeded or directory didn't exist, proceed with copy
								if err_output == "" or err_output:match("No such file") then
									-- Copy the directory
									if copy_directory(file_uri, dir_path, no_hover) then
										success_count = success_count + 1
									else
										warn("Failed to overwrite directory: %s", tostring(dir_path))
									end
								else
									warn(
										"Failed to remove existing directory: %s (err: %s)",
										tostring(dir_path),
										err_output
									)
								end
							else
								-- Try fs.remove as fallback
								local removed, err = fs.remove("dir", dir_path)
								if removed or (err and tostring(err):match("Is a directory")) then
									if copy_directory(file_uri, dir_path, no_hover) then
										success_count = success_count + 1
									else
										warn("Failed to overwrite directory: %s", tostring(dir_path))
									end
								else
									warn(
										"Failed to remove existing directory: %s (err: %s)",
										tostring(dir_path),
										tostring(err)
									)
								end
							end
						end
					elseif action == 2 then -- Merge
						-- Simply copy into existing directory without deleting it
						if copy_directory(file_uri, dir_path, no_hover) then
							success_count = success_count + 1
						else
							warn("Failed to merge directory: %s", tostring(dir_path))
						end
					elseif action == 3 then -- Create copy
						-- Generate copy directory name with _copy suffix
						local copy_name = file_name .. "_copy"
						local copy_path = Url(pathJoin(get_cwd(), copy_name))

						if copy_directory(file_uri, copy_path, no_hover) then
							success_count = success_count + 1
						else
							warn("Failed to copy directory: %s", tostring(copy_path))
						end
					end
					-- If action == 3 (Cancel) or nil, do nothing
				else
					-- Directory doesn't exist, just copy it
					if copy_directory(file_uri, dir_path, no_hover) then
						success_count = success_count + 1
					else
						warn("Failed to copy directory: %s", file_uri)
					end
				end
			else
				-- Handle file copy
				local source_file = io.open(file_uri, "rb")
				if source_file then
					local file_content = source_file:read("*a")
					source_file:close()

					-- Save the file
					local file_path = Url(pathJoin(get_cwd(), file_name))
					local cha, _ = fs.cha(file_path)
					if cha then
						-- File exists, ask user what to do (unless bulk action is set)
						local action = nil

						if bulk_action == "cancel_all" then
							-- Skip all remaining files
							break
						elseif bulk_action == "overwrite_all" then
							action = 1 -- Overwrite
						elseif bulk_action == "copy_all" then
							action = 2 -- Create copy
						else
							-- Show bottom menu with file info in title
							action = ya.which({
								cands = {
									{ desc = string.format("File: %s", file_name), on = "|" },
									{ desc = string.format("Progress: %d/%d", i, #file_uris), on = "|" },
									{ desc = "", on = "|" },
									{ desc = "Overwrite", on = "o" },
									{ desc = "Create copy (_copy)", on = "c" },
									{ desc = "Skip file", on = "q" },
									{ desc = "Overwrite All", on = "O" },
									{ desc = "Create copy All", on = "C" },
									{ desc = "Cancel All", on = "Q" },
								},
							})

							-- Adjust action index since first three items are info only
							if action and action > 3 then
								action = action - 3
							elseif action and action <= 3 then
								action = nil
							end

							-- Set bulk actions is selected
							if action == 4 then
								bulk_action = "overwrite_all"
								action = 1
							elseif action == 5 then
								bulk_action = "copy_all"
								action = 2
							elseif action == 6 then
								bulk_action = "cancel_all"
								break
							end
						end

						if action == 1 then -- Overwrite
							-- Try to remove as file first
							local deleted_collided_item, err = fs.remove("file", file_path)
							if not deleted_collided_item then
								-- If it failed because it's a directory, handle it by overwriting contents
								if err and tostring(err):match("Is a directory") then
									local handled = handle_directory_collision(file_path, file_uri, file_content, no_hover)
									if handled then
										success_count = success_count + 1
									else
										warn("Failed to overwrite directory contents: %s", tostring(file_path))
									end
								else
									-- Try to write anyway - fs.write might handle overwrite
									local wrote, write_err = fs.write(file_path, file_content)
									if wrote then
										success_count = success_count + 1
										if not no_hover then
											ya.emit("reveal", {
												tostring(file_path),
												tab = get_current_tab_id(),
												no_dummy = true,
												raw = true,
											})
										end
									else
										warn(
											"Failed to overwrite file: %s (delete err: %s, write err: %s)",
											tostring(file_path),
											tostring(err),
											tostring(write_err)
										)
									end
								end
							else
								if file_path.parent then
									fs.create("dir_all", file_path.parent)
								end
								fs.write(file_path, file_content)
								success_count = success_count + 1
								if not no_hover then
									ya.emit(
										"reveal",
										{ tostring(file_path), tab = get_current_tab_id(), no_dummy = true, raw = true }
									)
								end
							end
						elseif action == 2 then -- Create copy
							-- Generate copy filename with simple _copy suffix
							local copy_name = file_name:gsub("(%.%w+)$", "_copy%1")
							if not copy_name:match("_copy") then
								copy_name = copy_name .. "_copy"
							end
							local copy_path = Url(pathJoin(get_cwd(), copy_name))

							if copy_path.parent then
								fs.create("dir_all", copy_path.parent)
							end
							fs.write(copy_path, file_content)
							success_count = success_count + 1
							if not no_hover then
								ya.emit(
									"reveal",
									{ tostring(copy_path), tab = get_current_tab_id(), no_dummy = true, raw = true }
								)
							end
						end
						-- If action == 3 (Cancel) or nil, do nothing
					else
						if file_path.parent then
							fs.create("dir_all", file_path.parent)
						end
						fs.write(file_path, file_content)
						success_count = success_count + 1
						if not no_hover then
							ya.emit(
								"reveal",
								{ tostring(file_path), tab = get_current_tab_id(), no_dummy = true, raw = true }
							)
						end
					end
				else
					warn("Failed to read file: %s", file_uri)
				end
			end
		end

		if success_count > 0 and show_notify then
			ya.notify({
				title = PackageName,
				content = string.format("Successfully pasted %d file(s)", success_count),
				timeout = 3,
				level = "info",
			})
		end
	end

	--==============================================================================
	-- Paste List END
	--==============================================================================

	--==============================================================================
	-- Paste Text To File BEGIN
	--==============================================================================

	local function input_file_name(default_name)
		local pos = get_state(STATE.INPUT_POSITION)
		pos = pos or { "center", w = 70 }

		local input_value, input_event = ya.input({
			title = "Paste into a new file. Enter file name:",
			value = default_name or "",
			pos = pos,
			-- TODO: compatibility shim
			position = pos,
		})
		if input_event == 1 then
			if not input_value or input_value == "" then
				warn("File name can't be empty!")
				return
			elseif input_value:match("/$") then
				warn("File name can't ends with '/'")
				return
			end
			return input_value
		end
	end

	-- Handle text paste (text/plain mimetype) - suggest creating a new file
	function M:handle_text_paste(clipboard_content, no_hover, show_notify)
		-- Prompt user for filename
		local file_name = input_file_name()
		if not file_name or file_name == "" then
			return
		end

		M:save_file_with_conflict_handling(file_name, clipboard_content, no_hover, show_notify)
	end

	-- Common function to save file with conflict handling
	function M:save_file_with_conflict_handling(file_name, clipboard_content, no_hover, show_notify)
		-- Save the file
		local file_path = Url(pathJoin(get_cwd(), file_name))
		local cha, _ = fs.cha(file_path)
		if cha then
			-- File exists, ask user what to do
			local pos = get_state(STATE.OVERWRITE_CONFIRM_POSITION)
			pos = pos or { "center", w = 80, h = 20 }

			-- Show bottom menu with file info as menu items
			local action = ya.which({
				cands = {
					{ desc = "Overwrite", on = "o" },
					{ desc = "Create copy (_copy)", on = "c" },
					{ desc = "Cancel", on = "q" },
				},
			})

			if action == 1 then -- Overwrite
				local deleted_collided_item, err = fs.remove("file", file_path)
				if not deleted_collided_item then
					-- If it failed because it's a directory, warn and return
					if err and tostring(err):match("Is a directory") then
						warn("Cannot overwrite directory with file: %s", tostring(file_path))
						return
					else
						-- Try to write anyway - fs.write might handle overwrite
						local wrote, write_err = fs.write(file_path, clipboard_content)
						if not wrote then
							warn(
								"Failed to overwrite file: %s (delete err: %s, write err: %s)",
								tostring(file_path),
								tostring(err),
								tostring(write_err)
							)
							return
						end
						if not no_hover then
							ya.emit(
								"reveal",
								{ tostring(file_path), tab = get_current_tab_id(), no_dummy = true, raw = true }
							)
						end
						if show_notify then
							ya.notify({
								title = PackageName,
								content = string.format("Overwritten: %s", file_name),
								timeout = 3,
								level = "info",
							})
						end
						return
					end
				end
				-- File was successfully deleted, now write the new content
				if file_path.parent then
					fs.create("dir_all", file_path.parent)
				end
				local wrote = fs.write(file_path, clipboard_content)
				if wrote then
					if not no_hover then
						ya.emit("reveal", { tostring(file_path), tab = get_current_tab_id(), no_dummy = true, raw = true })
					end
					if show_notify then
						ya.notify({
							title = PackageName,
							content = string.format("Overwritten: %s", file_name),
							timeout = 3,
							level = "info",
						})
					end
				else
					warn("Failed to write file after deletion: %s", tostring(file_path))
				end
			elseif action == 2 then -- Create copy
				-- Generate copy filename with simple _copy suffix
				local copy_name = file_name:gsub("(%.%w+)$", "_copy%1")
				if not copy_name:match("_copy") then
					copy_name = copy_name .. "_copy"
				end
				local copy_path = Url(pathJoin(get_cwd(), copy_name))

				if copy_path.parent then
					fs.create("dir_all", copy_path.parent)
				end
				local wrote = fs.write(copy_path, clipboard_content)
				if wrote then
					if not no_hover then
						ya.emit("reveal", { tostring(copy_path), tab = get_current_tab_id(), no_dummy = true, raw = true })
					end
					if show_notify then
						ya.notify({
							title = PackageName,
							content = string.format("Created copy: %s", copy_name),
							timeout = 3,
							level = "info",
						})
					end
				else
					warn("Failed to create copy: %s", tostring(copy_path))
				end
			end
			-- If action == 3 (Cancel) or nil, do nothing - file is not saved
		else
			-- File doesn't exist, create it
			if file_path.parent then
				fs.create("dir_all", file_path.parent)
			end
			local wrote = fs.write(file_path, clipboard_content)
			if wrote then
				if not no_hover then
					ya.emit("reveal", { tostring(file_path), tab = get_current_tab_id(), no_dummy = true, raw = true })
				end
				if show_notify then
					ya.notify({
						title = PackageName,
						content = string.format("Created: %s", file_name),
						timeout = 3,
						level = "info",
					})
				end
			else
				warn("Failed to create file: %s", tostring(file_path))
			end
		end
	end

	--==============================================================================
	-- Paste Text To File BEGIN
	--==============================================================================

	--==============================================================================
	-- Paste Entry BEGIN
	--==============================================================================

	-- get list of yanked files and if they are cut
	local yanked_info = ya.sync(function()
		local paths = {}
		for _, u in pairs(cx.yanked) do
			paths[#paths + 1] = tostring(u.url)
		end

		return paths, cx.yanked.is_cut
	end)

	-- Returns an array of mimetype strings, or nil if unavailable
	local function get_clipboard_mimetypes()
		-- Try macOS first
		local handle = io.popen("osascript -e 'return (clipboard info) as string' 2>/dev/null")
		if handle then
			local info = handle:read("*a")
			handle:close()

			if info then
				-- macOS returns different format
				-- Format: "«class PNGf», «class JPEG», picture, text" etc.
				local mimetypes = {}
				for item in info:gmatch("[^,]+") do
					local trimmed_item = item:match("^%s*(.-)%s*$") -- trim
					if trimmed_item and trimmed_item ~= "" then
						table.insert(mimetypes, trimmed_item)
					end
				end
				if #mimetypes > 0 then
					return mimetypes
				end
			end
		end

		-- Try Linux clipboard tools (xclip or wl-paste)
		handle = io.popen("xclip -selection clipboard -o -t TARGETS 2>/dev/null || wl-paste --list-types 2>/dev/null")
		if not handle then
			return nil
		end

		local targets = handle:read("*a")
		handle:close()

		if targets then
			-- Split targets by newline and return as array
			local mimetypes = {}
			for mimetype in targets:gmatch("[^\r\n]+") do
				local trimmed_mimetype = mimetype:match("^%s*(.-)%s*$") -- trim
				if trimmed_mimetype and trimmed_mimetype ~= "" then
					table.insert(mimetypes, trimmed_mimetype)
				end
			end
			if #mimetypes > 0 then
				return mimetypes
			end
		end

		return nil
	end

	-- Check if mimetypes array contains a mimetype that contains the substring
	local function has_mimetype(mimetypes, substring)
		if not mimetypes then
			return false
		end
		for _, mimetype in ipairs(mimetypes) do
			if mimetype:find(substring, 1, true) then
				return true
			end
		end
		return false
	end

	function M:paste_entry(job)
		local no_hover = job.args.no_hover == nil and false or job.args.no_hover
		local show_notify = false
		for _, arg in ipairs(job.args or {}) do
			if arg == "notify" then
				show_notify = true
				break
			end
		end

		-- 1: Check if there are yanked files in the app state
		local yanked_files, is_cut = yanked_info(job.args[1])

		if is_cut then
			-- If there are cut files, paste them using native command
			ya.emit("paste", {})
			ya.emit("unyank", {})
			return
		end

		-- Get available clipboard mimetypes and route workflow based on them
		local available_mimetypes = get_clipboard_mimetypes()
		if available_mimetypes then
			local mimetypes_display = table.concat(available_mimetypes, ", ")
			ya.dbg("Available clipboard mimetypes:", mimetypes_display)
		end

		if available_mimetypes then
			-- 2: Handle text/uri-list and code/file-list clipboard mimetype
			if
				has_mimetype(available_mimetypes, "code/file-list") or has_mimetype(available_mimetypes, "text/uri-list")
			then
				local file_uris = get_clipboard_file_uris()
				if file_uris and #file_uris > 0 then
					M:handle_file_list_paste(file_uris, no_hover, show_notify)
					ya.emit("unyank", {})
					return
				end
				if #yanked_files > 0 then
					ya.emit("paste", {})
					ya.emit("unyank", {})
					return
				end
				warn("Clipboard reports file(s), but none could be read from it")
				return
			end

			-- 3: Handle image/* mimetype
			if has_mimetype(available_mimetypes, "image/") then
				local image_targets = get_clipboard_image_targets()
				if image_targets then
					M:handle_image_paste(image_targets, no_hover, show_notify)
					ya.emit("unyank", {})
					return
				end
			end

			-- 4: Handle text/plain mimetype - suggest creating a new file
			if
				has_mimetype(available_mimetypes, "text/plain")
				or has_mimetype(available_mimetypes, "TEXT")
				or has_mimetype(available_mimetypes, "STRING")
			then
				local clipboard_content = ya.clipboard()
				if clipboard_content and clipboard_content ~= "" then
					M:handle_text_paste(clipboard_content, no_hover, show_notify)
					ya.emit("unyank", {})
					return
				end
			end
		end

		-- Fallback: Natively paste yanked files if there were any
		-- Could be useful for using files in tty
		if #yanked_files > 0 then
			ya.emit("paste", {})
			ya.emit("unyank", {})
			return
		end

		warn("Clipboard does not contain any supported mimetypes")
	end

	--==============================================================================
	-- Paste Entry END
	--==============================================================================

	return M
end)()

-- Dispatcher --------------------------------------------------------------------

for _, mod in pairs(mods) do
	if type(mod) == "table" then
		-- gvfs re-emits `plugin <self._id> <action>` internally.
		mod._id = "features"
	end
end

-- gvfs action names; when the first arg is one of these the call goes
-- straight to gvfs (its internal re-emits carry no feature name).
local GVFS_ACTIONS = {
	["select-then-mount"] = true,
	["jump-to-device"] = true,
	["jump-back-prev-cwd"] = true,
	["select-then-unmount"] = true,
	["remount-current-cwd-device"] = true,
	["add-mount"] = true,
	["edit-mount"] = true,
	["remove-mount"] = true,
	["load-gdrive-folder"] = true,
	["cache-local-path-device"] = true,
	["automount-when-cd"] = true,
	["mount-then-jump-subfolder"] = true,
}

local FEATURE_NAMES = "file-actions, gvfs, mount, no-status, ouch, thumbnail, ucp"

local M = {}

function M:entry(job)
	local which = job.args and job.args[1]

	if which and GVFS_ACTIONS[which] then
		return mods.gvfs.entry(mods.gvfs, job)
	end

	if not which then
		return ya.notify {
			title = "features",
			content = "no feature given; use one of: " .. FEATURE_NAMES,
			level = "warn",
		}
	end

	local mod = mods[which]
	if not mod then
		return ya.notify {
			title = "features",
			content = string.format("unknown feature `%s`", which),
			level = "error",
		}
	end

	table.remove(job.args, 1)

	-- An explicit method name after the feature wins (e.g. `copy_entry`);
	-- anything else is data for the feature's entry (ucp's copy/paste,
	-- mount's refresh, an archive format for ouch, ...).
	local method = job.args[1]
	if type(method) == "string" and type(mod[method]) == "function" and method ~= "entry" then
		table.remove(job.args, 1)
		return mod[method](mod, job)
	elseif type(mod.entry) == "function" then
		return mod.entry(mod, job)
	elseif type(mod.setup) == "function" then
		return mod.setup(mod)
	end
end

-- Previewer entry point (`run = "features -- ouch"` in files.toml). The
-- PeekJob carries the previewer args, so the feature name is job.args[1].
function M:peek(job)
	local which = job.args and job.args[1]
	local mod = which and mods[which]
	if not mod or type(mod.peek) ~= "function" then
		return ya.notify {
			title = "features",
			content = string.format("no peek for `%s`", tostring(which)),
			level = "error",
		}
	end
	table.remove(job.args, 1)
	return mod.peek(mod, job)
end

-- SeekJob carries no args, so it cannot name a feature; ouch is the only
-- merged feature with a seek(), so delegate to whichever defines one.
function M:seek(job)
	for _, mod in pairs(mods) do
		if type(mod.seek) == "function" then
			return mod.seek(mod, job)
		end
	end
end

-- Every merged feature that exposes setup() is initialised with the same
-- opts (gvfs, ucp, no-status). With no opts each just applies its defaults.
function M:setup(opts)
	for _, name in ipairs({ "gvfs", "ucp", "no-status" }) do
		local mod = mods[name]
		if mod and type(mod.setup) == "function" then
			mod.setup(mod, opts)
		end
	end
end

return M
