-- Crafting labs placed in game from the creator panel and persisted to
-- data/labs.json. Placement coordinates come from the admin's SERVER-side ped
-- position — the client never submits coords. Proximity for crafting is
-- validated against this list on the server.
Labs = {}

local DATA_FILE = 'data/labs.json'
local labs = {}

local allowedModels = {}
for _, m in ipairs(Config.Crafting.PropModels) do allowedModels[m.model] = true end

local function save()
    SaveResourceFile(GetCurrentResourceName(), DATA_FILE, json.encode(labs), -1)
end

local function broadcast()
    TriggerClientEvent('nexdev_drugcreator:client:labsUpdated', -1, labs)
end

local function sanitizeLab(raw)
    if type(raw) ~= 'table' or type(raw.coords) ~= 'table' then return nil end
    local labType = raw.type == 'prop' and 'prop' or 'circle'
    local model = nil
    if labType == 'prop' then
        model = Util.SanitizeName(raw.model)
        if not model or not allowedModels[model] then return nil end
    end
    local x, y, z = tonumber(raw.coords.x), tonumber(raw.coords.y), tonumber(raw.coords.z)
    if not x or not y or not z then return nil end
    return {
        id = type(raw.id) == 'string' and raw.id:sub(1, 32) or Util.Token(),
        type = labType,
        model = model,
        coords = { x = Util.Round(x, 2), y = Util.Round(y, 2), z = Util.Round(z, 2) },
        heading = Util.Round(Util.Clamp(raw.heading, 0, 360), 1),
        radius = Util.Round(Util.Clamp(raw.radius, 1.5, 15.0), 1),
    }
end

function Labs.GetAll() return labs end

--- SERVER-side proximity check used by crafting.
function Labs.IsNear(src, grace)
    for _, lab in ipairs(labs) do
        local coords = vec3(lab.coords.x, lab.coords.y, lab.coords.z)
        if Util.PlayerDistance(src, coords) <= (lab.radius + (grace or 2.0)) then
            return true
        end
    end
    return false
end

CreateThread(function()
    local content = LoadResourceFile(GetCurrentResourceName(), DATA_FILE)
    local decoded = content and json.decode(content)
    if type(decoded) == 'table' then
        for _, raw in ipairs(decoded) do
            local lab = sanitizeLab(raw)
            if lab then labs[#labs + 1] = lab end
        end
    end
    Util.Debug(('loaded %d labs'):format(#labs))
end)

Callback.Register('getLabs', function()
    return labs
end)

Callback.Register('addLab', function(src, payload)
    if not Bridge.IsAdmin(src) then return { ok = false, error = 'not authorized' } end
    if not Util.RateLimit(src, 'addLab', 1000) then return { ok = false, error = 'slow down' } end
    if #labs >= 100 then return { ok = false, error = 'lab limit reached' } end

    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return { ok = false, error = 'no ped' } end
    local pos = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)

    local labType = type(payload) == 'table' and payload.type or 'circle'
    local x, y = pos.x, pos.y
    if labType == 'prop' then
        -- Place the table ~1.5m in front of the admin so it doesn't clip them.
        local rad = math.rad(heading)
        x = x - math.sin(rad) * 1.5
        y = y + math.cos(rad) * 1.5
    end

    local lab = sanitizeLab({
        type = labType,
        model = type(payload) == 'table' and payload.model or nil,
        coords = { x = x, y = y, z = pos.z - 0.98 },
        heading = heading,
        radius = type(payload) == 'table' and payload.radius or Config.Crafting.DefaultRadius,
    })
    if not lab then return { ok = false, error = 'invalid lab (unknown prop model?)' } end

    labs[#labs + 1] = lab
    save()
    broadcast()
    Util.Debug(('lab %s placed by %s'):format(lab.id, GetPlayerName(src)))
    return { ok = true, labs = labs }
end)

Callback.Register('removeLab', function(src, payload)
    if not Bridge.IsAdmin(src) then return { ok = false, error = 'not authorized' } end
    local id = type(payload) == 'table' and payload.id or nil
    if type(id) ~= 'string' then return { ok = false, error = 'bad id' } end

    for i, lab in ipairs(labs) do
        if lab.id == id then
            table.remove(labs, i)
            save()
            broadcast()
            return { ok = true, labs = labs }
        end
    end
    return { ok = false, error = 'unknown lab' }
end)

-- Client asks to open the craft panel from a lab interaction; proximity is
-- verified here before anything opens.
RegisterNetEvent('nexdev_drugcreator:server:openCraft', function()
    local src = source
    if not Util.RateLimit(src, 'openCraft', 1000) then return end
    if not Labs.IsNear(src) then
        Bridge.Notify(src, 'There is nothing to craft with here', 'error')
        return
    end
    TriggerClientEvent('nexdev_drugcreator:client:openPanel', src, 'craft')
end)
