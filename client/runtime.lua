-- Client mirror of the server's runtime settings. Values are informational
-- only on this side (they shape prompts, loops and visuals) — every outcome
-- is still validated server side against the server's own copy.
RS = { values = {} }

--- Runtime setting with fallback while the first sync is pending.
function RS.Get(key, fallback)
    local v = RS.values[key]
    if v == nil then return fallback end
    return v
end

RegisterNetEvent('nexdev_drugcreator:client:settingsUpdated', function(values)
    RS.values = type(values) == 'table' and values or {}
    TriggerEvent('nexdev_drugcreator:client:rsRefresh')
end)

CreateThread(function()
    Wait(1500)
    local result
    repeat
        result = Callback.Await('getRuntimeSettings')
        if not result then Wait(5000) end
    until result
    RS.values = result
    TriggerEvent('nexdev_drugcreator:client:rsRefresh')
end)
