-- Street selling client. Buyer peds, animations and interaction are handled
-- here for feel, but every economic outcome (what is sold, for how much,
-- whether it succeeds) is decided by the server. If this file were modified
-- by a cheater the worst they could do is play animations at themselves.
Selling = {
    active = false,
    startCoords = nil,
    radius = 50.0,
}

local PHONE_DICT = 'cellphone@'

local phoneProp = nil
local currentBuyer = nil
local usedPeds = {}
local spawnedBuyers = {}
local inTransaction = false
local mode, keyLabel, keyControl

function Selling.RefreshSettings()
    mode = Settings.GetInteraction()
    keyLabel, keyControl = Settings.GetKey()
end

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

-- ── Phone prop & animation ──────────────────────────────────────────────────
-- Full sequence: pull the phone out (cellphone_text_in) → texting idle with
-- occasional swipe motions → put it away (cellphone_text_out) when selling
-- ends, and only then delete the prop.
local function playPhoneIdle()
    local ped = PlayerPedId()
    TaskPlayAnim(ped, PHONE_DICT, 'cellphone_text_read_base', 8.0, -8.0, -1, 49, 0, false, false, false)
end

local function attachPhone()
    local ped = PlayerPedId()
    local model = joaat(Config.Selling.PhoneProp)
    if not loadModel(model) or not loadDict(PHONE_DICT) then return end

    -- Pull-out: hand comes up out of the pocket; the prop appears mid-motion
    -- so it looks like it was actually taken out.
    TaskPlayAnim(ped, PHONE_DICT, 'cellphone_text_in', 4.0, -4.0, -1, 50, 0, false, false, false)
    Wait(400)

    local pos = GetEntityCoords(ped)
    phoneProp = CreateObject(model, pos.x, pos.y, pos.z + 0.2, true, true, false)
    AttachEntityToEntity(phoneProp, ped, GetPedBoneIndex(ped, 28422),
        0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(model)

    Wait(650)
    playPhoneIdle()

    -- Idle life: every few seconds a quick swipe/typing motion, then back to
    -- the reading pose. Paused during hand-to-hand transactions.
    CreateThread(function()
        while Selling.active and phoneProp do
            Wait(math.random(4000, 9000))
            if Selling.active and phoneProp and not inTransaction then
                local p = PlayerPedId()
                TaskPlayAnim(p, PHONE_DICT, 'cellphone_swipe_screen', 8.0, -8.0, 1200, 48, 0, false, false, false)
                Wait(1250)
                if Selling.active and phoneProp and not inTransaction then
                    playPhoneIdle()
                end
            end
        end
    end)
end

local function removePhone(immediate)
    local ped = PlayerPedId()
    if not immediate and phoneProp and DoesEntityExist(phoneProp) and HasAnimDictLoaded(PHONE_DICT) then
        -- Put-away: the prop is deleted mid-motion as the hand drops.
        TaskPlayAnim(ped, PHONE_DICT, 'cellphone_text_out', 4.0, -4.0, -1, 50, 0, false, false, false)
        Wait(600)
    end
    if phoneProp and DoesEntityExist(phoneProp) then
        DetachEntity(phoneProp, true, false)
        DeleteEntity(phoneProp)
    end
    phoneProp = nil
    if not immediate then Wait(400) end
    StopAnimTask(ped, PHONE_DICT, 'cellphone_text_out', 1.0)
    ClearPedSecondaryTask(ped)
end

local function playHandover(buyer)
    local ped = PlayerPedId()
    if not loadDict('mp_common') then return end
    if phoneProp and DoesEntityExist(phoneProp) then SetEntityVisible(phoneProp, false, false) end
    TaskTurnPedToFaceEntity(ped, buyer, 800)
    TaskTurnPedToFaceEntity(buyer, ped, 800)
    Wait(800)
    TaskPlayAnim(ped, 'mp_common', 'givetake1_a', 4.0, -4.0, 1600, 48, 0, false, false, false)
    TaskPlayAnim(buyer, 'mp_common', 'givetake1_b', 4.0, -4.0, 1600, 48, 0, false, false, false)
    Wait(1700)
    if phoneProp and DoesEntityExist(phoneProp) then
        SetEntityVisible(phoneProp, true, false)
        playPhoneIdle()
    end
end

-- ── Buyer selection ─────────────────────────────────────────────────────────
local blockedModels
local function isBlockedModel(ped)
    if not blockedModels then
        blockedModels = {}
        for _, m in ipairs(Config.Selling.BlockedModels) do blockedModels[joaat(m)] = true end
    end
    return blockedModels[GetEntityModel(ped)] == true
end

--- Nearest eligible ambient ped within the (small) search radius.
local function findBuyer()
    local player = PlayerPedId()
    local pos = GetEntityCoords(player)
    local best, bestDist = nil, RS.Get('sell_search_radius', Config.Selling.BuyerSearchRadius)

    for _, ped in ipairs(GetGamePool('CPed')) do
        if ped ~= player
            and not IsPedAPlayer(ped)
            and IsPedHuman(ped)
            and not IsPedDeadOrDying(ped, true)
            and not IsPedInAnyVehicle(ped, true)
            and not IsPedInCombat(ped, 0)
            and not IsPedFleeing(ped)
            and not usedPeds[ped]
            and not isBlockedModel(ped) then
            local dist = #(GetEntityCoords(ped) - pos)
            if dist > 5.0 and dist < bestDist then
                best, bestDist = ped, dist
            end
        end
    end
    return best
end

--- Spawns a buyer near the player when no ambient ped is available, snapped
--- to a safe sidewalk position at a random angle.
local function spawnBuyer()
    local models = Config.Selling.SpawnModels
    if not models or #models == 0 then return nil end
    local model = joaat(models[math.random(#models)])
    if not loadModel(model) then return nil end

    local pos = GetEntityCoords(PlayerPedId())
    local dist = math.random(Config.Selling.SpawnDistance[1], Config.Selling.SpawnDistance[2]) + 0.0
    local angle = math.rad(math.random(0, 359))
    local x = pos.x + math.cos(angle) * dist
    local y = pos.y + math.sin(angle) * dist

    local sx, sy, sz = x, y, pos.z
    local found, safe = GetSafeCoordForPed(x, y, pos.z, true, 16)
    if found then
        sx, sy, sz = safe.x, safe.y, safe.z
    else
        local ok, groundZ = GetGroundZFor_3dCoord(x, y, pos.z + 5.0, false)
        if ok then sz = groundZ end
    end

    local ped = CreatePed(4, model, sx, sy, sz, math.random(0, 359) + 0.0, true, true)
    SetModelAsNoLongerNeeded(model)
    if not DoesEntityExist(ped) then return nil end
    spawnedBuyers[ped] = true
    return ped
end

local function releaseBuyer(buyer, walkAway)
    if buyer and DoesEntityExist(buyer) then
        if mode == 'target' then Bridge.RemovePedTarget(buyer) end
        ClearPedTasks(buyer)
        SetBlockingOfNonTemporaryEvents(buyer, false)
        if walkAway then TaskWanderStandard(buyer, 10.0, 10) end
        SetPedAsNoLongerNeeded(buyer)
    end
    if buyer then spawnedBuyers[buyer] = nil end
    currentBuyer = nil
end

local function drawHelp(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, false, -1)
end

-- ── Transaction ─────────────────────────────────────────────────────────────
local function runTransaction(buyer)
    inTransaction = true
    local pedNet = NetworkGetEntityIsNetworked(buyer) and NetworkGetNetworkIdFromEntity(buyer) or nil
    local offer = Callback.Await('requestOffer', { pedNet = pedNet })
    if not offer or not offer.ok then
        inTransaction = false
        releaseBuyer(buyer, true)
        return
    end

    SendNUIMessage({
        action = 'sellOffer',
        label = offer.label, amount = offer.amount, price = offer.price,
    })

    playHandover(buyer)

    local result = Callback.Await('acceptOffer', { offerId = offer.offerId })
    if result and result.ok and result.sold then
        PlaySoundFrontend(-1, 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET', true)
        SendNUIMessage({ action = 'sellResult', sold = true, price = result.price,
            sales = result.sales, earned = result.earned })
    else
        local reason = result and (result.reason or result.error) or 'The deal fell through'
        SendNUIMessage({ action = 'sellResult', sold = false, reason = reason })
        PlayPedAmbientSpeechNative(buyer, 'GENERIC_NO', 'SPEECH_PARAMS_FORCE')
    end
    Wait(600)
    inTransaction = false
    releaseBuyer(buyer, true)
end

-- Keypress command flag (also usable via RegisterKeyMapping if preferred)
local interactPressed = false

local function awaitInteraction(buyer)
    if mode == 'auto' then
        Wait(500)
        return Selling.active
    end

    local deadline = GetGameTimer() + 12000
    if mode == 'target' then
        local selected = false
        Bridge.AddPedTarget(buyer, 'Sell product', 'fa-solid fa-cannabis', function()
            selected = true
        end)
        while Selling.active and not selected and GetGameTimer() < deadline
            and DoesEntityExist(buyer) and not IsPedDeadOrDying(buyer, true) do
            Wait(100)
        end
        Bridge.RemovePedTarget(buyer)
        return selected and Selling.active
    end

    -- keypress
    interactPressed = false
    while Selling.active and GetGameTimer() < deadline
        and DoesEntityExist(buyer) and not IsPedDeadOrDying(buyer, true) do
        drawHelp(('Press ~b~[%s]~s~ to sell'):format(keyLabel))
        if IsControlJustPressed(0, keyControl) or interactPressed then
            return Selling.active
        end
        Wait(0)
    end
    return false
end

-- ── Buyer loop ──────────────────────────────────────────────────────────────
local function buyerLoop()
    while Selling.active do
        local iMin = math.floor(RS.Get('sell_interval_min', Config.Selling.ApproachInterval[1]))
        local iMax = math.floor(RS.Get('sell_interval_max', Config.Selling.ApproachInterval[2]))
        Wait(math.random(iMin, math.max(iMin, iMax)) * 1000)
        if not Selling.active or currentBuyer then goto continue end
        if math.random(100) > RS.Get('sell_approach_chance', Config.Selling.ApproachChance) then goto continue end

        local buyer = findBuyer()
        if not buyer and RS.Get('sell_spawn_buyers', Config.Selling.SpawnBuyers) then
            buyer = spawnBuyer()
        end
        if not buyer then goto continue end

        currentBuyer = buyer
        usedPeds[buyer] = true
        SetBlockingOfNonTemporaryEvents(buyer, true)
        TaskGoToEntity(buyer, PlayerPedId(), -1, 1.4, 1.6, 1073741824, 0)

        -- Wait for arrival
        local deadline = GetGameTimer() + 20000
        local arrived = false
        while Selling.active and GetGameTimer() < deadline do
            if not DoesEntityExist(buyer) or IsPedDeadOrDying(buyer, true) then break end
            if #(GetEntityCoords(buyer) - GetEntityCoords(PlayerPedId())) < 2.2 then
                arrived = true
                break
            end
            Wait(250)
        end

        if arrived and Selling.active then
            ClearPedTasks(buyer)
            TaskStandStill(buyer, 15000)
            if awaitInteraction(buyer) then
                runTransaction(buyer)
            else
                releaseBuyer(buyer, true)
            end
        else
            releaseBuyer(buyer, true)
        end
        ::continue::
    end
end

-- ── Radius watchdog ─────────────────────────────────────────────────────────
local function watchdog()
    local warned = false
    while Selling.active do
        Wait(500)
        local ped = PlayerPedId()
        if IsEntityDead(ped) then
            TriggerServerEvent('nexdev_drugcreator:server:requestCancel')
            break
        end
        local dist = #(GetEntityCoords(ped) - Selling.startCoords)
        if dist > Selling.radius then
            TriggerServerEvent('nexdev_drugcreator:server:requestCancel')
            break
        elseif dist > Selling.radius * 0.8 then
            if not warned then
                warned = true
                SendNUIMessage({ action = 'sellWarn', warn = true })
            end
        elseif warned then
            warned = false
            SendNUIMessage({ action = 'sellWarn', warn = false })
        end
    end
end

-- ── Session events (server initiated) ───────────────────────────────────────
RegisterNetEvent('nexdev_drugcreator:client:startSelling', function(data)
    if Selling.active then return end
    Selling.RefreshSettings()
    Selling.active = true
    Selling.startCoords = vec3(data.startCoords.x, data.startCoords.y, data.startCoords.z)
    Selling.radius = data.radius or Config.Selling.Radius

    attachPhone()
    SendNUIMessage({ action = 'sellStart', radius = Selling.radius, mode = mode })
    CreateThread(buyerLoop)
    CreateThread(watchdog)
end)

RegisterNetEvent('nexdev_drugcreator:client:stopSelling', function()
    if not Selling.active then return end
    Selling.active = false
    removePhone(false)
    if currentBuyer then releaseBuyer(currentBuyer, true) end
    usedPeds = {}
    spawnedBuyers = {}
    SendNUIMessage({ action = 'sellStop' })
end)

-- Optional keybind players can rebind in GTA Settings → Key Bindings → FiveM.
RegisterCommand('+nexdev_sell_interact', function() interactPressed = true end, false)
RegisterCommand('-nexdev_sell_interact', function() interactPressed = false end, false)
RegisterKeyMapping('+nexdev_sell_interact', 'Drug Selling — accept buyer', 'keyboard', Config.Selling.Key)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    removePhone(true)
    if currentBuyer then releaseBuyer(currentBuyer, false) end
    SetRunSprintMultiplierForPlayer(PlayerId(), 1.0)
end)

Selling.RefreshSettings()
