-- Applies drug effects locally. The real effect path ONLY runs from the
-- server-initiated 'applyEffects' event whose payload was clamped server side
-- after the item was verifiably consumed. Effects.Preview is a purely local,
-- clamped, time-limited preview for the admin creator panel — it grants
-- nothing a client couldn't already do to itself with natives.
Effects = {}

local active = nil -- { sprint, stamina, endsAt, screen }

local function loadDict(dict)
    RequestAnimDict(dict)
    local deadline = GetGameTimer() + 5000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < deadline do Wait(10) end
    return HasAnimDictLoaded(dict)
end

local function loadModel(model)
    RequestModel(model)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < deadline do Wait(10) end
    return HasModelLoaded(model)
end

local function clamp(v, min, max)
    v = tonumber(v) or min
    if v < min then return min end
    if v > max then return max end
    return v
end

local function isAllowedScreenFx(name)
    for _, allowed in ipairs(Config.ScreenEffects) do
        if name == allowed then return true end
    end
    return false
end

-- ── Use animation (joint prop, eating, drinking…) ───────────────────────────
local useAnimToken = 0

local function playUseAnim(presetId)
    local preset
    for _, a in ipairs(Config.UseAnimations) do
        if a.id == presetId then preset = a break end
    end
    if not preset or not preset.dict then return end

    useAnimToken += 1
    local token = useAnimToken

    CreateThread(function()
        local ped = PlayerPedId()
        if not loadDict(preset.dict) then return end

        local prop
        if preset.prop then
            local model = joaat(preset.prop)
            if loadModel(model) then
                local pos = GetEntityCoords(ped)
                prop = CreateObject(model, pos.x, pos.y, pos.z + 0.2, true, true, false)
                AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, preset.bone or 28422),
                    0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
                SetModelAsNoLongerNeeded(model)
            end
        end

        local duration = preset.duration or 5000
        TaskPlayAnim(ped, preset.dict, preset.anim, 4.0, -4.0, duration, 49, 0, false, false, false)
        Wait(duration)

        if token == useAnimToken then
            StopAnimTask(PlayerPedId(), preset.dict, preset.anim, 1.0)
        end
        if prop and DoesEntityExist(prop) then
            DetachEntity(prop, true, false)
            DeleteEntity(prop)
        end
    end)
end

-- ── Real effects (server initiated only) ────────────────────────────────────
RegisterNetEvent('nexdev_drugcreator:client:applyEffects', function(fx)
    if type(fx) ~= 'table' then return end
    local ped = PlayerPedId()
    local playerId = PlayerId()

    if fx.useAnim and fx.useAnim ~= 'none' then
        playUseAnim(fx.useAnim)
    end

    -- Instant effects
    if fx.armor and fx.armor > 0 then
        SetPedArmour(ped, math.min(100, GetPedArmour(ped) + fx.armor))
    end
    if fx.health and fx.health > 0 then
        SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), GetEntityHealth(ped) + fx.health))
    end

    -- Timed effects (restarting replaces the previous drug's buff)
    local hadActive = active ~= nil
    active = {
        sprint = fx.sprint or 1.0,
        stamina = fx.stamina == true,
        endsAt = GetGameTimer() + (fx.duration or 30) * 1000,
        screen = fx.screen,
    }

    SetRunSprintMultiplierForPlayer(playerId, active.sprint)
    if fx.screen and fx.screen ~= 'none' then
        AnimpostfxPlay(fx.screen, 0, true)
    end
    if fx.label then
        Bridge.Notify(('%s kicks in...'):format(fx.label), 'success')
    end
    SendNUIMessage({ action = 'effectStart', label = fx.label, duration = fx.duration })

    if hadActive then return end -- loop already running

    CreateThread(function()
        while active do
            if GetGameTimer() >= active.endsAt then
                local screen = active.screen
                active = nil
                SetRunSprintMultiplierForPlayer(playerId, 1.0)
                if screen and screen ~= 'none' then AnimpostfxStop(screen) end
                SendNUIMessage({ action = 'effectEnd' })
                Bridge.Notify('The high wears off', 'info')
                break
            end
            if active.stamina then
                RestorePlayerStamina(playerId, 1.0)
            end
            Wait(active.stamina and 100 or 500)
        end
    end)
end)

-- Safety: clear the buff on death.
AddEventHandler('gameEventTriggered', function(event, data)
    if event ~= 'CEventNetworkEntityDamage' then return end
    if not active then return end
    local ped = PlayerPedId()
    if data[1] == ped and IsEntityDead(ped) then
        local screen = active.screen
        active = nil
        SetRunSprintMultiplierForPlayer(PlayerId(), 1.0)
        if screen and screen ~= 'none' then AnimpostfxStop(screen) end
        SendNUIMessage({ action = 'effectEnd' })
    end
end)

-- ── Creator panel preview (local, clamped, time-limited) ────────────────────
local preview = nil -- { token, screen }
local previewToken = 0

local function stopPreviewInternal()
    if not preview then return end
    local screen = preview.screen
    preview = nil
    SetRunSprintMultiplierForPlayer(PlayerId(), active and active.sprint or 1.0)
    if screen and screen ~= 'none' then AnimpostfxStop(screen) end
    SendNUIMessage({ action = 'effectEnd' })
end

---@param fx table raw effect values from the creator form (clamped here)
---@param useAnim? string use-animation preset id
---@return number durationSeconds
function Effects.Preview(fx, useAnim)
    if type(fx) ~= 'table' then return 0 end
    stopPreviewInternal()

    local lim = Config.EffectLimits
    local sprint = clamp(fx.sprint, lim.sprint.min, lim.sprint.max)
    local duration = math.floor(clamp(fx.duration, 3, 15)) -- previews stay short
    local screen = (type(fx.screen) == 'string' and isAllowedScreenFx(fx.screen)) and fx.screen or 'none'

    previewToken += 1
    local token = previewToken
    preview = { token = token, screen = screen }

    SetRunSprintMultiplierForPlayer(PlayerId(), sprint)
    if screen ~= 'none' then
        AnimpostfxPlay(screen, 0, true)
    end
    if type(useAnim) == 'string' and useAnim ~= 'none' then
        playUseAnim(useAnim)
    end
    SendNUIMessage({ action = 'effectStart', label = 'Preview', duration = duration })

    SetTimeout(duration * 1000, function()
        if preview and preview.token == token then
            stopPreviewInternal()
        end
    end)

    return duration
end

function Effects.StopPreview()
    stopPreviewInternal()
    useAnimToken += 1 -- also stops a running preview use-animation
    ClearPedSecondaryTask(PlayerPedId())
end

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    SetRunSprintMultiplierForPlayer(PlayerId(), 1.0)
    if active and active.screen and active.screen ~= 'none' then AnimpostfxStop(active.screen) end
    if preview and preview.screen and preview.screen ~= 'none' then AnimpostfxStop(preview.screen) end
end)
