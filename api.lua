require("socket")
require("strings")
local http = require("socket.http")
local https = require("ssl.https")
local ltn12 = require("ltn12")
local json = require("parse")
local sha = require("sha2")

-- LuaSocket requests are blocking: the game waits until the server answers.
-- A short timeout keeps a slow or dead server from freezing the client.
local REQUEST_TIMEOUT = 5
https.TIMEOUT = REQUEST_TIMEOUT
http.TIMEOUT = REQUEST_TIMEOUT

local search_endpoint = "https://api.whereisdi.com/items/di_location?fields=date_created,location.*&sort=-date_created&limit=1&filter[server][_eq]="
local location_endpoint = "https://api.whereisdi.com/items/di_location"
local user_endpoint = "https://api.whereisdi.com/users"
local mireu_endpoint = "https://api.whereisdi.com/items/di_location?fields=date_created&sort=-date_created&limit=1&filter[location][_in]=00000031000001200000000000000003,00000031000001210000000100000003,00000031000001230000000200000003&filter[server][_eq]="
local debug = false

local function dump(o)
    if type(o) == 'table' then
       local s = '{ '
       for k,v in pairs(o) do
          if type(k) ~= 'number' then k = '"'..k..'"' end
          s = s .. '['..k..'] = ' .. dump(v) .. ','
       end
       return s .. '} '
    else
       return tostring(o)
    end
end

-- Helpers ------------------------------------------------------------------

local function is_value(v)
    return v ~= nil and v ~= json.null
end

-- Seconds to add to a time read as local to get UTC-based epoch time.
-- Uses os.date('!*t') instead of os.date('%z'), which some Windows setups
-- return as a zone name ("Eastern Standard Time") rather than "-0500".
local function utc_offset(t)
    local local_t = os.date('*t', t)
    local utc_t = os.date('!*t', t)
    utc_t.isdst = local_t.isdst
    return os.difftime(os.time(local_t), os.time(utc_t))
end

-- Parses an ISO 8601 UTC time ("2024-03-28T12:34:56.789Z", milliseconds
-- optional) into epoch seconds. Returns nil if the text isn't a date.
local function convert_to_timestamp(date)
    if type(date) ~= 'string' then
        return nil
    end
    local year, month, day, hour, min, sec = date:match("^(%d+)%-(%d+)%-(%d+)T(%d+):(%d+):(%d+)")
    if not year then
        return nil
    end
    local as_local = os.time({
        year = tonumber(year), month = tonumber(month), day = tonumber(day),
        hour = tonumber(hour), min = tonumber(min), sec = tonumber(sec),
    })
    if not as_local then
        return nil
    end
    return as_local + utc_offset(as_local)
end

local function request_age(r_date)
    local timestamp = convert_to_timestamp(r_date)
    if not timestamp then
        return nil, nil
    end
    return os.difftime(os.time(), timestamp), timestamp
end

local function disp_time(time)
    local days = math.floor(time / 86400)
    local hours = math.floor((time % 86400) / 3600)
    local minutes = math.floor((time % 3600) / 60)
    local seconds = math.floor(time % 60)
    return string.format("%d days, %d hours, %d minutes, %d seconds", days, hours, minutes, seconds)
end

local function user_agent()
    return "whereisdi/"..tostring(_addon and _addon.version or "unknown")
end

-- HTTP -----------------------------------------------------------------------

local function get(url)
    local response_body = {}
    local ok, res, code = pcall(https.request, {
        url = url,
        method = "GET",
        headers = { ["user-agent"] = user_agent() },
        sink = ltn12.sink.table(response_body),
    })
    if not ok or not res then
        if debug then log("GET failed: "..tostring(ok and code or res)) end
        return nil, nil
    end
    return code, table.concat(response_body)
end

local function post(endpoint, token, body)
    local response_body = {}

    if debug then
        log("Body: "..body)
    end

    local headers = {
        ["user-agent"] = user_agent(),
        ["content-type"] = "application/json",
        ["content-length"] = tostring(body:len()),
    }

    if token ~= nil and token ~= "" then
        headers["authorization"] = "Bearer "..token
    end

    local ok, res, code = pcall(https.request, {
        url = endpoint,
        method = "POST",
        headers = headers,
        source = ltn12.source.string(body),
        sink = ltn12.sink.table(response_body),
    })

    if not ok then
        if debug then log("POST failed: "..tostring(res)) end
        return nil, nil
    end

    if debug then
        log("Code: "..tostring(code))
        log("Response: "..dump(response_body))
    end

    return code, response_body
end

-- Fetches a URL and returns the first record in its "data" array,
-- or nil plus a message for the player.
local function fetch_first_record(url)
    local code, body = get(url)
    if code ~= 200 or not body then
        return nil, "Unable to contact location server."
    end

    local ok, result = pcall(json.parse, body)
    if not ok or type(result) ~= 'table' or type(result.data) ~= 'table' then
        return nil, "Location server sent an unexpected response."
    end

    local record = result.data[1]
    if type(record) ~= 'table' then
        return nil, nil
    end
    return record
end

-- Public API -----------------------------------------------------------------

local M = { }

-- Exposed for testing.
M._convert_to_timestamp = convert_to_timestamp
M._disp_time = disp_time

local function player_identity(player, server_name)
    local user = sha.sha256(player.."@"..server_name)
    return user, string.sub(user, 1, 42), sha.sha256(user)
end

function M.login(player, server_id, server_name)
    local user, player_hash, token = player_identity(player, server_name)
    local body = '{"first_name":"Player '..player_hash..'", "server":"'..server_id..'", "email":"'..user..'", "token":"'..token..'", "role":"8a1a1e19-4eb4-4779-8c1a-4024f40ed4b4"}'

    post(user_endpoint, nil, body)
end

function M.get_di_location(server)
    local record, err = fetch_first_record(search_endpoint..server)
    if not record then
        return err or "No location results available.", 0
    end

    local loc = record["location"]
    if type(loc) ~= 'table' or not is_value(loc["en_us"]) then
        return "Location unknown (no recent data received)", 0
    end

    local age, timestamp = request_age(record["date_created"])
    local max_age = tonumber(loc["max_age"])

    if not age or (max_age and age > max_age) then
        return "Location unknown (no recent data received)", 0
    end

    return tostring(loc["en_us"]), timestamp
end

function M.get_mireu(server)
    local record, err = fetch_first_record(mireu_endpoint..server)
    if not record then
        return err or "Unable to get last Mireu death time."
    end

    local age = request_age(record["date_created"])
    if not age then
        return "Unable to get last Mireu death time."
    end

    return "Mireu last defeated "..disp_time(math.max(age, 0)).." ago."
end

-- Dynamis Divergence schedule from whereisdyna.dtrm.uk (same for every server).
-- Returns a list of {name, status, message, open_minutes, minutes_until}, or nil plus a message.
local dyna_endpoint = "https://whereisdyna.dtrm.uk/api/zones"

-- "HH:MM" -> minutes after midnight
local function clock_minutes(text)
    if type(text) ~= 'string' then
        return nil
    end
    local h, m = text:match("(%d+):(%d+)%s*$")
    if not h then
        return nil
    end
    return tonumber(h) * 60 + tonumber(m)
end

-- "Available in 1 hour 5 minutes" / "Available in 32 minutes" -> 65 / 32
local function minutes_in(message)
    if type(message) ~= 'string' or not message:lower():find("available in") then
        return nil
    end
    local lower = message:lower()
    local hours = tonumber(lower:match("(%d+)%s*hours?")) or 0
    local mins = tonumber(lower:match("(%d+)%s*min")) or 0
    if hours == 0 and mins == 0 and not lower:find("%d") then
        return nil
    end
    return hours * 60 + mins
end

function M.get_dyna()
    local code, body = get(dyna_endpoint)
    if code ~= 200 or not body then
        return nil, "Unable to contact the Dynamis tracker."
    end
    local ok, result = pcall(json.parse, body)
    if not ok or type(result) ~= 'table' or type(result.zones) ~= 'table' then
        return nil, "Dynamis tracker sent an unexpected response."
    end

    local now_min = clock_minutes(is_value(result.currentTime) and result.currentTime or nil)
    local zones = {}
    for _, z in ipairs(result.zones) do
        if type(z) == 'table' and is_value(z.name) then
            local zone = {
                name = tostring(z.name),
                status = is_value(z.status) and tostring(z.status) or 'unknown',
                message = is_value(z.message) and tostring(z.message) or '',
            }
            local since = clock_minutes(is_value(z.openSince) and z.openSince or nil)
            if since and now_min then
                zone.open_minutes = (now_min - since) % 1440
            end
            zone.minutes_until = minutes_in(zone.message)
            zones[#zones + 1] = zone
        end
    end
    if #zones == 0 then
        return nil, "Dynamis tracker has no zone data."
    end
    return zones
end

M._minutes_in = minutes_in

function M.post_di_location(player, server, location)
    local _, player_hash, token = player_identity(player, res.servers[server].name)
    location = location:gsub("%W","")
    local body = '{"player":"Player '..player_hash..'", "server":"'..server..'", "location":"'..location..'"}'

    post(location_endpoint, token, body)
end

return M
