-- Renders ingredient gather spots and their interaction. The gather itself is
-- paced by the SERVER (the callback only resolves after the server-side
-- timer + re-validation) — the animation here is purely cosmetic.
local pickups = {}
local props = {}        -- pickup id → object handle
local zones = {}        -- pickup id → target zone id/name
local availableAt = {}  -- pickup id → GetGameTimer() ms when it respawns
local busy = false

-- Interaction mode comes from the in-game admin config ('target' | 'marker'),
-- falling back to marker + E automatically when no target resource runs.
local useTarget = false
local function resolveInteraction()
    local mode = RS.Get('pickup_interaction', Config.Pickups.UseTarget and 'target' or 'marker')
    useTarget = mode == 'target' and Bridge.Target ~= nil
end

local function isAvailable(id)
    local at = availableAt[id]
    return not at or GetGameTimer() >= at
end

local function setPropVisible(id, visible)
    local obj = props[id]
    if obj and DoesEntityExist(obj) then
        SetEntityVisible(obj, visible, false)
        SetEntityCollision(obj, visible, visible)
    end
end

local animPresets
local function getAnimPreset(id)
    if not animPresets then
        animPresets = {}
        for _, a in ipairs(Config.Pickups.Animations) do animPresets[a.id] = a end
    end
    return animPresets[id] or animPresets[Config.Pickups.Animations[1] and Config.Pickups.Animations[1].id]
end

--- Plays the pickup's configured gather animation. Cosmetic only — the
--- gather itself is paced and validated by the server.
local function playGatherAnim(pickup)
    local ped = PlayerPedId()
    local preset = getAnimPreset(pickup.anim)
    if not preset then return end

    if preset.type == 'scenario' then
        -- Scenarios fail to start while another task is running (e.g. right
        -- after walking up), so stop the ped first.
        ClearPedTasks(ped)
        TaskStartScenarioInPlace(ped, preset.name, 0, true)
    else
        RequestAnimDict(preset.dict)
        local deadline = GetGameTimer() + 5000
        while not HasAnimDictLoaded(preset.dict) and GetGameTimer() < deadline do Wait(10) end
        if HasAnimDictLoaded(preset.dict) then
            -- flag 1 = loop, so short clips (crouch grab) repeat until cleared
            TaskPlayAnim(ped, preset.dict, preset.anim, 4.0, -4.0, -1, 1, 0, false, false, false)
        end
    end
end

local function doGather(pickup)
    if busy or not isAvailable(pickup.id) then return end
    busy = true

    playGatherAnim(pickup)

    local result = Callback.Await('collectPickup', { id = pickup.id },
        (pickup.gatherTime + 5) * 1000)

    ClearPedTasksImmediately(PlayerPedId())
    busy = false

    if not result then return end
    if not result.ok and result.error then
        Bridge.Notify(result.error, 'error')
    end
end

local function spawnProp(pickup)
    if pickup.model == 'none' then return end
    local model = joaat(pickup.model)
    RequestModel(model)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < deadline do Wait(10) end
    if not HasModelLoaded(model) then return end

    local obj = CreateObjectNoOffset(model, pickup.coords.x, pickup.coords.y, pickup.coords.z, false, false, false)
    SetEntityHeading(obj, pickup.heading or 0.0)
    FreezeEntityPosition(obj, true)
    SetModelAsNoLongerNeeded(model)
    props[pickup.id] = obj

    if not isAvailable(pickup.id) then setPropVisible(pickup.id, false) end

    if useTarget then
        Bridge.AddPedTarget(obj, 'Gather', 'fa-solid fa-hand', function()
            doGather(pickup)
        end)
    end
end

local function addZone(pickup)
    if not useTarget or pickup.model ~= 'none' then return end
    local coords = vec3(pickup.coords.x, pickup.coords.y, pickup.coords.z)
    if Bridge.Target == 'ox' then
        zones[pickup.id] = exports.ox_target:addSphereZone({
            coords = vec3(coords.x, coords.y, coords.z + 0.5),
            radius = pickup.radius,
            options = {
                {
                    name = 'nexdev_drugcreator_pickup_' .. pickup.id,
                    label = 'Gather',
                    icon = 'fa-solid fa-hand',
                    onSelect = function() doGather(pickup) end,
                },
            },
        })
    elseif Bridge.Target == 'qb' then
        local zoneName = 'nexdev_drugcreator_pickup_' .. pickup.id
        exports['qb-target']:AddCircleZone(zoneName, coords, pickup.radius, { useZ = true }, {
            options = {
                { label = 'Gather', icon = 'fa-solid fa-hand', action = function() doGather(pickup) end },
            },
            distance = pickup.radius,
        })
        zones[pickup.id] = zoneName
    end
end

local function clearAll()
    for id, obj in pairs(props) do
        if DoesEntityExist(obj) then
            if useTarget then Bridge.RemovePedTarget(obj) end
            DeleteEntity(obj)
        end
        props[id] = nil
    end
    for id, zone in pairs(zones) do
        if Bridge.Target == 'ox' then
            exports.ox_target:removeZone(zone)
        elseif Bridge.Target == 'qb' then
            exports['qb-target']:RemoveZone(zone)
        end
        zones[id] = nil
    end
end

local function rebuild(list, keepTimers)
    clearAll()
    resolveInteraction()
    pickups = list or {}
    local now = GetGameTimer()
    if not keepTimers then
        availableAt = {}
        for _, pickup in ipairs(pickups) do
            if pickup.availableIn and pickup.availableIn > 0 then
                availableAt[pickup.id] = now + pickup.availableIn * 1000
            end
        end
    end
    for _, pickup in ipairs(pickups) do
        spawnProp(pickup)
        addZone(pickup)
    end
end

-- Admin changed the interaction mode in the Config tab → re-wire everything,
-- keeping the local respawn timers intact.
AddEventHandler('nexdev_drugcreator:client:rsRefresh', function()
    rebuild(pickups, true)
end)

RegisterNetEvent('nexdev_drugcreator:client:pickupsUpdated', function(list)
    rebuild(list)
    SendNUIMessage({ action = 'pickupsUpdated', pickups = list })
end)

RegisterNetEvent('nexdev_drugcreator:client:pickupDepleted', function(id, respawn)
    availableAt[id] = GetGameTimer() + respawn * 1000
    setPropVisible(id, false)
end)

CreateThread(function()
    Wait(2000)
    local result
    repeat
        result = Callback.Await('getPickups')
        if not result then Wait(5000) end
    until result
    rebuild(result)

    -- Respawn watcher: re-show props whose cooldown elapsed.
    while true do
        Wait(1000)
        for id, at in pairs(availableAt) do
            if GetGameTimer() >= at then
                availableAt[id] = nil
                setPropVisible(id, true)
            end
        end
    end
end)

-- Marker + interact key fallback (also draws markers for 'none'-model spots).
CreateThread(function()
    while true do
        local sleep = 1000
        local pos = GetEntityCoords(PlayerPedId())
        for _, pickup in ipairs(pickups) do
            local coords = vec3(pickup.coords.x, pickup.coords.y, pickup.coords.z)
            local dist = #(pos - coords)
            if dist < 30.0 and isAvailable(pickup.id) then
                sleep = 0
                if pickup.model == 'none' then
                    DrawMarker(1, coords.x, coords.y, coords.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                        pickup.radius * 2.0, pickup.radius * 2.0, 0.5, 56, 189, 248, 90, false, false, 2, false, nil, nil, false)
                end
                if not useTarget and dist < pickup.radius and not busy then
                    BeginTextCommandDisplayHelp('STRING')
                    AddTextComponentSubstringPlayerName('Press ~b~[E]~s~ to gather')
                    EndTextCommandDisplayHelp(0, false, false, -1)
                    if IsControlJustPressed(0, Config.Pickups.InteractKey) then
                        doGather(pickup)
                    end
                end
            end
        end
        Wait(sleep)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then clearAll() end
end)
