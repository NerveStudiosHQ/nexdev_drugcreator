-- Runtime settings: every gameplay value an admin should be able to change
-- lives here, editable from the in-game Config tab and persisted to
-- data/settings.json. config.lua only provides the DEFAULTS. Every write is
-- admin-gated and validated against this schema server side; the values are
-- broadcast to clients (none of them are secrets — the Discord webhook is
-- deliberately NOT here, it is read from a convar).
Settings = {}

local DATA_FILE = 'data/settings.json'
local values = {}

local SCHEMA = {
    {
        group = 'Selling',
        fields = {
            { key = 'sell_interaction', label = 'Default buyer interaction', hint = 'auto = hand-to-hand starts when the buyer arrives', type = 'enum', options = { 'auto', 'keypress', 'target' }, default = Config.Selling.Interaction },
            { key = 'sell_allow_override', label = 'Players may pick their own interaction', type = 'toggle', default = Config.Selling.AllowPlayerOverride },
            { key = 'sell_radius', label = 'Sell radius', unit = 'm', type = 'number', min = 10, max = 200, step = 5, default = Config.Selling.Radius },
            { key = 'sell_approach_chance', label = 'Buyer approach chance', unit = '%', type = 'number', min = 5, max = 100, step = 5, default = Config.Selling.ApproachChance },
            { key = 'sell_interval_min', label = 'Approach interval (min)', unit = 's', type = 'number', min = 3, max = 60, step = 1, default = Config.Selling.ApproachInterval[1] },
            { key = 'sell_interval_max', label = 'Approach interval (max)', unit = 's', type = 'number', min = 3, max = 120, step = 1, default = Config.Selling.ApproachInterval[2] },
            { key = 'sell_search_radius', label = 'Ambient buyer search radius', unit = 'm', type = 'number', min = 10, max = 60, step = 1, default = Config.Selling.BuyerSearchRadius },
            { key = 'sell_spawn_buyers', label = 'Spawn buyers when none nearby', type = 'toggle', default = Config.Selling.SpawnBuyers },
            { key = 'sell_min_interval', label = 'Min seconds between sales', unit = 's', type = 'number', min = 1, max = 60, step = 1, default = Config.Selling.MinSaleInterval },
            { key = 'sell_offer_timeout', label = 'Offer timeout', unit = 's', type = 'number', min = 5, max = 120, step = 5, default = Config.Selling.OfferTimeout },
            { key = 'sell_reject_chance', label = 'Buyer reject chance', unit = '%', type = 'number', min = 0, max = 100, step = 1, default = Config.Selling.RejectChance },
            { key = 'sell_police_chance', label = 'Police alert chance', unit = '%', type = 'number', min = 0, max = 100, step = 1, default = Config.Selling.PoliceAlertChance },
            { key = 'sell_amount_min', label = 'Buyer amount (min)', type = 'number', min = 1, max = 10, step = 1, default = Config.Selling.AmountRange[1] },
            { key = 'sell_amount_max', label = 'Buyer amount (max)', type = 'number', min = 1, max = 10, step = 1, default = Config.Selling.AmountRange[2] },
            { key = 'sell_price_var_min', label = 'Price variance (min)', unit = 'x', type = 'number', min = 0.5, max = 1.5, step = 0.05, default = Config.Selling.PriceVariance[1] },
            { key = 'sell_price_var_max', label = 'Price variance (max)', unit = 'x', type = 'number', min = 0.5, max = 2.0, step = 0.05, default = Config.Selling.PriceVariance[2] },
            { key = 'sell_payment', label = 'Payment', type = 'enum', options = { 'cash', 'item' }, default = Config.Payment.Type },
            { key = 'sell_payment_item', label = 'Payment item', hint = 'Only used when payment = item', type = 'text', default = Config.Payment.Item },
            { key = 'sell_dispatch', label = 'Police dispatch', hint = 'auto = use whichever supported system is running', type = 'enum', options = { 'auto', 'none', 'ps-dispatch', 'cd_dispatch', 'qs-dispatch', 'core_dispatch', 'rcore_dispatch', 'tk_dispatch', 'lb-tablet', 'origen_police', 'aty_dispatch', 'redutzu-mdt', 'event' }, default = Config.Selling.Dispatch },
        },
    },
    {
        group = 'Labs & Crafting',
        fields = {
            { key = 'lab_interaction', label = 'Lab interaction', hint = 'Third eye needs ox_target / qb-target; marker = walk up & press E', type = 'enum', options = { 'target', 'marker' }, default = Config.Crafting.UseTarget and 'target' or 'marker' },
            { key = 'craft_max_auto', label = 'Max auto-craft batches', type = 'number', min = 10, max = 500, step = 10, default = Config.Crafting.MaxAutoBatches },
        },
    },
    {
        group = 'Pickups',
        fields = {
            { key = 'pickup_interaction', label = 'Pickup interaction', hint = 'Third eye needs ox_target / qb-target; marker = walk up & press E', type = 'enum', options = { 'target', 'marker' }, default = Config.Pickups.UseTarget and 'target' or 'marker' },
        },
    },
    {
        group = 'Leaderboard',
        fields = {
            { key = 'lb_public', label = 'Everyone can view the leaderboard', hint = 'Off = admins only', type = 'toggle', default = true },
        },
    },
}

local fieldsByKey = {}
for _, g in ipairs(SCHEMA) do
    for _, f in ipairs(g.fields) do fieldsByKey[f.key] = f end
end

function Settings.Get(key)
    local v = values[key]
    if v ~= nil then return v end
    local f = fieldsByKey[key]
    return f and f.default or nil
end

function Settings.GetSchema() return SCHEMA end

function Settings.GetValues()
    local out = {}
    for key in pairs(fieldsByKey) do out[key] = Settings.Get(key) end
    return out
end

local function sanitizeValue(key, raw)
    local f = fieldsByKey[key]
    if not f then return nil end
    if f.type == 'number' then
        local v = tonumber(raw)
        if not v then return nil end
        if v < f.min then v = f.min elseif v > f.max then v = f.max end
        return Util.Round(v, 2)
    elseif f.type == 'toggle' then
        return raw == true
    elseif f.type == 'enum' then
        for _, o in ipairs(f.options) do
            if raw == o then return raw end
        end
        return nil
    elseif f.type == 'text' then
        return Util.SanitizeName(raw)
    end
    return nil
end

local function save()
    SaveResourceFile(GetCurrentResourceName(), DATA_FILE, json.encode(values), -1)
end

local function broadcast()
    TriggerClientEvent('nexdev_drugcreator:client:settingsUpdated', -1, Settings.GetValues())
end

CreateThread(function()
    local content = LoadResourceFile(GetCurrentResourceName(), DATA_FILE)
    local decoded = content and json.decode(content)
    if type(decoded) == 'table' then
        for key, raw in pairs(decoded) do
            local v = sanitizeValue(key, raw)
            if v ~= nil then values[key] = v end
        end
    end
    Util.Debug('runtime settings loaded')
end)

-- Any client may read the values (nothing secret in them).
Callback.Register('getRuntimeSettings', function()
    return Settings.GetValues()
end)

-- Only admins may write, every value re-validated here.
Callback.Register('saveConfig', function(src, payload)
    if not Bridge.IsAdmin(src) then return { ok = false, error = 'not authorized' } end
    if not Util.RateLimit(src, 'saveConfig', 1000) then return { ok = false, error = 'slow down' } end
    if type(payload) ~= 'table' then return { ok = false, error = 'invalid payload' } end

    for key, raw in pairs(payload) do
        local v = sanitizeValue(key, raw)
        if v ~= nil then values[key] = v end
    end
    -- Keep min/max pairs coherent.
    if Settings.Get('sell_interval_max') < Settings.Get('sell_interval_min') then
        values.sell_interval_max = Settings.Get('sell_interval_min')
    end
    if Settings.Get('sell_amount_max') < Settings.Get('sell_amount_min') then
        values.sell_amount_max = Settings.Get('sell_amount_min')
    end
    if Settings.Get('sell_price_var_max') < Settings.Get('sell_price_var_min') then
        values.sell_price_var_max = Settings.Get('sell_price_var_min')
    end

    save()
    broadcast()
    Util.Debug(('config saved by %s'):format(GetPlayerName(src)))
    return { ok = true, values = Settings.GetValues() }
end)
