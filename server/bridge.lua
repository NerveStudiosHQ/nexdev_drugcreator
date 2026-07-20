Bridge = {}

local framework = Config.Framework
if framework == 'auto' then
    if GetResourceState('qbx_core') == 'started' then framework = 'qbx'
    elseif GetResourceState('qb-core') == 'started' then framework = 'qb'
    elseif GetResourceState('es_extended') == 'started' then framework = 'esx'
    else
        print('^1[nexdev_drugcreator] No supported framework found (qbx_core / qb-core / es_extended)^0')
        framework = 'none'
    end
end
Bridge.Framework = framework

local ESX, QBCore
if framework == 'esx' then
    ESX = exports.es_extended:getSharedObject()
elseif framework == 'qb' then
    QBCore = exports['qb-core']:GetCoreObject()
end

local function getPlayer(src)
    if framework == 'esx' then return ESX.GetPlayerFromId(src) end
    if framework == 'qb' then return QBCore.Functions.GetPlayer(src) end
    if framework == 'qbx' then return exports.qbx_core:GetPlayer(src) end
    return nil
end
Bridge.GetPlayer = getPlayer

function Bridge.GetIdentifier(src)
    local p = getPlayer(src)
    if not p then return nil end
    if framework == 'esx' then return p.identifier end
    return p.PlayerData.citizenid
end

--- Character (roleplay) name, falling back to the account name.
function Bridge.GetCharName(src)
    local p = getPlayer(src)
    if p then
        if framework == 'esx' then
            local ok, name = pcall(function() return p.getName() end)
            if ok and type(name) == 'string' and #name > 0 then return name end
        else
            local ci = p.PlayerData.charinfo
            if ci and ci.firstname then
                return (('%s %s'):format(ci.firstname, ci.lastname or '')):match('^%s*(.-)%s*$')
            end
        end
    end
    return GetPlayerName(src) or 'Unknown'
end

function Bridge.GetItemCount(src, item)
    local p = getPlayer(src)
    if not p then return 0 end
    if framework == 'esx' then
        local it = p.getInventoryItem(item)
        return it and it.count or 0
    end
    local it = p.Functions.GetItemByName(item)
    return it and (it.amount or it.count or 0) or 0
end

---@return boolean success
function Bridge.RemoveItem(src, item, count)
    local p = getPlayer(src)
    if not p then return false end
    if Bridge.GetItemCount(src, item) < count then return false end
    if framework == 'esx' then
        p.removeInventoryItem(item, count)
        return true
    end
    return p.Functions.RemoveItem(item, count) and true or false
end

---@return boolean success
function Bridge.AddItem(src, item, count)
    local p = getPlayer(src)
    if not p then return false end
    if framework == 'esx' then
        if not p.canCarryItem(item, count) then return false end
        p.addInventoryItem(item, count)
        return true
    end
    return p.Functions.AddItem(item, count) and true or false
end

function Bridge.AddMoney(src, amount)
    local p = getPlayer(src)
    if not p then return false end
    amount = math.floor(amount)
    if amount <= 0 then return false end
    if framework == 'esx' then
        p.addMoney(amount, 'drug-sale')
    else
        p.Functions.AddMoney('cash', amount, 'drug-sale')
    end
    return true
end

--- Framework group / ace based admin check. SERVER SIDE ONLY source of truth.
function Bridge.IsAdmin(src)
    if IsPlayerAceAllowed(src, Config.AdminPermission.Ace) then return true end
    local p = getPlayer(src)
    if not p then return false end
    local group
    if framework == 'esx' then
        group = p.getGroup()
    else
        group = QBCore and QBCore.Functions.GetPermission(src) or nil
        if framework == 'qbx' then
            for _, g in ipairs(Config.AdminPermission.Groups) do
                if IsPlayerAceAllowed(src, ('group.%s'):format(g)) then return true end
            end
        end
    end
    if group then
        for _, g in ipairs(Config.AdminPermission.Groups) do
            if group == g then return true end
        end
    end
    return false
end

function Bridge.Notify(src, message, ntype)
    TriggerClientEvent('nexdev_drugcreator:client:notify', src, message, ntype or 'info')
end

--- Applies hunger/thirst/stress changes server side through the framework.
--- amounts: { hunger = +n, thirst = +n, stress = -n } (0..100 scale)
function Bridge.ApplyStatus(src, amounts)
    local p = getPlayer(src)
    if not p then return end

    if framework == 'esx' then
        -- esx_status uses a 0..1,000,000 scale
        if amounts.hunger and amounts.hunger > 0 then
            TriggerClientEvent('esx_status:add', src, 'hunger', math.floor(amounts.hunger * 10000))
        end
        if amounts.thirst and amounts.thirst > 0 then
            TriggerClientEvent('esx_status:add', src, 'thirst', math.floor(amounts.thirst * 10000))
        end
        if amounts.stress and amounts.stress > 0 and Config.Status.EsxStressRelieveEvent then
            TriggerClientEvent(Config.Status.EsxStressRelieveEvent, src, 'stress', math.floor(amounts.stress * 10000))
        end
        return
    end

    -- QBCore / QBX metadata
    local meta = p.PlayerData.metadata
    local hunger = Util.Clamp((meta.hunger or 0) + (amounts.hunger or 0), 0, 100)
    local thirst = Util.Clamp((meta.thirst or 0) + (amounts.thirst or 0), 0, 100)
    local stress = Util.Clamp((meta.stress or 0) - (amounts.stress or 0), 0, 100)

    if framework == 'qbx' then
        p.Functions.SetMetaData('hunger', hunger)
        p.Functions.SetMetaData('thirst', thirst)
        p.Functions.SetMetaData('stress', stress)
    else
        p.Functions.SetMetaData('hunger', hunger)
        p.Functions.SetMetaData('thirst', thirst)
        p.Functions.SetMetaData('stress', stress)
    end
    TriggerClientEvent('hud:client:UpdateNeeds', src, hunger, thirst)
    TriggerClientEvent('hud:client:UpdateStress', src, stress)
end

--- Registers a usable item across frameworks.
function Bridge.RegisterUsableItem(item, cb)
    if framework == 'esx' then
        ESX.RegisterUsableItem(item, cb)
    elseif framework == 'qb' then
        QBCore.Functions.CreateUseableItem(item, function(src) cb(src) end)
    elseif framework == 'qbx' then
        exports.qbx_core:CreateUseableItem(item, function(src) cb(src) end)
    end
end

--- Fires the configured police dispatch (runtime setting, config fallback).
function Bridge.PoliceAlert(src)
    local dispatch = Settings and Settings.Get('sell_dispatch') or Config.Selling.Dispatch
    if dispatch == 'none' then return end
    local ped = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)
    if dispatch == 'ps-dispatch' then
        local ok = pcall(function() exports['ps-dispatch']:DrugSale(src) end)
        if not ok then Util.Debug('ps-dispatch export failed') end
    elseif dispatch == 'cd_dispatch' then
        TriggerEvent('cd_dispatch:AddNotification', {
            job_table = { 'police' },
            coords = coords,
            title = '10-66 - Suspicious Handoff',
            message = 'A suspicious hand-to-hand exchange was reported',
            flash = 0, unique_id = Util.Token(), blip = {
                sprite = 51, scale = 1.0, colour = 1, flashes = false,
                text = 'Suspicious Handoff', time = 60000, radius = 40,
            },
        })
    elseif dispatch == 'event' then
        TriggerEvent(Config.Selling.DispatchEvent, src, coords)
    end
end
