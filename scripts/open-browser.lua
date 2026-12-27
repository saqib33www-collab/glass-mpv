-- open-in-browser.lua
-- mpv script to open a custom URL in the browser via script-message

local utils = require("mp.utils")

-- Core: open URL in system default browser
local function open_url(url)
    if not url or url == "" then
        mp.msg.warn("No URL provided to open")
        return
    end

    -- Build system command
    local command
    if package.config:sub(1,1) == "\\" then
        -- Windows
        command = { "cmd", "/c", "start", url }
    elseif package.config:sub(1,1) == "/" then
        -- macOS / Linux
        local uname = mp.get_property("platform", "unknown")
        if uname == "darwin" then
            command = { "open", url }
        else
            -- Linux: 优先使用 xdg-open，这是最通用的方式
            command = { "xdg-open", url }
        end
    end

    if not command then
        mp.msg.error("Unsupported operating system")
        return
    end

    -- 执行命令
    local result = utils.subprocess({ args = command, playback_only = false })
    if result.status == 0 then
        mp.msg.log("info", "Opened in browser: " .. url)
    else
        mp.msg.error("Failed to open: " .. (result.error or "Unknown error"))
    end
end

-- 注册 script-message 命令
-- 在 input.conf 中可以用: script-message open-browser "你的网址"
mp.register_script_message("open-browser-link", open_url)