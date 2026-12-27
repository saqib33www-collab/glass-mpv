local opt = require("mp.options")

-- 选项
options = {
    -- Danmaku server address; custom services must be compatible with dandanplay API
    -- Comma-separated ordered list of api_server entries
    -- Each entry may include a note after '|' or '#', e.g. "https://a.example.com|backupA"
    api_server = "https://danmaku-api.152468.xyz",
    -- Fallback server for Bilibili/iQiyi/Tencent/Youku danmaku, mainly for non-anime content
    -- Available: https://api.danmu.icu, https://dmku.hls.one
    fallback_server = "https://api.danmu.icu",
    -- TMDB API key for Chinese metadata of non-anime items (when search is not Chinese)
    -- Register at https://www.themoviedb.org and get it from account settings
    -- Note: when customizing this, base64-encode the API key
    tmdb_api_key = "NmJmYjIxOTZkNzIyN2UyMTIzMGM3Y2YzZjQ4MDNkZGM=",
    auto_load = false,
    autoload_local_danmaku = false,
    autoload_for_url = false,
    save_danmaku = false,
    -- Directory to save danmaku. Empty = same dir as video; directory must exist
    save_danmaku_path = "",
    -- Scope for save_danmaku_path: local / url / all
    save_danmaku_path_mode = "local",
    user_agent = "mpv_danmaku/1.0",
    proxy = "",
    -- Optional: cookie.txt path passed to HTTP requests
    cookie_file = "",
    -- Use fps video filter for smoother danmaku. Disabled by default
    vf_fps = false,
    -- fps filter parameters
    fps = "60/1.001",
    -- Tolerance (seconds) for merging duplicate danmaku. Default -1 disables
    merge_tolerance = -1,
    -- When merging duplicates, merge even if type/color differ. Default false = same type/color only
    merge_without_style = false,
    -- Path to danmaku association history file (absolute or relative)
    history_path = "~~/danmaku-history.json",
    open_search_danmaku_menu_key = "Ctrl+d",
    show_danmaku_keyboard_key = "j",
    -- Chinese conversion. 0=none, 1=Simplified, 2=Traditional
    chConvert = 0,
    -- Scroll danmaku display time
    scrolltime = 15,
    -- Fixed (top/bottom) danmaku display time
    fixtime = 5,
    --字体
    fontname = "sans-serif",
    --字体大小 
    fontsize = 50,
    --字体阴影
    shadow = 0,
    --字体粗体
    bold = true,
    -- 透明度：0（完全透明）到 1（不透明）
    opacity = 0.7,
    --全部弹幕的显示范围(0.0-1.0)
    displayarea = 0.85,
    --描边 0-4
    outline = 1.0,
    -- 限制屏幕中同时显示的最大弹幕数量，0 表示不限制
    max_screen_danmaku = 0,
    --指定弹幕屏蔽词文件路径(black.txt)，支持绝对路径和相对路径。文件内容以换行分隔
    --支持 lua 的正则表达式写法
    blacklist_path = "",
    --指定脚本相关消息显示的消息的对齐方式
    message_anlignment = 7,
    --指定脚本相关消息显示的消息的x轴坐标
    message_x = 30,
    --指定脚本相关消息显示的消息的y轴坐标
    message_y = 30,
    -- 自定义标题解析中的额外替换规则，内容格式为 JSON 字符串，替换模式为 lua 的 string.gsub 函数
    --! 注意：由于 mpv 的 lua 版本限制，自定义规则只支持形如 %n 的捕获组写法，即示例用法，不支持直接替换字符的写法
    title_replace = [[
       [{ 
           "rules": [{ "^〔(.-)〕": "%1"},{ "^.*《(.-)》": "%1" }],
       }]
    ]],
    -- 指定哈希匹配中需忽略的共享盘（挂载盘）的路径/目录。支持绝对路径和相对路径，多个路径用逗号分隔
    -- 示例：["X:", "Z:", "F:/Download/", "Download"]
    excluded_path = [[
        []
    ]],
}

opt.read_options(options, mp.get_script_name(), function() end)
