-- Applies drug effects locally. This ONLY runs from the server-initiated
-- 'applyEffects' event whose payload was clamped server side after the item
-- was verifiably consumed — the client can't invoke any of this itself.
local active = nil -- { sprint, stamina, endsAt, screen }

RegisterNetEvent('nexdev_drugcreator:client:applyEffects', function(fx)
    if type(fx) ~= 'table' then return end
    local ped = PlayerPedId()
    local playerId = PlayerId()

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
