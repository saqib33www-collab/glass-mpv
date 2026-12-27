local mp = require 'mp'
local assdraw = require 'mp.assdraw'
local opt = require 'mp.options'

local opts = {
    enabled = true,
    size = 1800,
    language = 'auto'
}

-- Read script-opts/logo.conf
opt.read_options(opts, 'logo')

-- Language dictionary extracted from modernz-locale.json
local translations = {
    fr = "Déposez des fichiers ou des URL ici pour lire",
    de = "Dateien oder URLs hier ablegen, um sie abzuspielen",
    es = "Suelta archivos o URL aquí para reproducir",
    pl = "Upuść pliki lub adresy URL tutaj, aby odtworzyć",
    jp = "ここにファイルやURLをドロップして再生",
    zh = "将文件或 URL 拖放到此处播放",
    ["zh-tw"] = "將檔案或網址拖曳到這裡即可播放",
    ar = "اسحب الملفات أو الروابط هنا للتشغيل",
    ru = "Перетащите файлы или URL сюда для воспроизведения",
    is = "Dragðu skrár eða vefslóðir hingað til að spila",
    dk = "Træk filer eller URL'er hertil for at afspille",
}

local osd = mp.create_osd_overlay("ass-events")

-- Get the text for the current language
local function get_idle_text()
    local lang = opts.language
    
    -- If set to auto, try to read mpv's current system language
    if lang == "auto" then
        -- mpv's language option usually returns a list like "zh-CN,zh,en"
        local sys_lang = mp.get_property("options/language", "en")
        local lang_list = {}
        for l in sys_lang:gmatch("[^,]+") do
            table.insert(lang_list, l:lower())
        end
        
        -- Match by priority
        for _, l in ipairs(lang_list) do
            if l:find("^zh%-tw") or l:find("^zh%-hk") then
                return translations["zh-TW"]
            elseif l:find("^zh") then
                return translations["zh"]
            elseif l:find("^jp") or l:find("^ja") then
                return translations["jp"]
            elseif translations[l] then
                return translations[l]
            end
        end
    else
        -- If a language was specified manually
        lang = lang:lower()
        if translations[lang] then
            return translations[lang]
        end
    end
    
    -- Fallback to English
    return "Drop files or URLs to play here"
end

-- Keep consistent with mpv osc.lua
local function set_osd(res_x, res_y, text, z)
    res_x = math.floor(res_x)
    res_y = math.floor(res_y)
    if osd.res_x == res_x and
       osd.res_y == res_y and
       osd.data == text then
        return
    end

    osd.res_x = res_x
    osd.res_y = res_y
    osd.data = text
    osd.z = z
    osd:update()
end

local function wipe_osd()
    set_osd(osd.res_x, osd.res_y, "", -1000)
end

-- Bezier circle path
local function circle(cx, cy, r)
    local k = r * 0.5522847498

    return string.format(
        "m %.2f %.2f " ..
        "b %.2f %.2f %.2f %.2f %.2f %.2f " ..
        "b %.2f %.2f %.2f %.2f %.2f %.2f " ..
        "b %.2f %.2f %.2f %.2f %.2f %.2f " ..
        "b %.2f %.2f %.2f %.2f %.2f %.2f c",

        cx + r, cy,

        cx + r, cy + k,
        cx + k, cy + r,
        cx, cy + r,

        cx - k, cy + r,
        cx - r, cy + k,
        cx - r, cy,

        cx - r, cy - k,
        cx - k, cy - r,
        cx, cy - r,

        cx + k, cy - r,
        cx + r, cy - k,
        cx + r, cy
    )
end

-- Draw an ASS vector layer
local function add_shape(ass, prefix, path, color)
    ass:new_event()
    ass:append(
        prefix ..
        "{\\c&H" .. color .. "&\\p6}" ..
        path ..
        "{\\p0}"
    )
end

-- Logo body
local function render_logo()
    if not opts.enabled then
        wipe_osd()
        return
    end

    if not mp.get_property_bool("idle-active", false) then
        wipe_osd()
        return
    end

    local dimensions = mp.get_property_native("osd-dimensions")

    if not dimensions or
       not dimensions.w or
       not dimensions.h then
        return
    end

    local aspect = dimensions.aspect

    if not aspect or aspect <= 0 then
        aspect = dimensions.w / dimensions.h
    end

    if aspect <= 0 then
        return
    end

    local display_h = 310
    local display_w = display_h * aspect

    -- Same as osc.lua original logo size and centering
    local logo_size = 1800 / 32

    local icon_x = (display_w - logo_size) / 2
    local icon_y = (display_h - logo_size) / 2 - 10

    local prefix = string.format(
        "{\\rDefault\\an7\\1a&H00&\\bord0\\shad0\\pos(%f,%f)}",
        icon_x,
        icon_y
    )

    local ass = assdraw.ass_new()

    -- Center coordinates: 900, 900
    -- Original image colors converted to ASS BGR order

    -- 1. Outer purple ring
    add_shape(
        ass, prefix,
        circle(900, 900, 828),
        "F7648B"
    )

    -- 2. Dark purple edge
    add_shape(
        ass, prefix,
        circle(900, 900, 762),
        "200610"
    )

    -- 3. Disc body
    add_shape(
        ass, prefix,
        circle(900, 900, 745),
        "461527"
    )

    -- 4. Center dark circular border
    add_shape(
        ass, prefix,
        circle(900, 900, 430),
        "200610"
    )

    -- 5. Center light purple circle
    add_shape(
        ass, prefix,
        circle(900, 900, 390),
        "F7C1D4"
    )

    -- 6. Play button outer frame
    local triangle_outer =
        "m 735 700 " ..
        "b 735 650 765 630 810 655 " ..
        "l 1130 840 " ..
        "b 1180 870 1180 930 1130 960 " ..
        "l 810 1145 " ..
        "b 765 1170 735 1150 735 1100 c"

    add_shape(
        ass, prefix,
        triangle_outer,
        "200610"
    )

    -- 7. Play button interior
    local triangle_inner =
        "m 775 735 " ..
        "b 775 715 785 710 805 720 " ..
        "l 1090 885 " ..
        "b 1110 895 1110 905 1090 915 " ..
        "l 805 1080 " ..
        "b 785 1090 775 1085 775 1065 c"

    add_shape(
        ass, prefix,
        triangle_inner,
        "F7648B"
    )

    -- 8. Top-left highlight
    local highlight =
        "m 340 470 " .. -- Starting point moved inward (original 300 450)
        "b 340 440 350 410 370 385 " ..
        "b 420 320 500 260 580 230 " ..
        "b 615 215 640 220 650 235 " ..
        "b 660 250 655 275 625 295 " ..
        "b 560 335 480 395 435 455 " ..
        "b 415 480 390 505 365 505 " ..
        "b 345 505 340 490 340 470 c"

    add_shape(
        ass, prefix,
        highlight,
        "F986A8"
    )

    local text_y = icon_y + logo_size + 30
    ass:new_event()
    ass:append(
        string.format("{\\rDefault\\an5\\pos(%f,%f)\\fs18\\c&HFFFFFF&\\bord0\\shad0}", display_w / 2, text_y) ..
        get_idle_text()
    )

    set_osd(
        display_w,
        display_h,
        ass.text,
        -1000
    )
end

-- Cleanup
local function render_wipe()
    wipe_osd()
end

-- State update
local function update()
    render_logo()
end

-- Idle state
mp.observe_property(
    "idle-active",
    "bool",
    update
)

-- Window size changes
mp.observe_property(
    "osd-dimensions",
    "native",
    update
)

-- Playback state changes
mp.register_event("file-loaded", render_wipe)
mp.register_event("end-file", update)

-- Manual toggle
mp.add_key_binding(
    "Ctrl+l",
    "toggle-logo",
    function()
        opts.enabled = not opts.enabled
        update()
    end
)

-- Script shutdown
mp.register_event("shutdown", render_wipe)

mp.msg.info("Custom Logo loaded")
update()