-- github-release-checker.lua
-- Automatically check the latest GitHub release of akFace/mpv.config
--
-- Install: place this file in mpv/scripts/
-- Default hotkey: Ctrl+Alt+U

local mp = require 'mp'
local utils = require 'mp.utils'

local REPO = "akFace/mpv.config"
local API_URL = "https://api.github.com/repos/" .. REPO .. "/releases/latest"

local open_cmd_args = nil
local pending_open = false   -- prevent duplicate delayed open

local function osd(text, duration)
    mp.osd_message(text, duration or 4)
end

local function trim(s)
    return (s or ""):match("^%s*(.-)%s*$")
end

local function normalize_version(v)
    if not v then return nil end
    v = trim(v)
    v = v:gsub("^v", "")
    return v
end

-- Version comparison (extract numeric segments)
local function compare_version(a, b)
    a = normalize_version(a)
    b = normalize_version(b)
    if not a or not b then return nil end

    local function parse_version(v)
        local nums = {}
        for num in v:gmatch("%d+") do
            table.insert(nums, tonumber(num))
        end
        return nums
    end

    local pa, pb = parse_version(a), parse_version(b)
    local maxn = math.max(#pa, #pb)
    for i = 1, maxn do
        local na = pa[i] or 0
        local nb = pb[i] or 0
        if na < nb then return -1 end
        if na > nb then return 1 end
    end
    return 0
end

local function read_file(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local content = f:read("*a")
    f:close()
    return content
end

local function get_current_version()
    local mpv_conf = mp.find_config_file("mpv.conf")
    if not mpv_conf then return nil end
    local config_dir = mpv_conf:match("^(.*)[/\\]")
    if not config_dir then return nil end
    local version = read_file(config_dir .. "/config-version")
    if not version then return nil end
    version = version:match("^%s*(.-)%s*$")
    return version ~= "" and version or nil
end

-- Fetch latest version cross-platform (try curl / wget / PowerShell in order)
local function get_latest_release()
    local is_windows = package.config:sub(1,1) == "\\"
    local candidates = {}

    if is_windows then
        table.insert(candidates, {"curl", "-sL", "--max-time", "10", API_URL})
        table.insert(candidates, {
            "powershell", "-Command",
            "Invoke-RestMethod -Uri '" .. API_URL .. "' -UserAgent 'mpv-checker' | ConvertTo-Json -Compress"
        })
    else
        table.insert(candidates, {"curl", "-sL", "--max-time", "10", API_URL})
        table.insert(candidates, {"wget", "-qO-", "--timeout=10", API_URL})
    end

    for _, cmd in ipairs(candidates) do
        local res = mp.command_native({
            name = "subprocess",
            args = cmd,
            capture_stdout = true,
            capture_stderr = true,
            playback_only = false,
        })
        if res and res.status == 0 and res.stdout then
            -- Try JSON parsing first
            local ok, data = pcall(utils.parse_json, res.stdout)
            if ok and type(data) == "table" and data.tag_name then
                return data.tag_name
            end
            -- Fall back to pattern matching
            local tag = res.stdout:match([["tag_name"%s*:%s*"([^"]+)"]])
            if tag then return tag end
            -- Log raw response when all fail
            mp.msg.error("Failed to parse tag_name, first 500 chars of response:\n" .. res.stdout:sub(1, 500))
        end
    end
    return nil
end

-- Initialize browser-open command (cross-platform)
local function init_open_cmd()
    if open_cmd_args then return end

    local is_windows = package.config:sub(1,1) == "\\"
    if is_windows then
        open_cmd_args = { "cmd", "/c", "start", "" }
        return
    end

    local res = mp.command_native({
        name = "subprocess",
        args = { "uname", "-s" },
        capture_stdout = true,
        playback_only = false,
    })

    if res and res.status == 0 then
        local osname = res.stdout:gsub("%s+", "")
        if osname == "Darwin" then
            open_cmd_args = { "open" }
        else
            open_cmd_args = { "xdg-open" }
        end
    else
        open_cmd_args = { "xdg-open" }
    end
end

local function open_url(url)
    init_open_cmd()
    local args = {}
    for _, v in ipairs(open_cmd_args) do table.insert(args, v) end
    table.insert(args, url)
    mp.command_native({
        name = "subprocess",
        args = args,
        playback_only = false,
    })
end

local function check_update()
    mp.msg.info("Checking for config updates...")
    osd("Checking for config updates...", 2)

    local latest = get_latest_release()
    if not latest then
        osd("Update check failed: unable to get latest version", 5)
        mp.msg.error("Could not find tag_name in GitHub response")
        return
    end
    mp.msg.info("Latest GitHub version: " .. latest)

    local current = get_current_version()
    if not current then
        osd("Unable to read config-version", 5)
        return
    end
    mp.msg.info("Local config-version: " .. current)

    local cmp = compare_version(current, latest)
    if cmp == nil then
        osd("Version comparison failed\nCurrent: " .. current .. "\nLatest: " .. latest, 5)
        return
    end

    if cmp < 0 then
        -- Show notice, delay 4 seconds before opening browser (avoid duplicate triggers)
        osd("New version available!\nCurrent: " .. current .. "\nLatest: " .. latest .. "\nOpening release page...", 5)
        if not pending_open then
            pending_open = true
            mp.add_timeout(4, function()
                open_url("https://github.com/akFace/mpv.config/releases")
                pending_open = false
            end)
        end
    elseif cmp == 0 then
        osd("Already up to date: " .. latest, 4)
    else
        osd("Current version: " .. current .. "\nLatest version: " .. latest, 5)
    end
end

mp.register_script_message("check-config-update", check_update)
mp.add_key_binding("Ctrl+Alt+u", "check-config-update", check_update)

mp.msg.info("GitHub Release Checker loaded: " .. REPO)