-- Loaded on both sides (shared_script). Creates the only global of the
-- resource, NotesExample; every other file adds its own table to it.
local resource_name = 'omk_example_lua'

NotesExample = {
  notes_shared = {
    resource_name = resource_name,

    screen_ids = {
      main = 'notes.main',
      list = 'notes.list',
      add = 'notes.add',
      detail = 'notes.detail',
      prompt = 'notes.prompt',
      delete_confirmation = 'notes.delete',
    },

    event_names = {
      list_notes = resource_name .. ':listNotes',
      add_note = resource_name .. ':addNote',
      delete_note = resource_name .. ':deleteNote',
      reply = resource_name .. ':reply',
    },

    -- The kit counts text in UTF-16 units; utf8.len is the closest in Lua.
    limits = {
      title_min_length = 3,
      title_max_length = 40,
      notes_per_player_max = 50,
      notes_per_page = 10,
      reply_timeout_ms = 5000,
    },

    texts = {
      server_did_not_answer = 'Server did not answer',
    },

    note_count_text = function(count)
      if count == 1 then return '1 note' end
      return string.format('%d notes', count)
    end,

    -- Same values as OmkUi.FormOutcome. The server has no SDK, so it needs its own copy.
    form_outcome = {
      Accepted = 'accepted',
      Rejected = 'rejected',
    },

    value_types = {
      Boolean = 'boolean',
      Integer = 'integer',
      String = 'string',
      Table = 'table',
    },
  },
}
