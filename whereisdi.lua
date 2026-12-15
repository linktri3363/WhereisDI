_addon.name = 'WhereisDI'
_addon.author = 'Kosumi (Asura), fixes by Linktri (Asura)'
_addon.commands = {'whereisdi','di'}
_addon.version = '1.3'
_addon.language = 'English'

require('luau')
require('strings')
defaults = require('defaults')
texts = require('texts')
config = require('config')
api = require('api')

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

local settings = config.load(defaults)
local di_box = texts.new('${di_location} ${di_timer}', settings.domain_invasion, settings)

local location
local location_timestamp = 0
local last_refresh = 0
local last_timer_update = 0
local last_upload = {}  -- [code] = os.time() of last upload

local function server_supported()
    local info = windower.ffxi.get_info()
    local server_id = info and info.server
    return server_id ~= nil and type(res.servers[server_id]) == 'table' and res.servers[server_id].name ~= nil, server_id
end

local function box_time(time)
    if not time or time < 0 then
        return ''
    end
    local hours = math.floor(time / 3600)
    local minutes = math.floor((time % 3600) / 60)
    local seconds = math.floor(time % 60)

    if hours > 0 then
        return string.format("(%dh%dm)", hours, minutes)
    elseif minutes > 0 then
        return string.format("(%dm%ds)", minutes, seconds)
    else
        return string.format("(%ds)", seconds)
    end
end

local function update_timer()
    if location_timestamp and location_timestamp > 0 then
        di_box.di_timer = box_time(os.time() - location_timestamp)
    else
        di_box.di_timer = ''
    end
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
    di_box.di_location = location
    update_timer()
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
    api.login(player.name, server_id, res.servers[server_id].name)

    if settings.show then
        refresh_location()
        di_box:show()
    end
end

windower.register_event('load','login',function ()
    local info = windower.ffxi.get_info()
    if info and info.logged_in then
        log('Thank you for using Whereisdi! Use command //di to get the latest location information.')
        coroutine.schedule(login, 5)
    end
end)

windower.register_event('logout', function()
    di_box:hide()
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
    if not settings.show then
        return
    end
    local now = os.time()
    if now == last_timer_update then
        return
    end
    last_timer_update = now

    if now - last_refresh >= REFRESH_INTERVAL then
        refresh_location()
    else
        update_timer()
    end
end)

windower.register_event('addon command', function(command, ...)
    command = command and command:lower() or 'status'
    if command == 'send' then
        settings.send = not settings.send
        if settings.send then
            log("Sending unity data: enabled. Thank you for contributing!")
        else
            log("Disabled sending unity data.")
        end
        config.save(settings)
    elseif command == 'mireu' then
        local ok, server_id = server_supported()
        if ok then
            log(api.get_mireu(server_id))
        end
    elseif command == 'show' then
        settings.show = true
        config.save(settings)
        refresh_location()
        di_box:show()
    elseif command == 'hide' then
        settings.show = false
        config.save(settings)
        di_box:hide()
    elseif command == 'help' then
        log("Whereisdi by Kosumi (Asura)")
        log("Usage: //whereisdi or //di (send, mireu, show, hide)")
        log("  (none): //di by itself will show lastest known DI information")
        log("  send: toggle sending unity data to help other users")
        log("  mireu: get last known mireu pop time")
        log("  show: show the location data in a box")
        log("  hide: hide the location data box")
    else
        local ok, server_id = server_supported()
        if ok then
            location = api.get_di_location(server_id)
            log(location)
        end
    end
end)
