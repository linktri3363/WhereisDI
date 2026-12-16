_addon.name = 'WhereisDI'
_addon.author = 'Kosumi (Asura), fixes by Linktri (Asura)'
_addon.commands = {'whereisdi','di'}
_addon.version = '1.10'
_addon.language = 'English'

require('luau')
require('strings')
defaults = require('defaults')
config = require('config')
api = require('api')
hud = require('hud')
panel = require('panel')

-- Unity leader DI message codes (Escha - Zi'Tah, Escha - Ru'Aun, Reisenjima)
local status = { "0000002e,00000120,00000000,0000000a", "0000002d,00000120,00000000,00000000", "0000002f,00000120,00000000,00000000", "00000031,00000120,00000000,00000000",
    "0000002f,00000120,00000000,00000003","00000031,00000120,00000000,00000003", "0000002e,00000121,00000001,0000000a", "0000002d,00000121,00000001,00000001",
    "0000002f,00000121,00000001,00000001", "00000031,00000121,00000001,00000001", "0000002f,00000121,00000001,00000003", "00000031,00000121,00000001,00000003",
    "0000002e,00000123,00000002,0000000a", "0000002d,00000123,00000002,00000002", "0000002f,00000123,00000002,00000002", "00000031,00000123,00000002,00000002",
    "0000002f,00000123,00000002,00000003", "00000031,00000123,00000002,00000003" }

local status_lookup = {}
for _, code in ipairs(status) do
    status_lookup[code] = true
end

-- How often the on-screen box asks the server for a new location (seconds).
-- Each request briefly pauses the game while it waits, so keep this modest.
local REFRESH_INTERVAL = 60
-- Don't upload the same DI message again within this many seconds.
local UPLOAD_COOLDOWN = 300

-- Zones where background checks run when town_only is on (Windower zone IDs): towns plus the DI zones.
local TOWNS = {
    [230] = true, [231] = true, [232] = true, [233] = true,              -- San d'Oria, Chateau d'Oraguille
    [234] = true, [235] = true, [236] = true, [237] = true,              -- Bastok, Metalworks
    [238] = true, [239] = true, [240] = true, [241] = true, [242] = true, -- Windurst, Heavens Tower
    [243] = true, [244] = true, [245] = true, [246] = true,              -- Jeuno
    [247] = true, [248] = true, [249] = true, [250] = true, [252] = true, -- Rabao, Selbina, Mhaura, Kazham, Norg
    [26] = true,                                                         -- Tavnazian Safehold
    [48] = true, [50] = true, [53] = true,                               -- Al Zahbi, Aht Urhgan Whitegate, Nashmau
    [80] = true, [87] = true, [94] = true,                               -- [S] cities
    [256] = true, [257] = true,                                          -- Adoulin
    [280] = true, [281] = true, [284] = true,                            -- Mog Garden, Leafallia, Celennia Memorial Library
    [70] = true,                                                         -- Chocobo Circuit
    [288] = true, [289] = true, [291] = true,                            -- DI zones: Escha - Zi'Tah, Escha - Ru'Aun, Reisenjima
}

local settings = config.load(defaults)

-- 1.3 and earlier kept the box position under domain_invasion; carry it over once.
if not settings.hud.moved_from_old_box then
    local old = settings.domain_invasion
    if type(old) == 'table' and type(old.pos) == 'table' and tonumber(old.pos.x) and tonumber(old.pos.y) then
        settings.hud.pos.x, settings.hud.pos.y = tonumber(old.pos.x), tonumber(old.pos.y)
    end
    settings.hud.moved_from_old_box = true
    config.save(settings)
end

local MODES = {popup = true, always = true, off = true}
if not MODES[settings.display] then
    settings.display = 'popup'
end

hud.init(settings.hud, function() config.save(settings) end)
hud.dyna_enabled(settings.dyna)

local location
local location_timestamp = 0
local last_refresh = 0
local last_timer_update = 0
local last_upload = {}  -- [code] = os.time() of last upload
local last_known      -- last real DI location text, to spot changes
local popup_until = 0 -- popup mode: hide the display after this time
local dyna_open = {}  -- [zone name] = true for Dynamis zones open at the last check
local dyna_fetched = 0
local DYNA_STALE = 600 -- keep showing the last good Dynamis data this long after a failed check

local preview_until = 0 -- control panel preview: show the display until this time, whatever the mode

-- Idle: no input or character activity for this long stops background checks.
local IDLE_AFTER = 300
local last_activity = os.time()
local idle = false
local last_me              -- last seen position/status of your character, to notice movement

local function activity()
    last_activity = os.time()
end

local function popup_length()
    return math.max(1, tonumber(settings.popup_seconds) or 30)
end

-- Popup mode: show the display for a while (restarts the timer if already showing).
local function popup()
    if settings.display == 'popup' then
        popup_until = os.time() + popup_length()
        hud.show()
    end
end

local function in_town()
    local info = windower.ffxi.get_info()
    return info ~= nil and TOWNS[info.zone] == true
end

-- Background checks are allowed here (always true unless town_only is on and we're outside a town).
local function checks_allowed()
    return not settings.town_only or in_town()
end

-- Called once a second: notice your character moving or changing status, and switch idle on/off.
local function update_idle(now)
    local me = windower.ffxi.get_mob_by_target and windower.ffxi.get_mob_by_target('me')
    if me then
        local x, y, st = math.floor((me.x or 0) * 10), math.floor((me.y or 0) * 10), me.status
        if last_me and (last_me.x ~= x or last_me.y ~= y or last_me.status ~= st) then
            last_activity = now
        end
        last_me = {x = x, y = y, status = st}
    end

    local now_idle = now - last_activity >= IDLE_AFTER
    if now_idle ~= idle then
        idle = now_idle
        hud.set_idle(idle)
        if not idle then
            last_refresh = 0   -- back from idle: check on the next tick
        end
    end
end

local function server_supported()
    local info = windower.ffxi.get_info()
    local server_id = info and info.server
    return server_id ~= nil and type(res.servers[server_id]) == 'table' and res.servers[server_id].name ~= nil, server_id
end

-- Fetches the Dynamis schedule. Returns true if a zone has just opened.
local function refresh_dyna()
    local zones, err = api.get_dyna()
    local now = os.time()
    if not zones then
        if now - dyna_fetched > DYNA_STALE then
            hud.set_dyna(nil, now, err)
        end
        return false
    end

    dyna_fetched = now
    hud.set_dyna(zones, now)

    local newly_open = false
    local open = {}
    for _, zone in ipairs(zones) do
        if zone.status == 'open' then
            open[zone.name] = true
            if not dyna_open[zone.name] then
                newly_open = true
            end
        end
    end
    dyna_open = open
    return newly_open
end

local function refresh_location()
    local ok, server_id = server_supported()
    if not ok then
        return
    end
    last_refresh = os.time()
    local loc, timestamp = api.get_di_location(server_id)
    location = loc
    location_timestamp = timestamp or 0
    hud.set(location, location_timestamp)

    -- A new zone or a change of status ("starting soon" -> "in progress") counts as a change.
    -- Errors and "unknown" don't, so a brief server hiccup won't pop the display up.
    local changed = false
    if hud.is_location(loc) and loc ~= last_known then
        last_known = loc
        changed = true
    end

    -- A Dynamis [D] zone opening also counts as a change.
    if settings.dyna and refresh_dyna() then
        changed = true
    end

    if changed then
        popup()
    end
end

local function login()
    local ok, server_id = server_supported()
    if not ok then
        print('WhereisDI: private servers are not supported. Unloading.')
        windower.send_command('lua unload whereisdi')
        return
    end
    local player = windower.ffxi.get_player()
    if not player then
        return
    end
    activity()
    api.login(player.name, server_id, res.servers[server_id].name)
    panel.build_button()

    if settings.display == 'always' then
        hud.show()
    end
    if settings.display ~= 'off' and checks_allowed() then
        refresh_location()
    end
end

--------------------------------------------------------------------------------------------------
-- Actions shared by the chat commands and the control panel
--------------------------------------------------------------------------------------------------
local actions = {}

function actions.set_display(mode)
    if not MODES[mode] then return end
    settings.display = mode
    config.save(settings)
    if mode == 'always' then
        hud.show()
        refresh_location()
    elseif mode == 'off' then
        if os.time() >= preview_until then hud.hide() end
    else
        refresh_location()
        popup()
    end
end

function actions.set_popup_seconds(n)
    n = tonumber(n)
    if not n then return end
    settings.popup_seconds = math.max(1, math.min(600, math.floor(n)))
    config.save(settings)
end

function actions.set_town(on)
    settings.town_only = on and true or false
    config.save(settings)
    if not settings.town_only then last_refresh = 0 end
end

function actions.set_dyna(on)
    settings.dyna = on and true or false
    config.save(settings)
    hud.dyna_enabled(settings.dyna)
    if settings.dyna then refresh_dyna() end
end

function actions.set_send(on)
    settings.send = on and true or false
    config.save(settings)
end

function actions.check_now()
    refresh_location()
    if settings.display == 'popup' then popup() end
    panel.message('Checked: ' .. tostring(location))
end

function actions.preview()
    preview_until = os.time() + popup_length()
    hud.show()
end

function actions.reset_pos()
    hud.pos(defaults.hud.pos.x, defaults.hud.pos.y)
    actions.preview()
end

function actions.status()
    return {last_refresh = last_refresh, checks_here = checks_allowed(), idle = idle}
end

panel.init({settings = settings, save = function() config.save(settings) end, hud = hud, actions = actions})

windower.register_event('load','login',function ()
    local info = windower.ffxi.get_info()
    if info and info.logged_in then
        log('Thank you for using Whereisdi! Use command //di to get the latest location information.')
        coroutine.schedule(login, 5)
    end
end)

-- Arriving in a town or DI zone: check on the next tick instead of waiting up to a minute.
-- Anything you do counts as activity: keys, the mouse, typed chat or commands, zoning.
windower.register_event('keyboard', function(dik, down)
    if down then activity() end
end)

windower.register_event('mouse', function()
    activity()
end)

windower.register_event('outgoing text', function()
    activity()
end)

windower.register_event('zone change', function(new_id)
    activity()
    if settings.town_only and TOWNS[new_id] then
        last_refresh = 0
    end
end)

windower.register_event('unload', function() panel.hide_button() end)   -- leave LinkUI's button dock

windower.register_event('logout', function()
    hud.hide()
    panel.close()
    panel.hide_button()
    popup_until = 0
    last_known = nil
end)

windower.register_event('chat message', function(message, player, mode, is_gm)
    -- Unity Message
    if mode ~= 33 or not settings.send then
        return
    end

    local index = string.sub(message, 18, 52)
    if not status_lookup[index] then
        return
    end

    local now = os.time()
    if last_upload[index] and now - last_upload[index] < UPLOAD_COOLDOWN then
        return
    end

    local ok, server_id = server_supported()
    local me = windower.ffxi.get_player()
    if ok and me then
        last_upload[index] = now
        api.post_di_location(me.name, server_id, index)
    end
end)

-- Runs every frame; work is throttled to once per second.
windower.register_event('prerender', function()
    local now = os.time()
    if now == last_timer_update then
        return
    end
    last_timer_update = now
    panel.tick()

    -- A preview from the control panel ends on its own, whatever the mode.
    if preview_until > 0 and now >= preview_until then
        preview_until = 0
        if settings.display == 'off' or (settings.display == 'popup' and now >= popup_until) then
            hud.hide()
        end
    end

    if settings.display == 'off' then
        if preview_until > 0 then hud.tick() end
        return
    end

    local info = windower.ffxi.get_info()
    if not (info and info.logged_in) then
        return
    end

    update_idle(now)

    if not idle and checks_allowed() and now - last_refresh >= REFRESH_INTERVAL then
        refresh_location()
    else
        hud.tick()
    end

    if settings.display == 'popup' and hud.is_visible() and now >= popup_until and now >= preview_until then
        hud.hide()
    end
end)

windower.register_event('addon command', function(command, ...)
    activity()
    command = command and command:lower() or 'status'
    local args = {...}
    if command == 'send' then
        actions.set_send(not settings.send)
        if settings.send then
            log("Sending unity data: enabled. Thank you for contributing!")
        else
            log("Disabled sending unity data.")
        end
    elseif command == 'mireu' then
        local ok, server_id = server_supported()
        if ok then
            log(api.get_mireu(server_id))
        end
    elseif command == 'config' or command == 'cp' or command == 'panel' or command == 'ui' then
        panel.toggle()
    elseif command == 'button' then
        local sub = args[1] and args[1]:lower()
        local c = settings.panel
        if sub == 'lock' or sub == 'unlock' then
            c.button_locked = (sub == 'lock')
        elseif sub == 'reset' then
            c.button = panel.default_button_pos()
        else
            c.show_button = c.show_button == false
        end
        config.save(settings)
        panel.build_button()
        log("DI button: " .. (c.show_button and "shown" or "hidden") .. (c.button_locked and ", locked." or "."))
    elseif command == 'show' then
        actions.set_display('always')
        log("Display: always on screen.")
    elseif command == 'popup' or command == 'auto' then
        if tonumber(args[1]) then
            actions.set_popup_seconds(args[1])
        end
        actions.set_display('popup')
        log(("Display: pops up for %d seconds when the DI location changes."):format(popup_length()))
    elseif command == 'hide' then
        actions.set_display('off')
        log("Display: off. Use //di popup or //di show to turn it back on.")
    elseif command == 'town' or command == 'towns' then
        local arg = args[1] and args[1]:lower()
        if arg == 'on' then
            actions.set_town(true)
        elseif arg == 'off' then
            actions.set_town(false)
        else
            actions.set_town(not settings.town_only)
        end
        if settings.town_only then
            log("Background checks: towns and DI zones only. (//di still checks anywhere.)")
        else
            log("Background checks: everywhere, once a minute.")
        end
    elseif command == 'dyna' or command == 'dynamis' then
        local arg = args[1] and args[1]:lower()
        if arg == 'on' or arg == 'off' then
            actions.set_dyna(arg == 'on')
            log("Dynamis [D] on the display: " .. arg .. ".")
        else
            local zones, err = api.get_dyna()
            if not zones then
                log(err)
            else
                for _, zone in ipairs(zones) do
                    local line = zone.name .. ": " .. zone.message
                    if zone.status == 'open' and zone.open_minutes then
                        line = line .. (" (open %d min)"):format(zone.open_minutes)
                    end
                    log(line)
                end
            end
        end
    elseif command == 'size' then
        if not hud.size(args[1]) then
            log("Usage: //di size <6-24>")
        end
    elseif command == 'font' then
        local name = table.concat(args, ' ')
        if not hud.font(name) then
            log("Usage: //di font <font name>")
        end
    elseif command == 'pos' then
        if not hud.pos(args[1], args[2]) then
            log("Usage: //di pos <x> <y>")
        end
    elseif command == 'help' then
        log("Whereisdi by Kosumi (Asura)")
        log("Usage: //whereisdi or //di (config, send, mireu, dyna, popup, show, hide, town, size, font, pos, button)")
        log("  config: open the control panel (or click the DI button)")
        log("  (none): //di by itself will show lastest known DI information")
        log("  send: toggle sending unity data to help other users")
        log("  mireu: get last known mireu pop time")
        log("  popup [secs]: show the display when DI changes, then hide it (default, 30s)")
        log("  show: keep the display on screen all the time")
        log("  hide: turn the display off")
        log("  town [on|off]: only check for updates in towns and DI zones (default on)")
        log("  dyna: list Dynamis [D] zone status in chat")
        log("  dyna on|off: show or hide Dynamis [D] on the display (default on)")
        log("  size <n>: text size of the box (default 8)")
        log("  font <name>: font of the box (default Grammara)")
        log("  pos <x> <y>: move the box (or drag it with the mouse)")
        log("  button [lock|unlock|reset]: show/hide, lock or reset the DI button")
    else
        local ok, server_id = server_supported()
        if ok then
            refresh_location()
            log(location)
            popup()
        end
    end
    panel.refresh()
end)
