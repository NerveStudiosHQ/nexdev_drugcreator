-- Persistent drug-sale leaderboard (data/leaderboard.json, keyed by
-- framework identifier). The Discord webhook URL is read EXCLUSIVELY from the
-- server convar below — it is never stored in any resource file and never
-- sent to a client.
--
--   server.cfg:  set nexdev_drugcreator_webhook "https://discord.com/api/webhooks/…"
--   (use `set`, NOT `setr` — setr would replicate the URL to every client)
Leaderboard = {}

local WEBHOOK_CONVAR = 'nexdev_drugcreator_webhook'
local DATA_FILE = 'data/leaderboard.json'
local stats = {} -- identifier → { name, sales, earned, last }
local dirty = false

local function save()
    SaveResourceFile(GetCurrentResourceName(), DATA_FILE, json.encode(stats), -1)
    dirty = false
end

CreateThread(function()
    local content = LoadResourceFile(GetCurrentResourceName(), DATA_FILE)
    local decoded = content and json.decode(content)
    if type(decoded) == 'table' then stats = decoded end

    while true do
        Wait(60000)
        if dirty then save() end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and dirty then save() end
end)

--- Called by the selling flow after a verified, completed sale.
function Leaderboard.Record(src, price)
    local id = Bridge.GetIdentifier(src)
    if not id then return end
    local s = stats[id] or { sales = 0, earned = 0 }
    s.name = Bridge.GetCharName(src)
    s.sales += 1
    s.earned += price
    s.last = os.time()
    stats[id] = s
    dirty = true
end

local function sortedRows()
    local rows = {}
    for _, s in pairs(stats) do
        rows[#rows + 1] = { name = s.name or 'Unknown', sales = s.sales or 0, earned = s.earned or 0 }
    end
    table.sort(rows, function(a, b) return a.earned > b.earned end)
    while #rows > 100 do rows[#rows] = nil end
    return rows
end

Callback.Register('getLeaderboard', function(src)
    if not Settings.Get('lb_public') and not Bridge.IsAdmin(src) then
        return { ok = false, error = 'leaderboard is disabled' }
    end
    return { ok = true, rows = sortedRows() }
end)

Callback.Register('sendLeaderboard', function(src)
    if not Bridge.IsAdmin(src) then return { ok = false, error = 'not authorized' } end
    if not Util.RateLimit(src, 'sendLeaderboard', 30000) then
        return { ok = false, error = 'please wait before sending again' }
    end

    local webhook = GetConvar(WEBHOOK_CONVAR, '')
    if webhook == '' then
        return { ok = false, error = ('convar %s is not set in server.cfg'):format(WEBHOOK_CONVAR) }
    end

    local rows = sortedRows()
    if #rows == 0 then return { ok = false, error = 'no sales recorded yet' } end

    local lines = {}
    local medals = { '🥇', '🥈', '🥉' }
    for i = 1, math.min(10, #rows) do
        local r = rows[i]
        lines[#lines + 1] = ('%s **%s** — $%s  (%d sales)'):format(
            medals[i] or ('**%d.**'):format(i), r.name, r.earned, r.sales)
    end

    local payload = json.encode({
        username = 'Drug Creator',
        embeds = {
            {
                title = '💊 Drug Sales Leaderboard',
                description = table.concat(lines, '\n'),
                color = 15132390, -- near-white to match the panel
                footer = { text = 'nexdev_drugcreator' },
                timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ'),
            },
        },
    })

    local p = promise.new()
    PerformHttpRequest(webhook, function(code)
        p:resolve(code)
    end, 'POST', payload, { ['Content-Type'] = 'application/json' })
    local code = Citizen.Await(p)

    if code == 200 or code == 204 then
        Util.Debug(('leaderboard sent to Discord by %s'):format(GetPlayerName(src)))
        return { ok = true }
    end
    return { ok = false, error = ('webhook returned %s'):format(code) }
end)
