--------------------------------------------------------------------------------------------------
-- panel.lua - WhereisDI's control panel (//di config), built on LinkUI like MacroBuilder and
-- EnemyBar2's settings window.
--
-- Top: live status (DI, Dynamis [D], when the last check ran).
-- Below: every setting. Changes apply right away and are saved.
--   On/off:   click it (or its name)
--   Numbers:  click - or +
--   Choices and fonts: click for the next one, right-click for the previous one
--   Buttons (Check now, Preview...): click
-- Hover a setting to see what it does on the help line at the bottom.
--
-- The "DI" button opens and closes the panel: drag it to move it (unless locked), click to open.
--------------------------------------------------------------------------------------------------
local ui = require('linkui')

local Panel = {}

-- Layout (pixels, relative to the window's top-left corner)
local PAD, GAP = 8, 3
local W = 400
local ROW_H = 20
local TITLE_H = 22
local STATUS_H = 50
local Y_STATUS = TITLE_H + 6
local Y_BODY = Y_STATUS + STATUS_H + 6
local CTRL_W = 150
local LABEL_W = W - 2 * PAD - CTRL_W - 6
local HELP_H = 34

local C = ui.palette({on = {255, 52, 96, 64}, off = {255, 46, 50, 60}, section = {255, 24, 30, 42}})
local WHITE, DIM, GOLD, GREEN = ui.WHITE, ui.DIM, ui.GOLD, ui.GREEN

local FONTS = {'Grammara', 'Arial', 'Consolas', 'Tahoma', 'Verdana', 'Trebuchet MS', 'Segoe UI'}

local MODE_NAMES = {popup = 'Pop up on changes', always = 'Always on screen', off = 'Off'}
local MODES = {'popup', 'always', 'off'}

-- Set by Panel.init
local settings, save, act, hud

local function cfg() return settings.panel end

--------------------------------------------------------------------------------------------------
-- Rows. t = 'header' | 'bool' | 'num' | 'choice' | 'font' | 'button'
--------------------------------------------------------------------------------------------------
local ROWS = {
    {t = 'header', label = 'Display'},
    {t = 'choice', label = 'Display mode', opts = MODES, names = MODE_NAMES,
     get = function() return settings.display end, set = function(v) act.set_display(v) end,
     help = 'Pop up on changes: shows for a while when DI moves or a Dynamis [D] zone opens. Always: stays up. Off: never shows.'},
    {t = 'num', label = 'Pop-up length', min = 5, max = 300, step = 5, suffix = 's',
     get = function() return settings.popup_seconds end, set = function(v) act.set_popup_seconds(v) end,
     help = 'How long the display stays up after a change (pop-up mode).'},
    {t = 'bool', label = 'Show Dynamis [D]',
     get = function() return settings.dyna end, set = function(v) act.set_dyna(v) end,
     help = 'Dynamis Divergence zones from whereisdyna.dtrm.uk under the DI location. Off also stops checking that site.'},
    {t = 'font', label = 'Font',
     get = function() return settings.hud.font end, set = function(v) hud.font(v) end,
     help = 'Font of the display. Click for the next font, right-click for the previous one.'},
    {t = 'num', label = 'Text size', min = 6, max = 24, step = 1,
     get = function() return settings.hud.size end, set = function(v) hud.size(v) end,
     help = 'Text size of the display (default 8, like EnemyBar2).'},
    {t = 'button', label = 'Preview the display', text = 'Show it',
     set = function() act.preview() end,
     help = 'Shows the display for the pop-up length so you can see or drag it, whatever the mode.'},
    {t = 'button', label = 'Display position', text = 'Reset',
     set = function() act.reset_pos() end,
     help = 'Moves the display back to its starting spot (in case it ended up off screen).'},

    {t = 'header', label = 'Checking'},
    {t = 'bool', label = 'Only in towns and DI zones',
     get = function() return settings.town_only end, set = function(v) act.set_town(v) end,
     help = 'Each check pauses the game for a moment. On: checks only run in towns and Escha - Zi\'Tah, Escha - Ru\'Aun and Reisenjima.'},
    {t = 'button', label = 'Check right now', text = 'Check',
     set = function() act.check_now() end,
     help = 'Asks whereisdi.com (and the Dynamis tracker) right now, wherever you are.'},
    {t = 'bool', label = 'Share DI reports',
     get = function() return settings.send end, set = function(v) act.set_send(v) end,
     help = 'When a Unity leader announces DI, send it to whereisdi.com so other players see it. This is how the site gets its data.'},

    {t = 'header', label = 'One-Touch Button'},
    {t = 'bool', label = 'One-Touch Button (DI)',
     get = function() return cfg().show_button ~= false end,
     set = function(v) cfg().show_button = v; save(); Panel.build_button() end,
     help = 'The gold DI button that opens this panel. Drag it anywhere; it snaps to the other One-Touch Buttons. //di config still works without it.'},
    {t = 'bool', label = 'Lock the One-Touch Button',
     get = function() return cfg().button_locked == true end,
     set = function(v) cfg().button_locked = v; save(); Panel.build_button() end,
     help = 'Stop the DI button from being dragged. Clicking it still opens this panel.'},
}
Panel.ROWS = ROWS

local function height()
    return Y_BODY + #ROWS * (ROW_H + GAP) + HELP_H + PAD
end

--------------------------------------------------------------------------------------------------
-- State and window
--------------------------------------------------------------------------------------------------
local state = {open = false, hover_id = nil, msg = nil, msg_until = 0}
Panel.state = state

local render, build

local win = ui.window{
    pos = function() return cfg().pos end,
    save = function() save() end,
    width = W,
    height = height,
    font = function() return 'Consolas', 10 end,
    title_h = TITLE_H,
    render = function() render() end,
    on_hover = function(id) state.hover_id = id end,
}
Panel.win = win

local function index_of(list, v)
    for i, x in ipairs(list) do if x == v then return i end end
    return nil
end

local function step(row, dir)
    if row.t == 'bool' then
        row.set(not row.get())
    elseif row.t == 'button' then
        row.set()
    elseif row.t == 'num' then
        local n = tonumber(row.get()) or row.min
        local nv = math.max(row.min, math.min(row.max, n + dir * (row.step or 1)))
        if nv ~= n then row.set(nv) end
    elseif row.t == 'choice' or row.t == 'font' then
        local list = row.t == 'font' and FONTS or row.opts
        local i = index_of(list, row.get()) or (dir > 0 and 0 or 1)
        row.set(list[(i - 1 + dir) % #list + 1])
    end
    render()
end
Panel.step = step

local function show_value(row)
    if row.t == 'bool' then return row.get() and (GREEN .. 'ON') or (DIM .. 'OFF') end
    if row.t == 'button' then return GOLD .. row.text end
    if row.t == 'num' then return WHITE .. tostring(row.get()) .. (row.suffix or '') end
    if row.t == 'choice' then
        local v = row.get()
        return WHITE .. ui.short((row.names and row.names[v]) or tostring(v), 18)
    end
    return WHITE .. ui.short(tostring(row.get()), 18)
end

--------------------------------------------------------------------------------------------------
-- Status lines
--------------------------------------------------------------------------------------------------
local function rgb(c) return ('\\cs(%d,%d,%d)'):format(c[1], c[2], c[3]) end

local function ago(seconds)
    if not seconds or seconds < 0 then return '' end
    if seconds < 60 then return ('%ds ago'):format(seconds) end
    if seconds < 3600 then return ('%dm ago'):format(math.floor(seconds / 60)) end
    return ('%dh%02dm ago'):format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60))
end

function Panel.status_text()
    local st = hud.status()
    local info = act.status()
    local col = hud.colours
    local now = os.time()

    -- DI
    local p = hud.parse(st.location)
    local di = rgb(p.colour) .. p.zone .. (p.status and ('  ' .. p.status) or '')
    if st.timestamp and st.timestamp > 0 then di = di .. '  ' .. ago(now - st.timestamp) end
    local lines = {DIM .. 'DI:  ' .. di}

    -- Dynamis: open zones, else the next one to open
    local dy
    if not st.dyna_enabled then
        dy = DIM .. 'off'
    elseif st.dyna_zones then
        local elapsed = (now - (st.dyna_fetched or now)) / 60
        local open, next_zone, next_left = {}, nil, nil
        for _, z in ipairs(st.dyna_zones) do
            if z.status == 'open' then
                open[#open + 1] = hud.short_dyna_name(z.name)
            elseif z.status == 'closed' and z.minutes_until then
                local left = z.minutes_until - elapsed
                if not next_left or left < next_left then next_zone, next_left = z, left end
            end
        end
        if #open > 0 then
            dy = rgb(col.active) .. table.concat(open, ', ') .. ' open'
        elseif next_zone then
            dy = rgb(col.dim) .. 'none open, ' .. hud.short_dyna_name(next_zone.name) ..
                ' in ' .. math.max(0, math.floor(next_left)) .. 'm'
        else
            dy = DIM .. 'none open'
        end
    elseif st.dyna_err then
        dy = rgb(col.error) .. 'unavailable'
    else
        dy = DIM .. 'no data yet'
    end
    lines[2] = DIM .. 'Dyna: ' .. dy

    -- Checks
    local where = info.checks_here and (GREEN .. 'checks run here') or (GOLD .. 'no checks here (not a town or DI zone)')
    local last = info.last_refresh > 0 and ('last check ' .. ago(now - info.last_refresh)) or 'not checked yet'
    if info.idle then where = GOLD .. 'idle 5 min, no checks until you do something' end
    if settings.display == 'off' then where = DIM .. 'display off, no checks' end
    lines[3] = DIM .. last .. '  ' .. where
    return table.concat(lines, '\n')
end

--------------------------------------------------------------------------------------------------
-- Building the widgets
--------------------------------------------------------------------------------------------------
build = function()
    win:clear()
    if not state.open then return end
    local H = height()

    win:add('bg', 0, 0, W, H, {color = C.window, label = false})
    win:add('title', 0, 0, W, TITLE_H, {color = C.bar, text = GOLD .. 'WhereisDI' .. DIM .. '   drag this bar to move'})
    win:add('close', W - 24, 2, 22, TITLE_H - 4, {text = 'X', text_dy = 1, on_click = function() Panel.close() end})
    win:add('status', PAD, Y_STATUS, W - 2 * PAD, STATUS_H, {color = C.help, text = ''})

    for ri, row in ipairs(ROWS) do
        local y = Y_BODY + (ri - 1) * (ROW_H + GAP)
        local d = {row = ri}
        if row.t == 'header' then
            win:add('hdr:' .. ri, PAD, y, W - 2 * PAD, ROW_H, {color = C.section, text = GOLD .. row.label})
        else
            local click = function() step(row, 1) end
            local rclick = function() step(row, -1) end
            local toggles = row.t == 'bool' or row.t == 'button'
            win:add('lbl:' .. ri, PAD, y, LABEL_W, ROW_H, {color = C.entry, text = row.label, data = d,
                on_click = toggles and click or function() end})
            local cx = PAD + LABEL_W + 6
            if row.t == 'num' then
                win:add('minus:' .. ri, cx, y, 26, ROW_H, {text = ' -', data = d, on_click = rclick})
                win:add('val:' .. ri, cx + 29, y, CTRL_W - 58, ROW_H, {color = C.slot, text = '', data = d, on_click = function() end})
                win:add('plus:' .. ri, cx + CTRL_W - 26, y, 26, ROW_H, {text = ' +', data = d, on_click = click})
            else
                win:add('val:' .. ri, cx, y, CTRL_W, ROW_H, {text = '', data = d, on_click = click,
                    on_right = (not toggles) and rclick or nil})
            end
        end
    end

    win:add('help', PAD, H - PAD - HELP_H, W - 2 * PAD, HELP_H, {color = C.help, text = ''})
    win:place()
end

local function hovered_row()
    local w = state.hover_id and win:get(state.hover_id)
    return w and w.data and w.data.row
end

render = function()
    if not state.open then return end
    for ri, row in ipairs(ROWS) do
        local val = win:get('val:' .. ri)
        if val then
            val.label:text(show_value(row))
            local base = C.slot
            if row.t == 'bool' then base = row.get() and C.on or C.off end
            if row.t == 'button' then base = C.button end
            ui.set_color(val, row.t ~= 'num' and win:hover_color(val, base) or base)
        end
        for _, part in ipairs({'minus:', 'plus:', 'lbl:'}) do
            local w = win:get(part .. ri)
            if w then ui.set_color(w, win:hover_color(w, part == 'lbl:' and C.entry or C.button)) end
        end
    end
    local close = win:get('close')
    if close then ui.set_color(close, win:hover_color(close, C.button)) end

    win:set_text('status', Panel.status_text())

    local help
    local hr = hovered_row()
    if state.msg and os.clock() < state.msg_until then
        help = GOLD .. state.msg
    elseif hr and ROWS[hr] then
        help = WHITE .. (ROWS[hr].help or ROWS[hr].label)
    else
        help = DIM .. 'Click a setting to change it. Choices and fonts: click = next, right-click = previous.'
    end
    win:set_text('help', ui.wrap(help, ui.chars(W - 2 * PAD, 10), 2))
    win:apply_visibility()
end

--------------------------------------------------------------------------------------------------
-- Public
--------------------------------------------------------------------------------------------------
function Panel.message(s) state.msg = s; state.msg_until = os.clock() + 4; render() end

function Panel.is_open() return state.open end

-- True when (x, y) is over the open panel or the DI button
function Panel.over(x, y)
    return (state.open and win:inside(x, y)) or (Panel.button:is_open() and Panel.button:inside(x, y)) or false
end

-- Keep the panel reachable if it was dragged off screen or the resolution changed.
local function clamp_on_screen()
    local p = cfg().pos
    local ws = windower.get_windower_settings and windower.get_windower_settings() or {}
    local sw, sh = ws.ui_x_res or 1920, ws.ui_y_res or 1080
    local nx = math.max(0, math.min(tonumber(p.x) or 0, sw - W))
    local ny = math.max(0, math.min(tonumber(p.y) or 0, sh - TITLE_H))
    if nx ~= p.x or ny ~= p.y then p.x, p.y = nx, ny; save() end
end

function Panel.open()
    clamp_on_screen()
    state.open = true
    win:open()
    build()
    render()
end

function Panel.close()
    state.open = false
    win:close()
    win:clear()
end

function Panel.toggle() if state.open then Panel.close() else Panel.open() end end

-- Once a second from the addon's prerender: keep the status lines current.
function Panel.tick() if state.open then render() end end

-- Redraw after a setting changed from a command
function Panel.refresh() if state.open then render() end end

--------------------------------------------------------------------------------------------------
-- The "DI" button: same shape, size, colors and font as the Hub, EB2, SB and Trust buttons, and
-- snaps to them when dropped nearby (LinkUI's button dock).
-- Drag it to move it (unless locked); a click (less than 3 pixels of movement) opens the panel.
--------------------------------------------------------------------------------------------------
local BW, BH = ui.BUTTON_W, ui.BUTTON_H
local DOCK_NAME = 'DI'
local press_pos
local button
button = ui.window{
    pos = function() return cfg().button end,
    width = BW, height = BH,
    font = function() return 'Consolas', 10 end,
    title_h = BH,
    render = function()
        local b = button:get('b')
        if b then button:set_color(b, Panel.button_hover and C.hover or C.bar) end
    end,
    on_moved = function()
        local p = cfg().button
        if press_pos and math.abs(p.x - press_pos.x) < 3 and math.abs(p.y - press_pos.y) < 3 then
            p.x, p.y = press_pos.x, press_pos.y   -- a click, not a drag
            button:place()
            Panel.toggle()
        else
            p.x, p.y = ui.dock.snap(DOCK_NAME, p.x, p.y, BW, BH)
            button:place()
            ui.dock.set(DOCK_NAME, p.x, p.y, BW, BH)
            save()
        end
    end,
}
Panel.button = button

-- Starting spot: last in the row Hub 110, EB2 160, SB 210, Trust 260, DI 310 (46 wide, 4 apart),
-- bottom-left above the compass.
function Panel.default_button_pos()
    local ws = windower.get_windower_settings and windower.get_windower_settings() or {}
    return {x = 310, y = math.max(100, (ws.ui_y_res or 1080) - 340)}
end

function Panel.build_button()
    button:clear()
    local c = cfg()
    if not c.button or not tonumber(c.button.x) or c.button.x < -5000 then c.button = Panel.default_button_pos() end
    -- the old starting spot (x 198) is now SB's: move to the new one
    if c.button.x == 198 and c.button.y == Panel.default_button_pos().y then c.button = Panel.default_button_pos(); save() end
    if c.show_button == false then button:close(); ui.dock.set(DOCK_NAME); return end
    local info = windower.ffxi.get_info()
    if not (info and info.logged_in) then button:close(); ui.dock.set(DOCK_NAME); return end
    button:add('b', 0, 0, BW, BH, {color = C.bar, text = GOLD .. 'DI', center = true,
        on_click = c.button_locked and function() Panel.toggle() end or nil})
    button:open()
    button:apply_visibility()
    ui.dock.set(DOCK_NAME, c.button.x, c.button.y, BW, BH)
end

function Panel.hide_button() button:close(); ui.dock.set(DOCK_NAME) end

windower.register_event('mouse', function(kind, x, y, delta, blocked)
    if blocked then return end
    if kind == 1 and cfg().button then press_pos = {x = cfg().button.x, y = cfg().button.y} end
    if kind == 0 then
        local over = button:is_open() and button:inside(x, y) or false
        if over ~= (Panel.button_hover or false) then
            Panel.button_hover = over
            local b = button:get('b')
            if b then button:set_color(b, over and C.hover or C.bar) end
        end
    end
    if button:mouse(kind, x, y, delta) then return true end
    if not state.open then return end
    if win:mouse(kind, x, y, delta) then return true end
end)

-- ctx: settings, save(), hud, actions (set_display, set_popup_seconds, set_town, set_dyna, set_send,
--      check_now, preview, reset_pos, status)
function Panel.init(ctx)
    settings, save, act, hud = ctx.settings, ctx.save, ctx.actions, ctx.hud
    hud.blocker = Panel.over
end

return Panel
