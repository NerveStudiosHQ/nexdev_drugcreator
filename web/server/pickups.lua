-- Ingredient gather spots placed in game from the creator panel, persisted to
-- data/pickups.json. Collection is fully server-authoritative:
--  • placement coords come from the admin's SERVER-side ped
--  • proximity, respawn cooldown and gather duration are enforced here — the
--    gather timer runs ON the server, so a client can't skip the wait
--  • the spot is reserved during a gather so two players can't double-collect
Pickups = {}

local DATA_FILE = 'data/pickups.json'
local pickups = {}
local depletedUntil = {} -- id → os.time() when it respawns (runtime only)
local reserved = {}      -- id → true while someone is mid-gather
local gathering = {}     -- src → true while that player is mid-gather

local allowedModels = {}
for _, m in ipairs(Config.Pickups.PropModels) do allowedModels[m.model] = true end

local allowedAnims = {}
for _, a in ipairs(Config.Pickups.Animations) do allowedAnims[a.id] = true end
local defaultAnim = Config.Pickups.Animations[1] and Config.Pickups.Animations[1].id or 'pick'

local function save()
    SaveResourceFile(GetCurrentResourceName(), DATA_FILE, json.encode(pickups), -1)
end

--- Client view of the list: includes seconds until each spot respawns.
local function clientList()
    local now = os.time()
    local out = {}
    for i, p in ipairs(pickups) do
        local availableIn = 0
        local until_ = depletedUntil[p.id]
        if reserved[p.id] then
            availableIn = 30 -- mid-gather; real state follows via pickupDepleted
        elseif until_ and until_ > now then
            availableIn = until_ - now
        end
        out[i] = {
            id = p.id, item = p.item, model = p.model, coords = p.coords,
            heading = p.heading, radius = p.radius, gatherTime = p.gatherTime,
            amountMin = p.amountMin, amountMax = p.amountMax, respawn = p.respawn,
            anim = p.anim, availableIn = availableIn,
        }
    end
    return out
end

local function broadcast()
    TriggerClientEvent('nexdev_drugcreator:client:pickupsUpdated', -1, clientList())
end

local function sanitizePickup(raw)
    if type(raw) ~= 'table' or type(raw.coords) ~= 'table' then return nil end
    local item = Util.SanitizeName(raw.item)
    if not item then return nil end
    local model = Util.SanitizeName(raw.model) or 'none'
    if not allowedModels[model] then return nil end
    local x, y, z = tonumber(raw.coords.x), tonumber(raw.coords.y), tonumber(raw.coords.z)
    if not x or not y or not z then return nil end

    local amountMin = math.floor(Util.Clamp(raw.amountMin, 1, 100))
    local amountMax = math.floor(Util.Clamp(raw.amountMax, amountMin, 100))
    local anim = type(raw.anim) == 'string' and allowedAnims[raw.anim] and raw.anim or defaultAnim
    return {
        id = type(raw.id) == 'string' and raw.id:sub(1, 32) or Util.Token(),
        item = item,
        model = model,
        anim = anim,
        amountMin = amountMin,
        amountMax = amountMax,
        respawn = math.floor(Util.Clamp(raw.respawn, 5, 3600)),
        gatherTime = math.floor(Util.Clamp(raw.gatherTime, 1, 30)),
        coords = { x = Util.Round(x, 2), y = Util.Round(y, 2), z = Util.Round(z, 2) },
        heading = Util.Round(Util.Clamp(raw.heading, 0, 360), 1),
        radius = Util.Round(Util.Clamp(raw.radius, 1.5, 10.0), 1),
    }
end

function Pickups.GetAll() return pickups end

local function findPickup(id)
    for i, p in ipairs(pickups) do
        if p.id == id then return p, i end
    end
end

CreateThread(function()
    local content = LoadResourceFile(GetCurrentResourceName(), DATA_FILE)
    local decoded = content and json.decode(content)
    if type(decoded) == 'table' then
        for _, raw in ipairs(decoded) do
            local p = sanitizePickup(raw)
            if p then pickups[#pickups + 1] = p end
        end
    end
    Util.Debug(('loaded %d pickups'):format(#pickups))
end)

Callback.Register('getPickups', function()
    return clientList()
end)

-- ── Admin placement ─────────────────────────────────────────────────────────
Callback.Register('addPickup', function(src, payload)
    if not Bridge.IsAdmin(src) then return { ok = false, error = 'not authorized' } end
    if not Util.RateLimit(src, 'addPickup', 1000) then return { ok = false, error = 'slow down' } end
    if #pickups >= Config.Pickups.MaxPickups then return { ok = false, error = 'pickup limit reached' } end

    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return { ok = false, error = 'no ped' } end
    local pos = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)

    local hasModel = type(payload) == 'table' and payload.model and payload.model ~= 'none'
    local x, y = pos.x, pos.y
    if hasModel then
        local rad = math.rad(heading)
        x = x - math.sin(rad) * 1.2
        y = y + math.cos(rad) * 1.2
    end

    local p = payload or {}
    local pickup = sanitizePickup({
        item = p.item,
        model = p.model,
        anim = p.anim,
        amountMin = p.amountMin,
        amountMax = p.amountMax,
        respawn = p.respawn,
        gatherTime = p.gatherTime,
        radius = p.radius,
        coords = { x = x, y = y, z = pos.z - 0.98 },
        heading = heading,
    })
    if not pickup then return { ok = false, error = 'invalid pickup (item / model)' } end

    pickups[#pickups + 1] = pickup
    save()
    broadcast()
    Util.Debug(('pickup %s (%s) placed by %s'):format(pickup.id, pickup.item, GetPlayerName(src)))
    return { ok = true, pickups = pickups }
end)

Callback.Register('removePickup', function(src, payload)
    if not Bridge.IsAdmin(src) then return { ok = false, error = 'not authorized' } end
    local id = type(payload) == 'table' and payload.id or nil
    if type(id) ~= 'string' then return { ok = false, error = 'bad id' } end

    local _, index = findPickup(id)
    if not index then return { ok = false, error = 'unknown pickup' } end
    table.remove(pickups, index)
    depletedUntil[id] = nil
    reserved[id] = nil
    save()
    broadcast()
    return { ok = true, pickups = pickups }
end)

-- ── Collection ──────────────────────────────────────────────────────────────
local function isNearPickup(src, pickup, grace)
    local coords = vec3(pickup.coords.x, pickup.coords.y, pickup.coords.z)
    return Util.PlayerDistance(src, coords) <= (pickup.radius + (grace or 3.0))
end

Callback.Register('collectPickup', function(src, payload)
    local id = type(payload) == 'table' and payload.id or nil
    local pickup = type(id) == 'string' and findPickup(id) or nil
    if not pickup then return { ok = false, error = 'nothing here' } end
    if gathering[src] then return { ok = false, error = 'busy' } end
    if not Util.RateLimit(src, 'collect', 1500) then return { ok = false, error = 'slow down' } end

    local now = os.time()
    if reserved[pickup.id] or (depletedUntil[pickup.id] and depletedUntil[pickup.id] > now) then
        return { ok = false, error = 'There is nothing left to gather here' }
    end
    if not isNearPickup(src, pickup) then
        return { ok = false, error = 'too far away' }
    end

    -- Reserve the spot and pace the gather ON the server.
    reserved[pickup.id] = true
    gathering[src] = true
    Wait(pickup.gatherTime * 1000)
    gathering[src] = nil

    local function release()
        reserved[pickup.id] = nil
    end

    if not Bridge.GetPlayer(src) then release() return { ok = false } end
    if not isNearPickup(src, pickup) then
        release()
        return { ok = false, error = 'you walked away' }
    end

    local amount = math.random(pickup.amountMin, pickup.amountMax)
    if not Bridge.AddItem(src, pickup.item, amount) then
        release()
        return { ok = false, error = 'your pockets are full' }
    end

    reserved[pickup.id] = nil
    depletedUntil[pickup.id] = os.time() + pickup.respawn
    TriggerClientEvent('nexdev_drugcreator:client:pickupDepleted', -1, pickup.id, pickup.respawn)
    Bridge.Notify(src, ('Gathered %dx %s'):format(amount, pickup.item), 'success')

    return { ok = true, item = pickup.item, amount = amount }
end)

AddEventHandler('playerDropped', function()
    gathering[source] = nil
end)
