-- Street selling. All state lives server side:
--  • /selldrugs creates a session anchored to the player's SERVER position
--  • every offer is generated here (drug, amount, price) — the client only
--    ever echoes back an unguessable offer id
--  • distance, timing, stock and payouts are re-validated on acceptance
local sessions = {} -- src → { token, startCoords, sales, earned, lastSaleAt }
local offers = {}   -- src → { id, drug, amount, price, expiresAt }

local function endSession(src, notify, reason)
    if not sessions[src] then return end
    sessions[src] = nil
    offers[src] = nil
    TriggerClientEvent('nexdev_drugcreator:client:stopSelling', src, reason)
    if notify then Bridge.Notify(src, reason or 'You stopped selling', 'info') end
end

local function hasSellableStock(src)
    for _, def in ipairs(Drugs.GetSellable()) do
        if Bridge.GetItemCount(src, def.item) > 0 then return true end
    end
    return false
end

--- True while the player is inside the sell radius of their session anchor.
local function inRadius(src)
    local s = sessions[src]
    if not s then return false end
    -- +5m server-side grace so lag never falsely punishes the player
    return Util.PlayerDistance(src, s.startCoords) <= (Settings.Get('sell_radius') + 5.0)
end

RegisterCommand(Config.Commands.Sell, function(src)
    if src == 0 then return end
    if not Util.RateLimit(src, 'sellToggle', 1500) then return end

    if sessions[src] then
        endSession(src, true)
        return
    end
    if not hasSellableStock(src) then
        Bridge.Notify(src, 'You have nothing to sell', 'error')
        return
    end

    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return end

    sessions[src] = {
        token = Util.Token(),
        startCoords = GetEntityCoords(ped),
        sales = 0,
        earned = 0,
        lastSaleAt = 0,
    }
    TriggerClientEvent('nexdev_drugcreator:client:startSelling', src, {
        radius = Settings.Get('sell_radius'),
        startCoords = sessions[src].startCoords,
    })
    Bridge.Notify(src, 'You are now selling — stay within the area', 'success')
end, false)

-- Client reports leaving the radius / dying; verified before acting on it.
RegisterNetEvent('nexdev_drugcreator:server:requestCancel', function()
    local src = source
    if sessions[src] then
        endSession(src, true, 'Selling cancelled')
    end
end)

Callback.Register('requestOffer', function(src, payload)
    local s = sessions[src]
    if not s then return { ok = false, error = 'not selling' } end
    if not Util.RateLimit(src, 'offer', 3000) then return { ok = false } end

    if not inRadius(src) then
        endSession(src, true, 'You wandered too far — selling cancelled')
        return { ok = false, error = 'out of range' }
    end

    -- Sanity-check the buyer ped the client claims is interacting.
    local pedNet = type(payload) == 'table' and tonumber(payload.pedNet) or nil
    if pedNet then
        local ent = NetworkGetEntityFromNetworkId(pedNet)
        if ent == 0 or GetEntityType(ent) ~= 1
            or Util.PlayerDistance(src, GetEntityCoords(ent)) > 15.0 then
            return { ok = false, error = 'invalid buyer' }
        end
    end

    -- Pick a drug the player ACTUALLY holds, from the server-side stock check.
    local candidates = {}
    for _, def in ipairs(Drugs.GetSellable()) do
        local have = Bridge.GetItemCount(src, def.item)
        if have > 0 then candidates[#candidates + 1] = { def = def, have = have } end
    end
    if #candidates == 0 then
        endSession(src, true, 'You ran out of product')
        return { ok = false, error = 'no stock' }
    end

    local pick = candidates[math.random(#candidates)]
    local amount = math.min(pick.have,
        math.random(Settings.Get('sell_amount_min'), math.max(Settings.Get('sell_amount_min'), Settings.Get('sell_amount_max'))))
    local varMin, varMax = Settings.Get('sell_price_var_min'), Settings.Get('sell_price_var_max')
    local mult = varMin + math.random() * math.max(0, varMax - varMin)
    local price = math.floor(pick.def.price * amount * mult)

    offers[src] = {
        id = Util.Token(),
        drug = pick.def.name,
        item = pick.def.item,
        amount = amount,
        price = price,
        expiresAt = os.time() + Settings.Get('sell_offer_timeout'),
    }

    return {
        ok = true,
        offerId = offers[src].id,
        label = pick.def.label,
        amount = amount,
        price = price,
    }
end)

Callback.Register('acceptOffer', function(src, payload)
    local s = sessions[src]
    local offer = offers[src]
    if not s or not offer then return { ok = false, error = 'no offer' } end

    local offerId = type(payload) == 'table' and payload.offerId or nil
    if offerId ~= offer.id then return { ok = false, error = 'bad offer' } end
    offers[src] = nil -- single use, always

    if os.time() > offer.expiresAt then return { ok = false, error = 'the buyer lost interest' } end
    if not inRadius(src) then
        endSession(src, true, 'You wandered too far — selling cancelled')
        return { ok = false, error = 'out of range' }
    end
    local now = os.time()
    if (now - s.lastSaleAt) < Settings.Get('sell_min_interval') then
        return { ok = false, error = 'too fast' }
    end

    -- Buyer may back out — rolled here, never on the client.
    if math.random(100) <= Settings.Get('sell_reject_chance') then
        return { ok = true, sold = false, reason = 'The buyer changed their mind' }
    end

    -- Stock re-verified at the moment of the trade.
    if not Bridge.RemoveItem(src, offer.item, offer.amount) then
        endSession(src, true, 'You ran out of product')
        return { ok = false, error = 'no stock' }
    end

    if Settings.Get('sell_payment') == 'item' then
        if not Bridge.AddItem(src, Settings.Get('sell_payment_item'), offer.price) then
            -- Could not carry payment: return the product instead of voiding it.
            Bridge.AddItem(src, offer.item, offer.amount)
            return { ok = false, error = 'your pockets are full' }
        end
    else
        Bridge.AddMoney(src, offer.price)
    end

    s.lastSaleAt = now
    s.sales += 1
    s.earned += offer.price
    Leaderboard.Record(src, offer.price)

    if math.random(100) <= Settings.Get('sell_police_chance') then
        Bridge.PoliceAlert(src)
    end

    if not hasSellableStock(src) then
        SetTimeout(2500, function()
            if sessions[src] and not hasSellableStock(src) then
                endSession(src, true, 'You sold out!')
            end
        end)
    end

    return { ok = true, sold = true, price = offer.price, sales = s.sales, earned = s.earned }
end)

AddEventHandler('playerDropped', function()
    local src = source
    sessions[src] = nil
    offers[src] = nil
end)
