-- Registers every drug as a usable item and applies its effects.
-- The client NEVER tells the server which effects to apply: the item use is
-- validated here, statuses are written through the framework server side, and
-- the client only receives the already-clamped effect payload. Overdose
-- tracking (uses per window) also lives here so it can't be bypassed.
Effects = {}

local registered = {} -- item → true (frameworks don't support unregistering; we gate by lookup)
local usage = {}      -- src → { [drugName] = { timestamps... } }

function Effects.RegisterAll()
    for _, def in ipairs(Drugs.GetAll()) do
        if not registered[def.item] then
            registered[def.item] = true
            Bridge.RegisterUsableItem(def.item, function(src)
                Effects.Use(src, def.item)
            end)
        end
    end
end

--- Returns true when this use pushes the player over the drug's limit.
local function checkOverdose(src, def)
    if not def.overdose then return false end
    local now = os.time()
    usage[src] = usage[src] or {}

    local pruned = {}
    for _, t in ipairs(usage[src][def.name] or {}) do
        if (now - t) < def.overdose.window then pruned[#pruned + 1] = t end
    end
    pruned[#pruned + 1] = now
    usage[src][def.name] = pruned

    if #pruned > def.overdose.maxUses then
        usage[src][def.name] = {} -- reset so recovery is possible
        return true
    end
    return false
end

function Effects.Use(src, item)
    -- Re-resolve the definition on every use so edits/deletions apply live.
    local def
    for _, d in ipairs(Drugs.GetAll()) do
        if d.item == item then def = d break end
    end
    if not def then return end
    if not Util.RateLimit(src, 'use:' .. item, 2000) then return end

    -- Consume exactly one, verified server side.
    if not Bridge.RemoveItem(src, item, 1) then
        Bridge.Notify(src, 'You do not have that', 'error')
        return
    end

    -- Too much too fast → the overdose replaces the high entirely.
    if checkOverdose(src, def) then
        Bridge.Notify(src, 'Your heart is racing... you took too much', 'error')
        TriggerClientEvent('nexdev_drugcreator:client:overdose', src, {
            damage = def.overdose.damage,
        })
        return
    end

    local fx = def.effects

    -- Needs & stress handled entirely server side through the framework.
    Bridge.ApplyStatus(src, { hunger = fx.hunger, thirst = fx.thirst, stress = fx.stress })

    -- Everything else is applied by the client, but only from this
    -- server-initiated event carrying server-clamped values.
    TriggerClientEvent('nexdev_drugcreator:client:applyEffects', src, {
        label = def.label,
        useAnim = def.useAnim,
        sprint = fx.sprint,
        swim = fx.swim,
        stamina = fx.stamina,
        jump = fx.jump,
        lung = fx.lung,
        nightVision = fx.nightVision,
        thermal = fx.thermal,
        drunk = fx.drunk,
        duration = fx.duration,
        armor = fx.armor,
        health = fx.health,
        healthRegen = fx.healthRegen,
        damageResist = fx.damageResist,
        screen = fx.screen,
        timecycle = fx.timecycle,
    })
end

AddEventHandler('playerDropped', function()
    usage[source] = nil
end)
