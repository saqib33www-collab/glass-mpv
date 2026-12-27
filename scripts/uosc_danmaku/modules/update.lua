local msg = require('mp.msg')
local utils = require("mp.utils")

local repo = "Tony15246/uosc_danmaku"
local zip_file = utils.join_path(os.getenv("TEMP") or "/tmp/", "uosc_danmaku.zip")

local local_version = VERSION or "0.0.0"
local platform = mp.get_property("platform")

local function version_greater(v1, v2)
    local function parse(ver)
        local a, b, c = ver:match("v?(%d+)%.(%d+)%.(%d+)")
        return tonumber(a), tonumber(b), tonumber(c)
    end
    local a1, a2, a3 = parse(v1)
    local b1, b2, b3 = parse(v2)
    if a1 ~= b1 then return a1 > b1 end
    if a2 ~= b2 then return a2 > b2 end
    return a3 > b3
end

local function get_latest_release(repo)
    local url = "https://api.github.com/repos/" .. repo .. "/releases/latest"
    local cmd = { "curl", "-sL", url }
    local res = mp.command_native({
        name = "subprocess",
        args = cmd,
        capture_stdout = true,
        capture_stderr = true,
        playback_only = false,
    })
    if not res or res.status ~= 0 then return nil end
    local tag = res.stdout:match([["tag_name"%s*:%s*"([^"]+)"]])
    local zip_url = res.stdout:match([["browser_download_url"%s*:%s*"([^"]+%.zip)"]])
    return tag, zip_url
end

local function escape_ps(str)
    return tostring(str):gsub("'", "''")
end

local function unzip_overwrite(zip_file)
    local outpath = mp.get_script_directory()
    -- Temp directory path for safe update
    local tmpdir = utils.join_path(
        (platform == "windows" and (os.getenv("TEMP") or "C:\\Windows\\Temp") or "/tmp"),
        "uosc_update_" .. tostring(os.time())
    )
    
    local cmd_unzip = {}

    msg.info("Creating temporary directory and extracting: " .. tmpdir)

    if platform == "windows" then
        -- PowerShell: Expand-Archive (creates target dir automatically)
        local ps_script = string.format(
            "Expand-Archive -LiteralPath '%s' -DestinationPath '%s' -Force",
            escape_ps(zip_file),
            escape_ps(tmpdir)
        )
        cmd_unzip = { "powershell", "-NoProfile", "-Command", ps_script }
    else
        -- Unix: unzip
        cmd_unzip = { "unzip", "-o", zip_file, "-d", tmpdir }
    end

    local res = mp.command_native({
        name = "subprocess",
        args = cmd_unzip,
        capture_stdout = true,
        capture_stderr = true,
        playback_only = false,
    })

    if not res or res.status ~= 0 then
        msg.error("❌ Extraction failed:\n" .. (res and (res.stdout .. res.stderr) or "Unknown error"))
        -- Clean up leftover temp directory
        if platform == "windows" then
            mp.command_native({
                name = "subprocess",
                args = {"powershell", "-NoProfile", "-Command", "Remove-Item -LiteralPath '"..escape_ps(tmpdir).."' -Recurse -Force"}
            })
        else
            os.execute("rm -rf \"" .. tmpdir .. "\"")
        end
        return false
    end

    msg.info("Extraction successful; replacing old directory...")

    local cmd_swap = {}
    
    if platform == "windows" then
        -- Windows: 在一个 PowerShell 实例中执行删除和移动
        local ps_swap = string.format(
            "Remove-Item -LiteralPath '%s' -Recurse -Force -ErrorAction SilentlyContinue; Move-Item -LiteralPath '%s' -Destination '%s' -Force",
            escape_ps(outpath),
            escape_ps(tmpdir),
            escape_ps(outpath)
        )
        cmd_swap = { "powershell", "-NoProfile", "-Command", ps_swap }
    else
        -- Unix: rm && mv
        cmd_swap = { "sh", "-c", string.format("rm -rf \"%s\" && mv \"%s\" \"%s\"", outpath, tmpdir, outpath) }
    end

    local res_swap = mp.command_native({
        name = "subprocess",
        args = cmd_swap,
        capture_stdout = true,
        capture_stderr = true,
        playback_only = false,
    })

    if not res_swap or res_swap.status ~= 0 then
        msg.error("❌ Failed to replace directory:\n" .. (res_swap and (res_swap.stdout .. res_swap.stderr) or ""))
        return false
    end

    msg.info("Update complete")
    return true
end

function check_for_update()
    local latest_version, download_url = get_latest_release(repo)
    if not latest_version or not download_url then
        show_message("❌ Could not retrieve latest version information")
        msg.warn("❌ Could not retrieve latest version information")
        return
    end

    if not version_greater(latest_version, local_version) then
        show_message("✅ Already on the latest version ("..local_version..")")
        msg.info("✅ Already on the latest version")
        return
    end

    show_message("⬇️ New version found: " .. latest_version .. ", downloading...")
    msg.info("⬇️ New version found: " .. latest_version .. ", URL: " .. download_url)

    local cmd = { "curl", "-L", "-o", zip_file, download_url }
    local res = mp.command_native({
        name = "subprocess",
        args = cmd,
        capture_stdout = true,
        capture_stderr = true,
        playback_only = false,
    })
    if not res or res.status ~= 0 then
        show_message("❌ Download failed!")
        msg.warn("❌ Download failed!")
        return
    end

    show_message("📦 Download complete; extracting and overwriting...")
    msg.info("📦 Download complete; extracting and overwriting...")

    if unzip_overwrite(zip_file) then
        os.remove(zip_file)
        show_message("✅ Update successful! Restart mpv to apply; current version: " .. latest_version)
        msg.info("✅ Update successful; current version: " .. latest_version)
    else
        os.remove(zip_file)
        show_message("❌ Extraction failed! Check the console log")
        msg.warn("❌ Extraction failed!")
    end
end
