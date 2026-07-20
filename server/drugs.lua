-- Drug definition store: seeded from Config.DefaultDrugs, persisted to
-- data/drugs.json, editable in-game through the admin creator panel.
Drugs = {}

local DATA_FILE = 'data/drugs.json'
local store = {}      -- name → definition
local ordered = {}    -- stable order for UI

local function rebuildOrder()
    ordered = {}
    for _, def in pairs(store) do ordered[#ordered + 1] = def end
    table.sort(ordered, function(a, b) return a.name < b.name end)
end

local function save()
    SaveResourceFile(GetCurrentResourceName(), DATA_FILE, json.encode(ordered), -1)
end

--- Clamps & sanitizes a raw definition. Returns nil + reason when invalid.
--- Every value is normalized server side — the creator UI is advisory only.
local function sanitizeDefinition(raw)
    if type(raw) ~= 'table' then return nil, 'invalid payload' end

    local name = Util.SanitizeName(raw.name)
    local label = Util.SanitizeLabel(raw.label)
    local item = Util.SanitizeName(raw.item)
    if not name or not label or not item then return nil, 'name, label and item are required' end

    local useAnim = 'none'
    if type(raw.useAnim) == 'string' then
        for _, a in ipairs(Config.UseAnimations) do
            if raw.useAnim == a.id then useAnim = a.id break end
        end
    end

    local def = {
        name = name,
        label = label,
        item = item,
        price = math.floor(Util.Clamp(raw.price, 1, 100000)),
        sellable = raw.sellable == true,
        useAnim = useAnim,
        effects = {},
        recipe = nil,
    }

    local fx = type(raw.effects) == 'table' and raw.effects or {}
    local lim = Config.EffectLimits
    def.effects = {
        sprint       = Util.Round(Util.Clamp(fx.sprint, lim.sprint.min, lim.sprint.max), 2),
        swim         = Util.Round(Util.Clamp(fx.swim, lim.swim.min, lim.swim.max), 2),
        stamina      = fx.stamina == true,
        jump         = fx.jump == true,
        lung         = fx.lung == true,
        nightVision  = fx.nightVision == true,
        thermal      = fx.thermal == true,
        drunk        = fx.drunk == true,
        duration     = math.floor(Util.Clamp(fx.duration, lim.duration.min, lim.duration.max)),
        stress       = math.floor(Util.Clamp(fx.stress, lim.stress.min, lim.stress.max)),
        hunger       = math.floor(Util.Clamp(fx.hunger, lim.hunger.min, lim.hunger.max)),
        thirst       = math.floor(Util.Clamp(fx.thirst, lim.thirst.min, lim.thirst.max)),
        armor        = math.floor(Util.Clamp(fx.armor, lim.armor.min, lim.armor.max)),
        health       = math.floor(Util.Clamp(fx.health, lim.health.min, lim.health.max)),
        healthRegen  = Util.Round(Util.Clamp(fx.healthRegen, lim.healthRegen.min, lim.healthRegen.max), 1),
        damageResist = math.floor(Util.Clamp(fx.damageResist, lim.damageResist.min, lim.damageResist.max)),
        screen       = 'none',
        timecycle    = 'none',
    }
    if type(fx.screen) == 'string' then
        for _, allowed in ipairs(Config.ScreenEffects) do
            if fx.screen == allowed then def.effects.screen = allowed break end
        end
    end
    if type(fx.timecycle) == 'string' then
        for _, allowed in ipairs(Config.Timecycles) do
            if fx.timecycle == allowed then def.effects.timecycle = allowed break end
        end
    end

    -- Overdose: uses of this drug are counted server side; exceeding maxUses
    -- inside the window triggers the overdose instead of the high.
    if type(raw.overdose) == 'table' and raw.overdose.enabled == true then
        def.overdose = {
            enabled = true,
            maxUses = math.floor(Util.Clamp(raw.overdose.maxUses, lim.odUses.min, lim.odUses.max)),
            window  = math.floor(Util.Clamp(raw.overdose.window, lim.odWindow.min, lim.odWindow.max)),
            damage  = math.floor(Util.Clamp(raw.overdose.damage, lim.odDamage.min, lim.odDamage.max)),
        }
    end

    if type(raw.recipe) == 'table' and type(raw.recipe.ingredients) == 'table' then
        local ingredients = {}
        for i, ing in ipairs(raw.recipe.ingredients) do
            if i > 8 then break end
            local ingItem = Util.SanitizeName(ing.item)
            if ingItem and ingItem ~= item then
                ingredients[#ingredients + 1] = {
                    item = ingItem,
                    count = math.floor(Util.Clamp(ing.count, 1, 100)),
                }
            end
        end
        if #ingredients > 0 then
            def.recipe = {
                craftTime = math.floor(Util.Clamp(raw.recipe.craftTime, 1, 3600)),
                amount = math.floor(Util.Clamp(raw.recipe.amount, 1, 50)),
                ingredients = ingredients,
            }
        end
    end

    return def
end

function Drugs.Get(name) return store[name] end
function Drugs.GetAll() return ordered end

function Drugs.GetSellable()
    local out = {}
    for _, def in ipairs(ordered) do
        if def.sellable then out[#out + 1] = def end
    end
    return out
end

local function load()
    local content = LoadResourceFile(GetCurrentResourceName(), DATA_FILE)
    local decoded = content and json.decode(content)

    if type(decoded) == 'table' and #decoded > 0 then
        for _, raw in ipairs(decoded) do
            local def = sanitizeDefinition(raw)
            if def then store[def.name] = def end
        end
    else
        for _, raw in ipairs(Config.DefaultDrugs) do
            local def, err = sanitizeDefinition(raw)
            if def then store[def.name] = def
            else print(('^1[nexdev_drugcreator] bad default drug: %s^0'):format(err)) end
        end
        rebuildOrder()
        save()
    end
    rebuildOrder()
    Effects.RegisterAll()
    Util.Debug(('loaded %d drug definitions'):format(#ordered))
end

--- Server-side snapshot of how many of each recipe ingredient the player
--- holds — drives the UI's "can craft" math, refreshed after every cycle.
local function ingredientCounts(src)
    local counts = {}
    for _, def in ipairs(ordered) do
        if def.recipe then
            for _, ing in ipairs(def.recipe.ingredients) do
                if counts[ing.item] == nil then
                    counts[ing.item] = Bridge.GetItemCount(src, ing.item)
                end
            end
        end
    end
    return counts
end

-- ── Panel data ──────────────────────────────────────────────────────────────
Callback.Register('getPanelData', function(src)
    local isAdmin = Bridge.IsAdmin(src)
    return {
        drugs = ordered,
        isAdmin = isAdmin,
        limits = Config.EffectLimits,
        screenEffects = Config.ScreenEffects,
        interaction = Settings.Get('sell_interaction'),
        allowOverride = Settings.Get('sell_allow_override'),
        lbVisible = Settings.Get('lb_public') or isAdmin,
        settingsSchema = isAdmin and Settings.GetSchema() or nil,
        settingsValues = isAdmin and Settings.GetValues() or nil,
        keys = Config.Keys,
        defaultKey = Config.Selling.Key,
        ingredientCounts = ingredientCounts(src),
        labs = Labs.GetAll(),
        propModels = Config.Crafting.PropModels,
        pickups = Pickups.GetAll(),
        pickupModels = Config.Pickups.PropModels,
        pickupAnims = Config.Pickups.Animations,
        useAnims = Config.UseAnimations,
        timecycles = Config.Timecycles,
    }
end)

-- ── Admin creator CRUD (admin verified server side on every call) ───────────
Callback.Register('saveDrug', function(src, raw)
    if not Bridge.IsAdmin(src) then return { ok = false, error = 'not authorized' } end
    if not Util.RateLimit(src, 'saveDrug', 1000) then return { ok = false, error = 'slow down' } end

    local def, err = sanitizeDefinition(raw)
    if not def then return { ok = false, error = err } end

    store[def.name] = def
    rebuildOrder()
    save()
    Effects.RegisterAll()
    Util.Debug(('drug %s saved by %s'):format(def.name, GetPlayerName(src)))
    return { ok = true, drugs = ordered }
end)

Callback.Register('deleteDrug', function(src, payload)
    if not Bridge.IsAdmin(src) then return { ok = false, error = 'not authorized' } end
    local name = Util.SanitizeName(type(payload) == 'table' and payload.name or nil)
    if not name or not store[name] then return { ok = false, error = 'unknown drug' } end

    store[name] = nil
    rebuildOrder()
    save()
    return { ok = true, drugs = ordered }
end)

-- ── Crafting ────────────────────────────────────────────────────────────────
-- Batch/auto crafting: the whole loop runs server side. Every cycle re-checks
-- lab proximity and ingredient stock, removes ingredients (rollback on
-- failure), waits the recipe time, then adds the output. The UI progress bar
-- is purely cosmetic.
local crafting = {} -- src → { cancel = boolean }

--- Removes one cycle's ingredients; rolls back and returns false on failure.
local function takeIngredients(src, recipe)
    local removed = {}
    for _, ing in ipairs(recipe.ingredients) do
        if Bridge.RemoveItem(src, ing.item, ing.count) then
            removed[#removed + 1] = ing
        else
            for _, r in ipairs(removed) do Bridge.AddItem(src, r.item, r.count) end
            return false
        end
    end
    return true
end

local function refundIngredients(src, recipe)
    for _, ing in ipairs(recipe.ingredients) do
        Bridge.AddItem(src, ing.item, ing.count)
    end
end

Callback.Register('craftDrug', function(src, payload)
    local name = Util.SanitizeName(type(payload) == 'table' and payload.name or nil)
    local def = name and store[name] or nil
    if not def or not def.recipe then return { ok = false, error = 'that cannot be crafted' } end
    if crafting[src] then return { ok = false, error = 'already crafting' } end
    if not Labs.IsNear(src) then return { ok = false, error = 'you are not at a lab' } end
    if not Util.RateLimit(src, 'craft', 1000) then return { ok = false, error = 'slow down' } end

    local maxBatches = Settings.Get('craft_max_auto')
    local auto = type(payload) == 'table' and payload.auto == true
    local target
    if auto then
        target = maxBatches
    else
        target = math.floor(Util.Clamp(type(payload) == 'table' and payload.count or 1, 1, maxBatches))
    end

    -- At least one full cycle must be possible before we commit.
    for _, ing in ipairs(def.recipe.ingredients) do
        if Bridge.GetItemCount(src, ing.item) < ing.count then
            return { ok = false, error = ('missing %dx %s'):format(ing.count, ing.item) }
        end
    end

    crafting[src] = { cancel = false }
    local recipe = def.recipe

    CreateThread(function()
        local made = 0
        while made < target do
            local state = crafting[src]
            if not state or state.cancel then break end
            if not Bridge.GetPlayer(src) then crafting[src] = nil return end
            if not Labs.IsNear(src) then
                Bridge.Notify(src, 'Crafting stopped — you left the lab', 'error')
                break
            end
            if not takeIngredients(src, recipe) then
                if auto and made > 0 then
                    Bridge.Notify(src, 'Auto-craft finished — out of ingredients', 'info')
                else
                    Bridge.Notify(src, 'Missing ingredients', 'error')
                end
                break
            end

            Wait(recipe.craftTime * 1000)

            if not Bridge.GetPlayer(src) then crafting[src] = nil return end
            state = crafting[src]
            if (not state or state.cancel) or not Labs.IsNear(src) then
                refundIngredients(src, recipe)
                Bridge.Notify(src, 'Crafting cancelled — ingredients returned', 'info')
                break
            end
            if not Bridge.AddItem(src, def.item, recipe.amount) then
                refundIngredients(src, recipe)
                Bridge.Notify(src, 'Could not carry the result — ingredients returned', 'error')
                break
            end

            made += 1
            TriggerClientEvent('nexdev_drugcreator:client:craftProgress', src, {
                name = def.name, made = made, target = target,
                counts = ingredientCounts(src),
            })
        end

        crafting[src] = nil
        TriggerClientEvent('nexdev_drugcreator:client:craftEnd', src, {
            name = def.name, made = made,
            counts = ingredientCounts(src),
        })
        if made > 0 then
            Bridge.Notify(src, ('Crafted %dx %s'):format(made * recipe.amount, def.label), 'success')
        end
    end)

    return { ok = true, craftTime = recipe.craftTime, target = target, auto = auto }
end)

Callback.Register('cancelCraft', function(src)
    local state = crafting[src]
    if state then state.cancel = true end
    return { ok = true }
end)

AddEventHandler('playerDropped', function()
    local state = crafting[source]
    if state then state.cancel = true end
end)

-- ── Commands ────────────────────────────────────────────────────────────────
RegisterCommand(Config.Commands.Creator, function(src)
    if src == 0 then return end
    if not Bridge.IsAdmin(src) then
        Bridge.Notify(src, 'You are not allowed to do that', 'error')
        return
    end
    TriggerClientEvent('nexdev_drugcreator:client:openPanel', src, 'creator')
end, false)

CreateThread(load)
