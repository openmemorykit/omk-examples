local fivem_fake = require('test.support.fivem_fake')

describe('fxmanifest.lua', function()
  local manifest

  setup(function()
    manifest = fivem_fake.read_manifest('omk_example_lua/fxmanifest.lua')
  end)

  it('declares the game, the Lua version and the dependency on the kit', function()
    assert.equal('gta5', manifest.fields.game)
    assert.equal('yes', manifest.fields.lua54)
    assert.is_string(manifest.fields.fx_version)
    assert.same({ 'omk_ui' }, manifest.dependencies)
  end)

  it('names the resource and carries the same version, repository and license as the TypeScript one', function()
    assert.equal('omk_example_lua', manifest.fields.name)
    assert.equal('0.1.1', manifest.fields.version)
    assert.equal('https://github.com/openmemorykit/omk-examples', manifest.fields.repository)
    assert.equal('MIT', manifest.fields.license)
    assert.is_string(manifest.fields.description)
  end)

  it('loads the shared file for both sides', function()
    assert.same({ 'shared/notes_shared.lua' }, manifest.shared)
  end)

  it('loads the SDK first, then each client file one by one, main.lua last', function()
    assert.same({
      '@omk_ui/lib/client.lua',
      'client/notes_radial.lua',
      'client/notes_notify.lua',
      'client/notes_list.lua',
      'client/notes_form.lua',
      'client/note_detail.lua',
      'client/notes_prompt.lua',
      'client/notes_server_link.lua',
      'client/main.lua',
    }, manifest.client)
  end)

  it('loads each server file one by one, main.lua last, without the SDK', function()
    assert.same({ 'server/notes_store.lua', 'server/main.lua' }, manifest.server)
  end)

  it('lists no wildcard', function()
    for _, group in ipairs({ manifest.shared, manifest.client, manifest.server }) do
      for _, file in ipairs(group) do assert.is_nil(file:find('*', 1, true), file) end
    end
  end)

  it('lists every Lua file of the resource, and only existing files', function()
    local listed = {}
    for _, group in ipairs({ manifest.shared, manifest.client, manifest.server }) do
      for _, file in ipairs(group) do
        if file:sub(1, 1) ~= '@' then listed['omk_example_lua/' .. file] = true end
      end
    end

    for path in pairs(listed) do
      local handle = io.open(path, 'r')
      assert.is_truthy(handle, 'missing file ' .. path)
      handle:close()
    end

    local directory_listing = io.popen('find omk_example_lua -name "*.lua" ! -name fxmanifest.lua')
    for path in directory_listing:lines() do
      assert.is_true(listed[path], 'not in the manifest: ' .. path)
    end
    directory_listing:close()
  end)
end)
