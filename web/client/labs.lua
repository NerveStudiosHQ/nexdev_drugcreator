-- Renders placed labs (table props / circle markers), wires up their
-- interaction (third eye when available, marker + key otherwise) and asks the
-- SERVER to open the craft panel — proximity is re-validated there.
local labs = {}
local props = {}   -- lab id → object handle
local zones = {}   -- lab id → target zone id/name

-- Interaction mode comes from the in-game admin config ('target' | 'marker'),
-- falling back to marker + E automatically when no target resource runs.
local useTarget = false
local function resolveInteraction()
    local mode = RS.Get('lab_interaction', Config.Crafting.UseTarget and 'target' or 'marker')
    useTarget = mode == 'target' and Bridge.Target ~= nil
end

local function requestOpenCraft()
    TriggerServerEvent('nexdev_drugcreator:server:openCraft')
end

local function spawnProp(lab)
    local model = joaat(lab.model)
    RequestModel(model)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < deadline do Wait(10) end
    if not HasModelLoaded(model) then return end

    local obj = CreateObjectNoOffset(model, lab.coords.x, lab.coords.y, lab.coords.z, false, false, false)
    SetEntityHeading(obj, lab.heading or 0.0)
    FreezeEntityPosition(obj, true)
    SetModelAsNoLongerNeeded(model)
    props[lab.id] = obj

    if useTarget then
        Bridge.AddPedTarget(obj, 'Use Drug Lab', 'fa-solid fa-flask', requestOpenCraft)
    end
end

local function addZone(lab)
    if not useTarget then return end
    local coords = vec3(lab.coords.x, lab.coords.y, lab.coords.z)
    if Bridge.Target == 'ox' then
        zones[lab.id] = exports.ox_target:addSphereZone({
            coords = vec3(coords.x, coords.y, coords.z + 0.5),
            radius = lab.radius,
            options = {
                {
                    name = 'nexdev_drugcreator_lab_' .. lab.id,
                    label = 'Use Drug Lab',
                    icon = 'fa-solid fa-flask',
                    onSelect = requestOpenCraft,
                },
            },
        })
    elseif Bridge.Target == 'qb' then
        local zoneName = 'nexdev_drugcreator_lab_' .. lab.id
        exports['qb-target']:AddCircleZone(zoneName, coords, lab.radius, { useZ = true }, {
            options = {
                { label = 'Use Drug Lab', icon = 'fa-solid fa-flask', action = requestOpenCraft },
            },
            distance = lab.radius,
        })
        zones[lab.id] = zoneName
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

local function rebuild(newLabs)
    clearAll()
    resolveInteraction()
    labs = newLabs or {}
    for _, lab in ipairs(labs) do
        if lab.type == 'prop' then
            spawnProp(lab)
        else
            addZone(lab)
        end
    end
end

-- Admin changed the interaction mode in the Config tab → re-wire everything.
AddEventHandler('nexdev_drugcreator:client:rsRefresh', function()
    rebuild(labs)
end)

RegisterNetEvent('nexdev_drugcreator:client:labsUpdated', function(newLabs)
    rebuild(newLabs)
    SendNUIMessage({ action = 'labsUpdated', labs = newLabs })
end)

CreateThread(function()
    Wait(2000)
    local result
    repeat
        result = Callback.Await('getLabs')
        if not result then Wait(5000) end
    until result
    rebuild(result)
end)

-- Marker + interact key: markers always show on circle labs so players can
-- find them; the key prompt is the fallback when no target resource is used.
CreateThread(function()
    while true do
        local sleep = 1000
        local pos = GetEntityCoords(PlayerPedId())
        for _, lab in ipairs(labs) do
            local coords = vec3(lab.coords.x, lab.coords.y, lab.coords.z)
            local dist = #(pos - coords)
            if dist < 30.0 then
                sleep = 0
                if lab.type == 'circle' then
                    DrawMarker(1, coords.x, coords.y, coords.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                        lab.radius * 2.0, lab.radius * 2.0, 0.5, 52, 211, 153, 90, false, false, 2, false, nil, nil, false)
                end
                if not useTarget and dist < lab.radius then
                    BeginTextCommandDisplayHelp('STRING')
                    AddTextComponentSubstringPlayerName('Press ~b~[E]~s~ to use the drug lab')
                    EndTextCommandDisplayHelp(0, false, false, -1)
                    if IsControlJustPressed(0, Config.Crafting.InteractKey) then
                        requestOpenCraft()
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
