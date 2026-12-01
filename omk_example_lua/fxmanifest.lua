fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'omk_example_lua'
description 'OMK example: a notes menu written in Lua with the omk_ui SDK'
version '0.1.1'
repository 'https://github.com/openmemorykit/omk-examples'
license 'MIT'

dependency 'omk_ui'

shared_script 'shared/notes_shared.lua'

client_scripts {
  '@omk_ui/lib/client.lua',
  'client/notes_radial.lua',
  'client/notes_notify.lua',
  'client/notes_list.lua',
  'client/notes_form.lua',
  'client/note_detail.lua',
  'client/notes_prompt.lua',
  'client/notes_server_link.lua',
  'client/main.lua',
}

server_scripts {
  'server/notes_store.lua',
  'server/main.lua',
}
