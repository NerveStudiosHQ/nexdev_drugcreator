-- Registers every drug as a usable item and applies its effects.
-- The client NEVER tells the server which effects to apply: the item use is
-- validated here, statuses are written through the framework server side, and
-- the client only receives the already-clamped movement/visual payload.
Effects = {}

local registered = {} -- item → true (frameworks don't support unregistering; we gate by lookup)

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

    local fx = def.effects

    -- Needs & stress handled entirely server side through the framework.
    Bridge.ApplyStatus(src, { hunger = fx.hunger, thirst = fx.thirst, stress = fx.stress })

    -- Movement/stamina/armor/health are applied by the client, but only from
    -- this server-initiated event carrying server-clamped values.
    TriggerClientEvent('nexdev_drugcreator:client:applyEffects', src, {
        label = def.label,
        useAnim = def.useAnim,
        sprint = fx.sprint,
        stamina = fx.stamina,
        duration = fx.duration,
        armor = fx.armor,
        health = fx.health,
        screen = fx.screen,
    })
end
