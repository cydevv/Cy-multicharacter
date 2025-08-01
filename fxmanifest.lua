fx_version 'bodacious'

game 'gta5'

author 'Rc2'
description 'Jaber Mul'

lua54 "yes"



client_scripts {
    'config.lua',
    'locale.lua',
    'client/client_editable.lua',
    'client/client.lua',
    'default_skin.lua'
}


server_scripts {
    '@oxmysql/lib/MySQL.lua',

    'config.lua',
    'server/server_editable.lua',
    'server/server.lua',
    'default_skin.lua'
}

escrow_ignore {
    "config.lua",
    'server/server_editable.lua',
    'client/client_editable.lua',
}


ui_page 'nui/index.html'

files {
    "nui/*.*",
    "nui/assets/*.*",
}


dependency '/assetpacks'