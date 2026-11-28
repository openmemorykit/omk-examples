-- Loaded on both sides (shared_script). Creates the only global of the
-- resource, NotesExample; every other file adds its own table to it.
local resource_name = 'omk_example_lua'

NotesExample = {
  notes_shared = {
    resource_name = resource_name,

    screen_ids = {
      radial_entry = 'notes.main',
      list = 'notes.list',
      add_form = 'notes.add',
      detail = 'notes.detail',
      prompt = 'notes.prompt',
      delete_confirmation = 'notes.delete',
    },

    item_ids = {
      show_prompt = 'prompt',
      add_note = 'add',
      previous_page = 'previous',
      next_page = 'next',
      delete_note = 'delete',
      title_field = 'title',
      note_prefix = 'note.',
    },

    event_names = {
      list_notes = resource_name .. ':listNotes',
      add_note = resource_name .. ':addNote',
      delete_note = resource_name .. ':deleteNote',
      reply = resource_name .. ':reply',
    },

    -- The kit counts text in UTF-16 units; utf8.len is the closest in Lua.
    limits = {
      title_min = 3,
      title_max = 40,
      notes_per_player = 50,
      notes_per_page = 10,
      reply_timeout_ms = 5000,
    },

    -- Same values as OmkUi.FormOutcome. The server has no SDK, so it needs its own copy.
    form_outcome = {
      Accepted = 'accepted',
      Rejected = 'rejected',
    },

    value_types = {
      Integer = 'integer',
      String = 'string',
      Table = 'table',
    },
  },
}
