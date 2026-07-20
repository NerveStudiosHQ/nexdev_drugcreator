-- NUI panel lifecycle + player settings (interaction mode / key overrides).
Panel = { open = false }
Settings = {}

local KVP_MODE = 'nexdev_drugcreator:mode'
local KVP_KEY  = 'nexdev_drugcreator:key'

--- Resolves the effective interaction mode & key: player override (if allowed)
--- falling back to config. Purely client side — the server never trusts these;
--- they only change HOW the player triggers an interaction, not its outcome.
function Settings.GetInteraction()
    if RS.Get('sell_allow_override', Config.Selling.AllowPlayerOverride) then
        local mode = GetResourceKvpString(KVP_MODE)
        if mode == 'auto' or mode == 'keypress' or mode == 'target' then
            return mode
        end
    end
    return RS.Get('sell_interaction', Config.Selling.Interaction)
end

function Settings.GetKey()
    local key = Config.Selling.Key
    if RS.Get('sell_allow_override', Config.Selling.AllowPlayerOverride) then
        local saved = GetResourceKvpString(KVP_KEY)
        if saved and Config.Keys[saved] then key = saved end
    end
    return key, Config.Keys[key] or 38
end

function Panel.Open(tab)
    if Panel.open then return end
    local data = Callback.Await('getPanelData')
    if not data then
        Bridge.Notify('Panel data unavailable — try again', 'error')
        return
    end
    Panel.open = true
    SetNuiFocus(true, true)
    local mode = Settings.GetInteraction()
    local key = Settings.GetKey()
    SendNUIMessage({
        action = 'open',
        tab = tab or 'craft',
        data = data,
        playerSettings = { mode = mode, key = key },
    })
end

function Panel.Close()
    if not Panel.open then return end
    Panel.open = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

RegisterNetEvent('nexdev_drugcreator:client:openPanel', function(tab)
    Panel.Open(tab)
end)

RegisterNetEvent('nexdev_drugcreator:client:craftProgress', function(data)
    SendNUIMessage({ action = 'craftProgress', data = data })
end)

RegisterNetEvent('nexdev_drugcreator:client:craftEnd', function(data)
    SendNUIMessage({ action = 'craftEnd', data = data })
end)

-- ── NUI callbacks ───────────────────────────────────────────────────────────
RegisterNUICallback('close', function(_, cb)
    Panel.Close()
    cb({ ok = true })
end)

RegisterNUICallback('saveDrug', function(data, cb)
    cb(Callback.Await('saveDrug', data) or { ok = false, error = 'timeout' })
end)

RegisterNUICallback('deleteDrug', function(data, cb)
    cb(Callback.Await('deleteDrug', data) or { ok = false, error = 'timeout' })
end)

RegisterNUICallback('craftDrug', function(data, cb)
    cb(Callback.Await('craftDrug', data) or { ok = false, error = 'timeout' })
end)

RegisterNUICallback('cancelCraft', function(_, cb)
    cb(Callback.Await('cancelCraft') or { ok = false })
end)

RegisterNUICallback('addLab', function(data, cb)
    cb(Callback.Await('addLab', data) or { ok = false, error = 'timeout' })
end)

RegisterNUICallback('removeLab', function(data, cb)
    cb(Callback.Await('removeLab', data) or { ok = false, error = 'timeout' })
end)

RegisterNUICallback('addPickup', function(data, cb)
    cb(Callback.Await('addPickup', data) or { ok = false, error = 'timeout' })
end)

RegisterNUICallback('removePickup', function(data, cb)
    cb(Callback.Await('removePickup', data) or { ok = false, error = 'timeout' })
end)

-- Effects preview: purely local & clamped (see client/effects.lua).
RegisterNUICallback('previewEffects', function(data, cb)
    if type(data) == 'table' then
        local duration = Effects.Preview(data.effects, data.useAnim)
        cb({ ok = duration > 0, duration = duration })
    else
        cb({ ok = false })
    end
end)

RegisterNUICallback('stopPreview', function(_, cb)
    Effects.StopPreview()
    cb({ ok = true })
end)

RegisterNUICallback('saveConfig', function(data, cb)
    cb(Callback.Await('saveConfig', data) or { ok = false, error = 'timeout' })
end)

RegisterNUICallback('getLeaderboard', function(_, cb)
    cb(Callback.Await('getLeaderboard') or { ok = false, error = 'timeout' })
end)

RegisterNUICallback('sendLeaderboard', function(_, cb)
    cb(Callback.Await('sendLeaderboard', nil, 10000) or { ok = false, error = 'timeout' })
end)

RegisterNUICallback('saveSettings', function(data, cb)
    if RS.Get('sell_allow_override', Config.Selling.AllowPlayerOverride) and type(data) == 'table' then
        local mode = data.mode
        if mode == 'auto' or mode == 'keypress' or mode == 'target' then
            SetResourceKvp(KVP_MODE, mode)
        end
        if type(data.key) == 'string' and Config.Keys[data.key] then
            SetResourceKvp(KVP_KEY, data.key)
        end
        Selling.RefreshSettings()
    end
    cb({ ok = true })
end)

-- Lab rendering & interaction lives in client/labs.lua.
