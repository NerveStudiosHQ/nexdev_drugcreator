-- Client effect engine. The real effect path ONLY runs from the
-- server-initiated 'applyEffects' event whose payload was clamped server side
-- after the item was verifiably consumed. Effects.Preview is a purely local,
-- clamped, time-limited preview for the admin creator panel — it grants
-- nothing a client couldn't already do to itself with natives.
Effects = {}

local active = nil        -- currently applied effect set (+ endsAt, preview flag)
local loopRunning = false
local prevUnderwater = nil
local overdosing = false

-- ── Helpers ─────────────────────────────────────────────────────────────────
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

local function loadClipset(name)
    RequestAnimSet(name)
    local deadline = GetGameTimer() + 5000
    while not HasAnimSetLoaded(name) and GetGameTimer() < deadline do Wait(10) end
    return HasAnimSetLoaded(name)
end

local function clamp(v, min, max)
    v = tonumber(v) or min
    if v < min then return min end
    if v > max then return max end
    return v
end

local function inList(value, list)
    for _, allowed in ipairs(list) do
        if value == allowed then return true end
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

-- ── Effect engine: symmetric apply / clear ──────────────────────────────────
local function clearActive(silent)
    if not active then return end
    local a = active
    active = nil

    local ped = PlayerPedId()
    local player = PlayerId()
    SetRunSprintMultiplierForPlayer(player, 1.0)
    SetSwimMultiplierForPlayer(player, 1.0)
    SetPlayerWeaponDefenseModifier(player, 1.0)
    SetPlayerMeleeWeaponDefenseModifier(player, 1.0)
    if a.screen and a.screen ~= 'none' then AnimpostfxStop(a.screen) end
    if a.timecycle and a.timecycle ~= 'none' then ClearTimecycleModifier() end
    if a.nightVision then SetNightvision(false) end
    if a.thermal then SetSeethrough(false) end
    if a.drunk then
        ResetPedMovementClipset(ped, 0.5)
        StopGameplayCamShaking(true)
    end
    if a.lung and prevUnderwater then
        SetPedMaxTimeUnderwater(ped, prevUnderwater)
        prevUnderwater = nil
    end
    SendNUIMessage({ action = 'effectEnd' })
    if not silent and not a.preview then
        Bridge.Notify('The high wears off', 'info')
    end
end

local function startLoops()
    if loopRunning then return end
    loopRunning = true

    -- Main loop: expiry, stamina, health regen (~1 HP tick per second).
    CreateThread(function()
        local regenAccum = 0
        while active do
            if GetGameTimer() >= active.endsAt then
                clearActive(false)
                break
            end
            local player = PlayerId()
            if active.stamina then
                RestorePlayerStamina(player, 1.0)
            end
            if active.healthRegen and active.healthRegen > 0 then
                regenAccum += active.healthRegen * 0.2
                if regenAccum >= 1 then
                    local ped = PlayerPedId()
                    local add = math.floor(regenAccum)
                    regenAccum -= add
                    if not IsEntityDead(ped) then
                        SetEntityHealth(ped, math.min(GetEntityMaxHealth(ped), GetEntityHealth(ped) + add))
                    end
                end
            end
            Wait(200)
        end
        loopRunning = false
    end)

    -- Frame loop only while super jump is active (per-frame native).
    CreateThread(function()
        while active do
            if active.jump then
                SetSuperJumpThisFrame(PlayerId())
                Wait(0)
            else
                Wait(250)
            end
        end
    end)
end

--- Applies a full (already clamped) effect set. Replaces any current one.
local function applyEffectSet(fx, label, isPreview)
    clearActive(true)

    local ped = PlayerPedId()
    local player = PlayerId()

    active = {
        sprint = fx.sprint or 1.0,
        swim = fx.swim or 1.0,
        stamina = fx.stamina == true,
        jump = fx.jump == true,
        lung = fx.lung == true,
        nightVision = fx.nightVision == true,
        thermal = fx.thermal == true,
        drunk = fx.drunk == true,
        healthRegen = fx.healthRegen or 0,
        damageResist = fx.damageResist or 0,
        screen = fx.screen or 'none',
        timecycle = fx.timecycle or 'none',
        endsAt = GetGameTimer() + (fx.duration or 30) * 1000,
        preview = isPreview == true,
    }

    SetRunSprintMultiplierForPlayer(player, active.sprint)
    SetSwimMultiplierForPlayer(player, active.swim)
    if active.damageResist > 0 then
        local modifier = 1.0 - (active.damageResist / 100)
        SetPlayerWeaponDefenseModifier(player, modifier)
        SetPlayerMeleeWeaponDefenseModifier(player, modifier)
    end
    if active.screen ~= 'none' then AnimpostfxPlay(active.screen, 0, true) end
    if active.timecycle ~= 'none' then
        SetTimecycleModifier(active.timecycle)
        SetTimecycleModifierStrength(1.0)
    end
    if active.nightVision then SetNightvision(true) end
    if active.thermal then SetSeethrough(true) end
    if active.lung then
        prevUnderwater = GetPedMaxTimeUnderwater(ped)
        SetPedMaxTimeUnderwater(ped, 600.0)
    end
    if active.drunk then
        CreateThread(function()
            if loadClipset('move_m@drunk@verydrunk') and active and active.drunk then
                SetPedMovementClipset(PlayerPedId(), 'move_m@drunk@verydrunk', 0.5)
                ShakeGameplayCam('DRUNK_SHAKE', 1.0)
            end
        end)
    end

    SendNUIMessage({ action = 'effectStart', label = label, duration = fx.duration })
    startLoops()
end

-- ── Real effects (server initiated only) ────────────────────────────────────
RegisterNetEvent('nexdev_drugcreator:client:applyEffects', function(fx)
    if type(fx) ~= 'table' or overdosing then return end
    local ped = PlayerPedId()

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

    applyEffectSet(fx, fx.label, false)
    if fx.label then
        Bridge.Notify(('%s kicks in...'):format(fx.label), 'success')
    end
end)

-- ── Overdose (server initiated only) ────────────────────────────────────────
-- Collapse, heavy visuals, gradual health loss. Never lethal by itself — it
-- leaves the player at a sliver of health at worst.
RegisterNetEvent('nexdev_drugcreator:client:overdose', function(data)
    if overdosing then return end
    overdosing = true
    clearActive(true)

    CreateThread(function()
        local damage = clamp(data and data.damage, 10, 90)
        local ped = PlayerPedId()

        AnimpostfxPlay('Dont_tazeme_bro', 0, true)
        SetTimecycleModifier('damage')
        ShakeGameplayCam('DEATH_FAIL_IN_EFFECT_SHAKE', 1.0)
        SendNUIMessage({ action = 'effectStart', label = 'Overdose', duration = 15 })

        -- Damage lands over ~8 seconds while the player ragdolls.
        local ticks = 8
        local perTick = damage / ticks
        for i = 1, ticks do
            ped = PlayerPedId()
            if IsEntityDead(ped) then break end
            SetPedToRagdoll(ped, 1500, 1500, 0, false, false, false)
            local hp = GetEntityHealth(ped)
            SetEntityHealth(ped, math.floor(math.max(105, hp - perTick)))
            Wait(1000)
        end

        Wait(7000)
        AnimpostfxStop('Dont_tazeme_bro')
        ClearTimecycleModifier()
        StopGameplayCamShaking(true)
        SendNUIMessage({ action = 'effectEnd' })
        overdosing = false
    end)
end)

-- Safety: clear the buff on death.
AddEventHandler('gameEventTriggered', function(event, data)
    if event ~= 'CEventNetworkEntityDamage' then return end
    if not active then return end
    local ped = PlayerPedId()
    if data[1] == ped and IsEntityDead(ped) then
        clearActive(true)
    end
end)

-- ── Creator panel preview (local, clamped, time-limited) ────────────────────
---@param fx table raw effect values from the creator form (clamped here)
---@param useAnim? string use-animation preset id
---@return number durationSeconds
function Effects.Preview(fx, useAnim)
    if type(fx) ~= 'table' or overdosing then return 0 end

    local lim = Config.EffectLimits
    local clamped = {
        sprint = clamp(fx.sprint, lim.sprint.min, lim.sprint.max),
        swim = clamp(fx.swim, lim.swim.min, lim.swim.max),
        stamina = fx.stamina == true,
        jump = fx.jump == true,
        lung = fx.lung == true,
        nightVision = fx.nightVision == true,
        thermal = fx.thermal == true,
        drunk = fx.drunk == true,
        healthRegen = 0, -- no free healing from previews
        damageResist = clamp(fx.damageResist, lim.damageResist.min, lim.damageResist.max),
        screen = (type(fx.screen) == 'string' and inList(fx.screen, Config.ScreenEffects)) and fx.screen or 'none',
        timecycle = (type(fx.timecycle) == 'string' and inList(fx.timecycle, Config.Timecycles)) and fx.timecycle or 'none',
        duration = math.floor(clamp(fx.duration, 3, 15)), -- previews stay short
    }

    applyEffectSet(clamped, 'Preview', true)
    if type(useAnim) == 'string' and useAnim ~= 'none' then
        playUseAnim(useAnim)
    end
    return clamped.duration
end

function Effects.StopPreview()
    if active and active.preview then
        clearActive(true)
    end
    useAnimToken += 1 -- also stops a running preview use-animation
    ClearPedSecondaryTask(PlayerPedId())
end

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    clearActive(true)
    if overdosing then
        AnimpostfxStop('Dont_tazeme_bro')
        ClearTimecycleModifier()
        StopGameplayCamShaking(true)
    end
end)
