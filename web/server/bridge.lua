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

-- ── Police dispatch ─────────────────────────────────────────────────────────
-- One adapter per supported dispatch/MDT system, all fired server side and
-- wrapped in pcall so an API mismatch can never crash a sale. 'auto' picks
-- the first system that is actually running; 'event' is the generic hook for
-- anything not listed (TriggerEvent(Config.Selling.DispatchEvent, src, coords)).
local ALERT = {
    code = '10-66',
    title = '10-66 - Suspicious Hand-off',
    message = 'A suspicious hand-to-hand exchange was reported in the area',
    sprite = 51, color = 1, scale = 1.0, timeMs = 60000,
}

local dispatchers = {
    ['ps-dispatch'] = function(src, coords)
        local ok = pcall(function() exports['ps-dispatch']:DrugSale(src) end)
        if not ok then
            exports['ps-dispatch']:CustomAlert({
                coords = coords, message = ALERT.title, dispatchCode = ALERT.code,
                description = ALERT.message, radius = 0, sprite = ALERT.sprite,
                color = ALERT.color, scale = ALERT.scale, length = 2,
            })
        end
    end,
    ['cd_dispatch'] = function(_, coords)
        TriggerEvent('cd_dispatch:AddNotification', {
            job_table = { 'police' }, coords = coords, title = ALERT.title,
            message = ALERT.message, flash = 0, unique_id = Util.Token(), sound = 1,
            blip = {
                sprite = ALERT.sprite, scale = ALERT.scale, colour = ALERT.color,
                flashes = false, text = ALERT.title, time = ALERT.timeMs, radius = 0,
            },
        })
    end,
    ['qs-dispatch'] = function(_, coords)
        exports['qs-dispatch']:CreateDispatchCall({
            job = { 'police' },
            alert = {
                title = ALERT.title, coords = coords, description = ALERT.message,
                type = 'GENERAL', priority = 'medium',
                blip = {
                    sprite = ALERT.sprite, scale = ALERT.scale, colour = ALERT.color,
                    text = ALERT.title, time = ALERT.timeMs, radius = 0,
                },
            },
        })
    end,
    ['core_dispatch'] = function(_, coords)
        exports['core_dispatch']:addCall(ALERT.code, ALERT.title,
            { { icon = 'fa-hand-holding', info = 'Hand-to-hand exchange' } },
            { coords.x, coords.y, coords.z }, 'police', ALERT.timeMs, ALERT.sprite, ALERT.color)
    end,
    ['rcore_dispatch'] = function(_, coords)
        TriggerEvent('rcore_dispatch:server:sendAlert', {
            code = ALERT.code, default_priority = 'medium', coords = coords,
            job = 'police', text = ALERT.message, type = 'alerts', blip_time = 60,
        })
    end,
    ['tk_dispatch'] = function(_, coords)
        exports.tk_dispatch:addCall({
            code = ALERT.code, title = ALERT.title, coords = coords,
            jobs = { 'police' }, priority = 'medium',
            blip = { sprite = ALERT.sprite, color = ALERT.color, scale = ALERT.scale, time = 60 },
        })
    end,
    ['lb-tablet'] = function(_, coords)
        exports['lb-tablet']:AddDispatch({
            priority = 'medium', code = ALERT.code, title = ALERT.title,
            description = ALERT.message, job = 'police',
            location = { label = 'Suspicious hand-off', coords = vector2(coords.x, coords.y) },
        })
    end,
    ['origen_police'] = function(_, coords)
        exports.origen_police:SendAlert({
            coords = coords, title = ALERT.title, message = ALERT.message,
            job = 'police', sprite = ALERT.sprite, colour = ALERT.color,
        })
    end,
    ['aty_dispatch'] = function(_, coords)
        TriggerEvent('aty_dispatch:svNotify', {
            title = ALERT.title, message = ALERT.message, coords = coords,
            job = 'police', sprite = ALERT.sprite, color = ALERT.color, time = ALERT.timeMs,
        })
    end,
    ['redutzu-mdt'] = function(_, coords)
        TriggerEvent('redutzu-mdt:server:sendDispatch', {
            title = ALERT.title, details = ALERT.message, coords = coords, job = 'police',
        })
    end,
}

-- 'auto' detection order: first started resource wins.
local DETECT_ORDER = {
    'ps-dispatch', 'cd_dispatch', 'qs-dispatch', 'core_dispatch', 'rcore_dispatch',
    'tk_dispatch', 'lb-tablet', 'origen_police', 'aty_dispatch', 'redutzu-mdt',
}

--- Fires the configured police dispatch (runtime setting, config fallback).
function Bridge.PoliceAlert(src)
    local mode = Settings and Settings.Get('sell_dispatch') or Config.Selling.Dispatch
    if mode == 'none' then return end

    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return end
    local coords = GetEntityCoords(ped)

    if mode == 'event' then
        TriggerEvent(Config.Selling.DispatchEvent, src, coords)
        return
    end
    if mode == 'auto' then
        for _, name in ipairs(DETECT_ORDER) do
            if GetResourceState(name) == 'started' then
                mode = name
                break
            end
        end
        if mode == 'auto' then return end -- no dispatch resource running
    end

    local fn = dispatchers[mode]
    if not fn then return end
    local ok, err = pcall(fn, src, coords)
    if not ok then
        Util.Debug(('dispatch %s failed: %s'):format(mode, tostring(err)))
    end
end
