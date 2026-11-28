fx_version 'cerulean'
game 'gta5'
lua54 'yes'

description 'Notes menu for omk_ui, written with the Lua SDK'

dependency 'omk_ui'

shared_script 'shared/notes_shared.lua'

client_scripts {
  '@omk_ui/lib/client.lua',
  'client/notes_radial.lua',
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
