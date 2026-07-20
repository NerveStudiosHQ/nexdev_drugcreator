fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nexdev_drugcreator'
author 'nex.dev (6disr, donk)'
description ''
version '1.0.0'

ui_page 'web/dist/index.html'

shared_scripts {
    'config.lua',
}

client_scripts {
    'client/bridge.lua',
    'client/callback.lua',
    'client/main.lua',
    'client/labs.lua',
    'client/pickups.lua',
    'client/effects.lua',
    'client/selling.lua',
}

server_scripts {
    'server/util.lua',
    'server/bridge.lua',
    'server/callback.lua',
    'server/settings.lua',
    'server/leaderboard.lua',
    'server/labs.lua',
    'server/pickups.lua',
    'server/drugs.lua',
    'server/effects.lua',
    'server/selling.lua',
}

files {
    'web/dist/index.html',
    'web/dist/assets/*',
    'data/drugs.json',
    'data/labs.json',
    'data/pickups.json',
    'data/settings.json',
    'data/leaderboard.json',
}
