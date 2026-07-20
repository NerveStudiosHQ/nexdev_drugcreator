-- Street selling client. Buyer peds, animations and interaction are handled
-- here for feel, but every economic outcome (what is sold, for how much,
-- whether it succeeds) is decided by the server. If this file were modified
-- by a cheater the worst they could do is play animations at themselves.
Selling = {
    active = false,
    startCoords = nil,
    radius = 50.0,
}

local phoneProp = nil
local currentBuyer = nil
local usedPeds = {}
local mode, keyLabel, keyControl

function Selling.RefreshSettings()
    mode = Settings.GetInteraction()
    keyLabel, keyControl = Settings.GetKey()
end

-- ── Phone prop & animation ──────────────────────────────────────────────────
local function attachPhone()
    local ped = PlayerPedId()
    local model = joaat(Config.Selling.PhoneProp)
    RequestModel(model)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < deadline do Wait(10) end
    if not HasModelLoaded(model) then return end

    local pos = GetEntityCoords(ped)
    phoneProp = CreateObject(model, pos.x, pos.y, pos.z + 0.2, true, true, false)
    AttachEntityToEntity(phoneProp, ped, GetPedBoneIndex(ped, 28422),
        0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(model)

    RequestAnimDict('cellphone@')
    deadline = GetGameTimer() + 5000
    while not HasAnimDictLoaded('cellphone@') and GetGameTimer() < deadline do Wait(10) end
    TaskPlayAnim(ped, 'cellphone@', 'cellphone_text_read_base', 4.0, -4.0, -1, 50, 0, false, false, false)
end

local function removePhone()
    if phoneProp and DoesEntityExist(phoneProp) then
        DetachEntity(phoneProp, true, false)
        DeleteEntity(phoneProp)
    end
    phoneProp = nil
    ClearPedSecondaryTask(PlayerPedId())
end

local function playHandover(buyer)
    local ped = PlayerPedId()
    RequestAnimDict('mp_common')
    local deadline = GetGameTimer() + 3000
    while not HasAnimDictLoaded('mp_common') and GetGameTimer() < deadline do Wait(10) end
    if phoneProp and DoesEntityExist(phoneProp) then SetEntityVisible(phoneProp, false, false) end
    TaskTurnPedToFaceEntity(ped, buyer, 800)
    TaskTurnPedToFaceEntity(buyer, ped, 800)
    Wait(800)
    TaskPlayAnim(ped, 'mp_common', 'givetake1_a', 4.0, -4.0, 1600, 48, 0, false, false, false)
    TaskPlayAnim(buyer, 'mp_common', 'givetake1_b', 4.0, -4.0, 1600, 48, 0, false, false, false)
    Wait(1700)
    if phoneProp and DoesEntityExist(phoneProp) then SetEntityVisible(phoneProp, true, false) end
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

local function findBuyer()
    local player = PlayerPedId()
    local pos = GetEntityCoords(player)
    local best, bestDist = nil, Config.Selling.BuyerSearchRadius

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

local function releaseBuyer(buyer, walkAway)
    if buyer and DoesEntityExist(buyer) then
        if mode == 'target' then Bridge.RemovePedTarget(buyer) end
        ClearPedTasks(buyer)
        SetBlockingOfNonTemporaryEvents(buyer, false)
        if walkAway then TaskWanderStandard(buyer, 10.0, 10) end
        SetPedAsNoLongerNeeded(buyer)
    end
    currentBuyer = nil
end

local function drawHelp(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, false, -1)
end

-- ── Transaction ─────────────────────────────────────────────────────────────
local function runTransaction(buyer)
    local pedNet = NetworkGetEntityIsNetworked(buyer) and NetworkGetNetworkIdFromEntity(buyer) or nil
    local offer = Callback.Await('requestOffer', { pedNet = pedNet })
    if not offer or not offer.ok then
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
        local interval = math.random(Config.Selling.ApproachInterval[1], Config.Selling.ApproachInterval[2])
        Wait(interval * 1000)
        if not Selling.active or currentBuyer then goto continue end
        if math.random(100) > Config.Selling.ApproachChance then goto continue end

        local buyer = findBuyer()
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
    removePhone()
    if currentBuyer then releaseBuyer(currentBuyer, true) end
    usedPeds = {}
    SendNUIMessage({ action = 'sellStop' })
end)

-- Optional keybind players can rebind in GTA Settings → Key Bindings → FiveM.
RegisterCommand('+nexdev_sell_interact', function() interactPressed = true end, false)
RegisterCommand('-nexdev_sell_interact', function() interactPressed = false end, false)
RegisterKeyMapping('+nexdev_sell_interact', 'Drug Selling — accept buyer', 'keyboard', Config.Selling.Key)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    removePhone()
    if currentBuyer then releaseBuyer(currentBuyer, false) end
    SetRunSprintMultiplierForPlayer(PlayerId(), 1.0)
end)

Selling.RefreshSettings()
