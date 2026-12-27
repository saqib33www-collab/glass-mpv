----------------------------------------------------------------
----------------- Switch script-opts config files ------------------------
---------------------------------------------------------------
-- Manual steps before use
-- Manually create a switch-opts directory under portable_config and put your source .conf files there (e.g. config1.conf, config2.conf).

-- The script-opts directory is built into mpv; no action needed.

-- switch-opts-backup.json is created automatically on first mpv launch.

-- Behavior
-- First launch: serialize all .conf files in script-opts into switch-opts-backup.json. Skipped on later launches if the file exists.
-- Key bindings:
-- Switch config: key script-message switch-opts config1.conf/xxx.conf — copy switch-opts/config1.conf to script-opts/xxx.conf.

-- Restore defaults: key script-message switch-opts default — restore all .conf files from switch-opts-backup.json.
-----------------------------------------------------

local mp = require("mp")
local utils = require("mp.utils")
------------------------------------------------------------
-- Basic settings
------------------------------------------------------------
local TAG = "[switch-opts] "
------------------------------------------------------------
-- Get mpv config directory (uses ~~ only)
------------------------------------------------------------
local function normalize_path(path)
    if type(path) ~= "string" then
        return nil
    end
    path = path:gsub("[\r\n]+$", "")
    path = path:gsub("[/\\]+$", "")
    if path == "" then
        return nil
    end
    return path
end

local function get_config_dir()
    local ok, result = pcall(
        mp.command_native,
        {"expand-path", "~~/mpv.conf"}
    )
    if not ok or type(result) ~= "string" or result == "" then
        return nil
    end
    local dir = utils.split_path(result)
    return normalize_path(dir)
end

local config_dir = get_config_dir()
if not config_dir then
    mp.msg.error(TAG .. "Could not determine mpv config directory.")
    return
end
------------------------------------------------------------
-- Directories and files
------------------------------------------------------------
local script_opts_dir = utils.join_path(config_dir, "script-opts")
local switch_opts_dir = utils.join_path(config_dir, "switch-opts")
local backup_file = utils.join_path(config_dir, "switch-opts-backup.json")
------------------------------------------------------------
-- Logging (errors only)
------------------------------------------------------------
local function error_log(message)
    mp.msg.error(TAG .. tostring(message))
end
------------------------------------------------------------
-- Check if file exists
------------------------------------------------------------
local function file_exists(path)
    local info = utils.file_info(path)
    return info ~= nil and info.is_file == true
end
------------------------------------------------------------
-- Check if directory exists
------------------------------------------------------------
local function directory_exists(path)
    local info = utils.file_info(path)
    return info ~= nil and info.is_dir == true
end
------------------------------------------------------------
-- Read file
------------------------------------------------------------
local function read_file(path)
    local file, err = io.open(path, "rb")
    if not file then
        return nil, err
    end
    local data = file:read("*a")
    file:close()
    if data == nil then
        return nil, "Could not read file"
    end
    return data
end
------------------------------------------------------------
-- Write file (atomic)
-- Write a temp file first, then replace target. On Windows os.rename
-- cannot overwrite an existing file; remove first.
------------------------------------------------------------
local function write_file(path, data)
    local tmp = path .. ".tmp"
    local file, err = io.open(tmp, "wb")
    if not file then
        return false, err
    end
    local ok, write_err = file:write(data)
    file:close()
    if not ok then
        os.remove(tmp)
        return false, write_err
    end
    if package.config:sub(1,1) == "\\" then
        os.remove(path)
    end
    local rename_ok, rename_err = os.rename(tmp, path)
    if not rename_ok then
        os.remove(tmp)
        return false, rename_err
    end
    return true
end
------------------------------------------------------------
-- 检查 .conf 文件名
------------------------------------------------------------
local function valid_conf_filename(name)
    if not name or name == "" then
        return false
    end
    if not name:lower():match("%.conf$") then
        return false
    end
    if name:find("/", 1, true) then
        return false
    end
    if name:find("\\", 1, true) then
        return false
    end
    if name:find("%.%.", 1, true) then
        return false
    end
    return true
end
------------------------------------------------------------
-- 获取目录中的所有 .conf 文件
------------------------------------------------------------
local function get_conf_files(directory)
    local files = utils.readdir(directory, "files")
    if not files then
        return {}
    end
    local result = {}
    for _, filename in ipairs(files) do
        if valid_conf_filename(filename) then
            table.insert(result, filename)
        end
    end
    table.sort(result)
    return result
end
------------------------------------------------------------
-- 备份序列化 / 反序列化
-- 格式：[名字长度]:[名字][内容长度]:[内容] 依次拼接
-- 二进制安全，不依赖换行符分隔。
------------------------------------------------------------
local function serialize(backup_table)
    local parts = {}
    for name, content in pairs(backup_table) do
        table.insert(parts,
            tostring(#name) .. ":" .. name ..
            tostring(#content) .. ":" .. content)
    end
    return table.concat(parts)
end

local function deserialize(data)
    local result = {}
    local pos = 1
    while pos <= #data do
        local colon1 = data:find(":", pos, true)
        if not colon1 then break end
        local name_len = tonumber(data:sub(pos, colon1 - 1))
        if not name_len then break end
        local name = data:sub(colon1 + 1, colon1 + name_len)
        local pos2 = colon1 + name_len + 1
        local colon2 = data:find(":", pos2, true)
        if not colon2 then break end
        local content_len = tonumber(data:sub(pos2, colon2 - 1))
        if not content_len then break end
        local content = data:sub(colon2 + 1, colon2 + content_len)
        result[name] = content
        pos = colon2 + content_len + 1
    end
    return result
end
------------------------------------------------------------
-- 首次备份
------------------------------------------------------------
local function create_initial_backup()
    if file_exists(backup_file) then
        return true
    end
    if not directory_exists(script_opts_dir) then
        error_log("script-opts directory does not exist: " .. script_opts_dir)
        return false
    end
    local files = get_conf_files(script_opts_dir)
    local backup_table = {}
    for _, filename in ipairs(files) do
        local source = utils.join_path(script_opts_dir, filename)
        local data, err = read_file(source)
        if data == nil then
            error_log("Failed to read default config: " .. source .. " : " .. tostring(err))
            return false
        end
        backup_table[filename] = data
    end
    local ok, err = write_file(backup_file, serialize(backup_table))
    if not ok then
        error_log("Failed to write backup: " .. backup_file .. " : " .. tostring(err))
        return false
    end
    return true
end
------------------------------------------------------------
-- 解析 mapping
------------------------------------------------------------
local function parse_mapping(argument)
    if not argument or argument == "" then
        return nil, nil
    end
    local separator = argument:find("/", 1, true)
    if not separator then
        return nil, nil
    end
    if argument:find("/", separator + 1, true) then
        return nil, nil
    end
    local source = argument:sub(1, separator - 1)
    local target = argument:sub(separator + 1)
    if not valid_conf_filename(source) then
        return nil, nil
    end
    if not valid_conf_filename(target) then
        return nil, nil
    end
    return source, target
end
------------------------------------------------------------
-- 验证所有 mapping
------------------------------------------------------------
local function validate_mappings(arguments)
    local mappings = {}
    local used_targets = {}
    for _, argument in ipairs(arguments) do
        local source, target = parse_mapping(argument)
        if not source then
            return nil,
                "Invalid argument: " .. tostring(argument)
                .. "\nCorrect format: source.conf/target.conf"
        end
        local source_path = utils.join_path(switch_opts_dir, source)
        if not file_exists(source_path) then
            return nil, "Not found in switch-opts: " .. source
        end
        local target_key = target:lower()
        if used_targets[target_key] then
            return nil, "Duplicate target file: " .. target
        end
        used_targets[target_key] = true
        table.insert(mappings, {
                source = source,
                target = target,
                source_path = source_path,
                target_path = utils.join_path(script_opts_dir, target)
            })
    end
    if #mappings == 0 then
        return nil, "No config specified."
    end
    return mappings
end
------------------------------------------------------------
-- Reload 相关；reload‑menu 为第三方 mpv‑menu 脚本消息，非 mpv 内置
------------------------------------------------------------
local function reload_all_scripts()
    pcall(function()
        mp.commandv('script-message-to', 'menu', 'reload-menu')
    end)
    return true
end
------------------------------------------------------------
-- 恢复默认配置
------------------------------------------------------------
local function restore_default()
    if not file_exists(backup_file) then
        error_log("Initial backup not found: " .. backup_file)
        mp.osd_message("switch-opts\nNo data", 4)
        return
    end
    local data, err = read_file(backup_file)
    if data == nil then
        error_log("Failed to read backup: " .. backup_file .. " : " .. tostring(err))
        mp.osd_message("switch-opts\nNo data", 4)
        return
    end
    local backup_table = deserialize(data)
    local count = 0
    for filename, content in pairs(backup_table) do
        local destination = utils.join_path(script_opts_dir, filename)
        local ok, werr = write_file(destination, content)
        if not ok then
            error_log("Failed to restore: " .. destination .. " : " .. tostring(werr))
            return
        end
        count = count + 1
    end
    if count == 0 then
        mp.osd_message("switch-opts\nNo data", 4)
        return
    end
    reload_all_scripts()
end
------------------------------------------------------------
-- 切换配置
------------------------------------------------------------
local function switch_configs(arguments)
    if #arguments == 0 then
        mp.osd_message("switch-opts\nNo config specified", 3)
        return
    end
    if #arguments == 1 and arguments[1]:lower() == "default" then
        restore_default()
        return
    end
    for _, argument in ipairs(arguments) do
        if argument:lower() == "default" then
            mp.osd_message("switch-opts\ndefault cannot be used with other configs", 4)
            return
        end
    end
    local mappings, validation_error = validate_mappings(arguments)
    if not mappings then
        error_log(validation_error)
        mp.osd_message("switch-opts\n" .. validation_error, 4)
        return
    end
    for _, item in ipairs(mappings) do
        local data, err = read_file(item.source_path)
        if data == nil then
            error_log("Failed to read: " .. item.source_path .. " : " .. tostring(err))
            return
        end
        item.data = data
    end
    for _, item in ipairs(mappings) do
        local ok, err = write_file(item.target_path, item.data)
        if not ok then
            error_log("Failed to write: " .. item.target_path .. " : " .. tostring(err))
            return
        end
    end
    reload_all_scripts()
    local lines = { "switch-opts"}
    for _, item in ipairs(mappings) do
        table.insert(lines, item.source .. " → " .. item.target)
    end
    mp.osd_message(table.concat(lines, "\n"), 3)
end
------------------------------------------------------------
-- 注册 script-message
------------------------------------------------------------
mp.register_script_message("switch-opts", function(...)
    local arguments = { ... }
    switch_configs(arguments)
end)
------------------------------------------------------------
-- 启动初始化：不创建任何目录，只做首次备份
------------------------------------------------------------
mp.add_timeout(0, function()
    if not directory_exists(script_opts_dir) then
        error_log("script-opts directory does not exist: " .. script_opts_dir)
        return
    end
    create_initial_backup()
end)