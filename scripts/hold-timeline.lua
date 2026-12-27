-- Hold "o" to keep the numeric osd-msg3 timeline and ModernZ's glassy OSC
-- visible until the key is released.
local mp = require 'mp'

local holding = false
local timer = nil

local function show()
    mp.set_property_number('osd-level', 3)
    mp.commandv('script-message-to', 'modernz', 'osc-show')
end

local function hide()
    if timer then
        timer:kill()
        timer = nil
    end
    holding = false
    mp.set_property_number('osd-level', 1)
    mp.commandv('script-message-to', 'modernz', 'osc-hide')
end

mp.add_key_binding('o', 'hold-timeline', function(e)
    if e.event == 'down' then
        if holding then return end
        holding = true
        show()
        -- Refresh ModernZ's OSC so its hidetimeout never expires while held.
        timer = mp.add_periodic_timer(0.5, function()
            if holding then
                mp.commandv('script-message-to', 'modernz', 'osc-show')
            end
        end)
    elseif e.event == 'up' or e.canceled then
        hide()
    elseif e.event == 'press' then
        -- Fallback for backends that cannot track key down/up separately.
        show()
        if timer then timer:kill() end
        timer = mp.add_timeout(1.5, hide)
    end
end, {complex = true})
