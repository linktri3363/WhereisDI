--[[
    On-screen Domain Invasion display in EnemyBar2's look: bold stroked
    Grammara, no background box, text coloured by state.

        Domain Invasion  2m ago
        Escha - Zi'Tah  in progress
        Next: Escha - Ru'Aun
        Dynamis [D]
        Bastok  open 28m
        San d'Oria  can't enter
        Windurst  in 2m

    Zone colours: green = in progress, gold = starting soon,
    grey = unknown / no recent data, red = can't reach the server.
    Dynamis colours: green = open, gold = opens within 10 minutes,
    grey = closed or active but no longer enterable.
    Drag it by any of its text; the position is saved when you let go.
]]

local texts = require('texts')

local COL = {
    header   = {200, 220, 255},
    dim      = {150, 160, 180},
    calm     = {235, 235, 235},
    active   = {80, 255, 128},
    soon     = {255, 215, 0},
    error    = {255, 90, 90},
}
local STROKE = {width = 2, alpha = 180, red = 50, green = 50, blue = 50}

local function cs(rgb, s)
    return ('\\cs(%d,%d,%d)%s\\cr'):format(rgb[1], rgb[2], rgb[3], s)
end

local M = {}

local cfg            -- settings.hud (font, size, pos)
local save_settings  -- function that saves the addon settings
local box
local visible = false
local state = {location = nil, timestamp = 0}
local dyna = {enabled = true, zones = nil, fetched = 0, err = nil}
local idle = false

-- Minutes -> "28m" / "1h05m"
local function short_minutes(mins)
    mins = math.max(0, math.floor(mins))
    if mins >= 60 then
        return ('%dh%02dm'):format(math.floor(mins / 60), mins % 60)
    end
    return ('%dm'):format(mins)
end

-- "Dynamis - San d'Oria [D]" -> "San d'Oria"
local function short_dyna_name(name)
    return (name:gsub('^Dynamis%s*%-%s*', ''):gsub('%s*%[D%]%s*$', ''))
end

-- One Dynamis zone -> coloured line, counting forward from when the data was fetched.
function M.dyna_line(zone, elapsed_minutes)
    elapsed_minutes = elapsed_minutes or 0
    local name = short_dyna_name(zone.name)
    local status = zone.status
    local colour, detail
    if status == 'open' then
        colour = COL.active
        detail = zone.open_minutes and ('open ' .. short_minutes(zone.open_minutes + elapsed_minutes)) or 'open'
    elseif status == 'no-entry' then
        colour, detail = COL.dim, "can't enter"
    elseif status == 'closed' then
        if zone.minutes_until then
            local left = zone.minutes_until - elapsed_minutes
            if left <= 0 then
                colour, detail = COL.soon, 'opening now'
            else
                colour = left <= 10 and COL.soon or COL.dim
                detail = 'in ' .. short_minutes(left)
            end
        else
            colour, detail = COL.dim, 'closed'
        end
    else
        colour, detail = COL.calm, (zone.message ~= '' and zone.message or status)
    end
    -- The time/status is drawn in the zone's colour so each line reads as one item.
    return cs(colour, name .. '  ' .. detail)
end
local drag

-- "2m ago", "1h05m ago", "45s ago"; '' when there's no time.
function M.age_text(seconds)
    if not seconds or seconds < 0 then
        return ''
    end
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = math.floor(seconds % 60)
    if h > 0 then
        return ('%dh%02dm ago'):format(h, m)
    elseif m > 0 then
        return ('%dm ago'):format(m)
    end
    return ('%ds ago'):format(s)
end

-- Splits the server's text into zone, status words and next zone, and picks a colour.
-- Examples: "Escha - Zi'Tah starting soon"
--           "Escha - Zi'Tah in progress - Next: Escha - Ru'Aun"
function M.parse(location)
    if type(location) ~= 'string' or location == '' then
        return {zone = 'No data yet', colour = COL.dim}
    end

    local lower = location:lower()
    if lower:find('unable to contact') or lower:find('unexpected response') then
        return {zone = 'Server unreachable', colour = COL.error}
    end
    if lower:find('location unknown') or lower:find('no location results') then
        return {zone = 'Location unknown', status = 'no recent reports', colour = COL.dim}
    end

    local main, next_zone = location:match('^(.-)%s*%-%s*Next:%s*(.+)$')
    main = main or location

    local zone, status = main:match('^(.-)%s+(in progress)$')
    local colour = COL.active
    if not zone then
        zone, status = main:match('^(.-)%s+(starting soon)$')
        colour = COL.soon
    end
    if not zone then
        zone, status, colour = main, nil, COL.calm
    end

    return {zone = zone, status = status, next_zone = next_zone, colour = colour}
end

-- True when the text names an actual DI location (not an error or "unknown").
function M.is_location(location)
    local info = M.parse(location)
    return info.colour ~= COL.dim and info.colour ~= COL.error
end

local function render()
    if not box then
        return
    end
    if idle then
        -- No checks while idle, so the old data could be wrong: just say so.
        box:text(cs(COL.header, 'Domain Invasion') .. '  ' .. cs(COL.dim, 'Idle'))
        return
    end
    local info = M.parse(state.location)
    local age = ''
    if state.timestamp and state.timestamp > 0 then
        age = M.age_text(os.time() - state.timestamp)
    end

    local lines = {cs(COL.header, 'Domain Invasion' .. (age ~= '' and ('  ' .. age) or ''))}
    lines[2] = cs(info.colour, info.zone .. (info.status and ('  ' .. info.status) or ''))
    if info.next_zone then
        lines[#lines + 1] = cs(COL.dim, 'Next: ') .. cs(COL.calm, info.next_zone)
    end

    if dyna.enabled then
        if dyna.zones then
            lines[#lines + 1] = cs(COL.header, 'Dynamis [D]')
            local elapsed = (os.time() - dyna.fetched) / 60
            for _, zone in ipairs(dyna.zones) do
                lines[#lines + 1] = M.dyna_line(zone, elapsed)
            end
        elseif dyna.err then
            lines[#lines + 1] = cs(COL.header, 'Dynamis [D]') .. '  ' .. cs(COL.error, 'unavailable')
        end
    end
    box:text(table.concat(lines, '\n'))
end

local function build()
    if box then
        box:destroy()
    end
    box = texts.new('', {
        pos = {x = cfg.pos.x, y = cfg.pos.y},
        text = {font = cfg.font, size = cfg.size, red = COL.calm[1], green = COL.calm[2], blue = COL.calm[3],
            stroke = STROKE},
        flags = {bold = true, draggable = false, italic = false},
        bg = {visible = false},
    })
    render()
    if visible then
        box:show()
    end
end

function M.init(hud_settings, saver)
    cfg = hud_settings
    save_settings = saver
    build()
end

function M.set_dyna(zones, fetched, err)
    dyna.zones = zones
    dyna.fetched = fetched or os.time()
    dyna.err = err
    render()
end

function M.dyna_enabled(on)
    if on ~= nil then
        dyna.enabled = on and true or false
        render()
    end
    return dyna.enabled
end

function M.set_idle(on)
    on = on and true or false
    if on ~= idle then
        idle = on
        render()
    end
end

function M.is_idle() return idle end

-- For the control panel's status lines
function M.status()
    return {location = state.location, timestamp = state.timestamp,
        dyna_zones = dyna.zones, dyna_fetched = dyna.fetched, dyna_err = dyna.err, dyna_enabled = dyna.enabled}
end
M.colours = COL
M.short_dyna_name = short_dyna_name

-- Set by the control panel: returns true when (x, y) is over the panel, so clicks there don't drag the display.
M.blocker = nil

function M.set(location, timestamp)
    state.location = location
    state.timestamp = timestamp or 0
    render()
end

-- Called once a second to keep the "ago" text current.
function M.tick()
    if visible then
        render()
    end
end

function M.show()
    visible = true
    render()
    box:show()
end

function M.hide()
    visible = false
    box:hide()
end

function M.is_visible()
    return visible
end

function M.size(n)
    n = tonumber(n)
    if not n then
        return false
    end
    cfg.size = math.max(6, math.min(24, math.floor(n)))
    build()
    save_settings()
    return true
end

function M.font(name)
    if not name or name == '' then
        return false
    end
    cfg.font = name
    build()
    save_settings()
    return true
end

function M.pos(x, y)
    x, y = tonumber(x), tonumber(y)
    if not (x and y) then
        return false
    end
    cfg.pos.x, cfg.pos.y = math.floor(x), math.floor(y)
    box:pos(cfg.pos.x, cfg.pos.y)
    save_settings()
    return true
end

-- Drag by the text: press on it, move, let go to save.
windower.register_event('mouse', function(kind, x, y, delta, blocked)
    if blocked or not visible or not box then
        return
    end
    if kind == 1 and M.blocker and M.blocker(x, y) then
        return
    end
    if kind == 1 and box:hover(x, y) then
        drag = {dx = x - cfg.pos.x, dy = y - cfg.pos.y}
        return true
    elseif kind == 0 and drag then
        cfg.pos.x, cfg.pos.y = x - drag.dx, y - drag.dy
        box:pos(cfg.pos.x, cfg.pos.y)
        return true
    elseif kind == 2 and drag then
        drag = nil
        save_settings()
        return true
    end
end)

return M
