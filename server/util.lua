Util = {}

local rateBuckets = {}

--- Simple per-player rate limiter. Returns true when the call is allowed.
---@param src number
---@param key string
---@param cooldownMs number
function Util.RateLimit(src, key, cooldownMs)
    local id = ('%s:%s'):format(src, key)
    local now = GetGameTimer()
    local last = rateBuckets[id]
    if last and (now - last) < cooldownMs then
        return false
    end
    rateBuckets[id] = now
    return true
end

AddEventHandler('playerDropped', function()
    local src = tostring(source)
    for id in pairs(rateBuckets) do
        if id:sub(1, #src + 1) == src .. ':' then
            rateBuckets[id] = nil
        end
    end
end)

function Util.Clamp(value, min, max)
    value = tonumber(value) or min
    if value < min then return min end
    if value > max then return max end
    return value
end

function Util.Round(value, decimals)
    local mult = 10 ^ (decimals or 0)
    return math.floor(value * mult + 0.5) / mult
end

--- Strips anything that isn't a safe identifier (item/drug names).
function Util.SanitizeName(str)
    if type(str) ~= 'string' then return nil end
    str = str:gsub('[^%w_%-]', ''):sub(1, 48)
    if #str == 0 then return nil end
    return str:lower()
end

--- Plain text labels: strip control chars & tags, cap length.
function Util.SanitizeLabel(str)
    if type(str) ~= 'string' then return nil end
    str = str:gsub('[%c<>]', ''):sub(1, 48)
    str = str:match('^%s*(.-)%s*$')
    if #str == 0 then return nil end
    return str
end

--- Distance between a player's server-side ped position and a coord.
function Util.PlayerDistance(src, coords)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return math.huge end
    local pos = GetEntityCoords(ped)
    return #(pos - coords)
end

function Util.Debug(...)
    if Config.Debug then
        print('^3[nexdev_drugcreator]^0', ...)
    end
end

--- Generates an unguessable token for offers/sessions.
function Util.Token()
    local t = {}
    for i = 1, 16 do t[i] = string.format('%02x', math.random(0, 255)) end
    return table.concat(t)
end

math.randomseed(os.time())
