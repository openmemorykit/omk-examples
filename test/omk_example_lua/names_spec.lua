local fivem_fake = require('test.support.fivem_fake')
local helpers = require('test.omk_example_lua.helpers')

-- The names agreed with the TypeScript example (src/omk_example_ts): files in
-- kebab-case there and snake_case here, same identifiers, same event names.
local agreed = {
  client_files = { 'notes-radial', 'notes-list', 'notes-form', 'note-detail', 'notes-prompt', 'notes-server-link', 'main' },
  server_files = { 'notes-store', 'main' },
  shared_file = 'notes-shared',
  screen_ids = { radial_entry = 'notes.main', list = 'notes.list', add_form = 'notes.add', detail = 'notes.detail', prompt = 'notes.prompt' },
  event_suffixes = { list_notes = 'listNotes', add_note = 'addNote', delete_note = 'deleteNote', reply = 'reply' },
  limits = { title_min = 3, title_max = 40, notes_per_player = 50, notes_per_page = 10, reply_timeout_ms = 5000 },
}

local typescript_directory = 'src/omk_example_ts'

local function to_kebab_case(snake_case_name)
  return (snake_case_name:gsub('_', '-'))
end

local function lua_file_names(files, directory)
  local names = {}
  for _, file in ipairs(files) do
    local name = file:match('^' .. directory .. '/(.+)%.lua$')
    if name then names[#names + 1] = to_kebab_case(name) end
  end
  return names
end

local function read_file(path)
  local handle = io.open(path, 'r')
  if not handle then return nil end
  local content = handle:read('a')
  handle:close()
  return content
end

local function typescript_names(directory)
  local names = {}
  local listing = io.popen('ls ' .. typescript_directory .. '/' .. directory .. ' 2>/dev/null')
  for file in listing:lines() do
    local name = file:match('^(.+)%.ts$')
    if name then names[#names + 1] = name end
  end
  listing:close()
  table.sort(names)
  return names
end

local function sorted_copy(list)
  local copy = { table.unpack(list) }
  table.sort(copy)
  return copy
end

local function typescript_example_exists()
  return read_file(typescript_directory .. '/shared/notes-shared.ts') ~= nil
end

local function mentions(typescript_source, value)
  return typescript_source:find("'" .. value, 1, true) or typescript_source:find('"' .. value, 1, true)
end

describe('names shared with the TypeScript example', function()
  local manifest, shared

  setup(function()
    manifest = fivem_fake.read_manifest('omk_example_lua/fxmanifest.lua')
    local _, _, notes_example = helpers.load_client()
    shared = notes_example.notes_shared
  end)

  it('has the agreed client files, same order as the manifest', function()
    assert.same(agreed.client_files, lua_file_names(manifest.client, 'client'))
  end)

  it('has the agreed server files', function()
    assert.same(agreed.server_files, lua_file_names(manifest.server, 'server'))
  end)

  it('has the agreed shared file', function()
    assert.same({ agreed.shared_file }, lua_file_names(manifest.shared, 'shared'))
  end)

  it('uses the agreed screen identifiers', function()
    for key, identifier in pairs(agreed.screen_ids) do assert.equal(identifier, shared.screen_ids[key], key) end
  end)

  it('uses the agreed event names, prefixed with the resource name', function()
    for key, suffix in pairs(agreed.event_suffixes) do
      assert.equal('omk_example_lua:' .. suffix, shared.event_names[key])
    end
  end)

  it('uses the agreed limits', function()
    for key, value in pairs(agreed.limits) do assert.equal(value, shared.limits[key], key) end
  end)

  it('keeps every identifier valid for the kit: lowercase, digits and . _ : -', function()
    local function check(identifier) assert.truthy(identifier:match('^[a-z0-9][a-z0-9_.:-]*$'), identifier) end
    for _, identifier in pairs(shared.screen_ids) do check(identifier) end
    for _, identifier in pairs(shared.item_ids) do check(identifier) end
  end)

  describe('against the TypeScript example when it is present', function()
    it('has the same client and server file names', function()
      if not typescript_example_exists() then
        return pending('src/omk_example_ts is not in this branch: the controller runs this check after the merge')
      end

      assert.same(sorted_copy(agreed.client_files), typescript_names('client'))
      assert.same(sorted_copy(agreed.server_files), typescript_names('server'))
    end)

    it('uses the same identifiers and event names in notes-shared.ts', function()
      if not typescript_example_exists() then
        return pending('src/omk_example_ts is not in this branch: the controller runs this check after the merge')
      end
      local source = read_file(typescript_directory .. '/shared/notes-shared.ts')

      for key, identifier in pairs(shared.screen_ids) do assert.truthy(mentions(source, identifier), key) end
      for key, identifier in pairs(shared.item_ids) do assert.truthy(mentions(source, identifier), key) end
      for key, suffix in pairs(agreed.event_suffixes) do assert.truthy(mentions(source, 'omk_example_ts:' .. suffix), key) end
    end)
  end)
end)
