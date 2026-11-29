local helpers = require('test.omk_example_lua.helpers')

describe('notes_store', function()
  local store, shared, outcomes, limits
  local player = 7
  local other_player = 8

  before_each(function()
    local _, notes_example = helpers.load_server()
    store = notes_example.notes_store
    shared = notes_example.notes_shared
    outcomes = shared.form_outcome
    limits = shared.limits
  end)

  local function add_notes(player_source, count)
    for number = 1, count do store.add(player_source, 'Note number ' .. number) end
  end

  it('starts with no notes', function()
    assert.same({ notes = {} }, store.list(player))
  end)

  it('accepts a title and returns the player notes with an id', function()
    local result = store.add(player, 'Buy bread')

    assert.equal(outcomes.Accepted, result.outcome)
    assert.is_nil(result.fieldErrors)
    assert.same({ { id = 1, title = 'Buy bread' } }, result.notes)
    assert.same({ { id = 1, title = 'Buy bread' } }, store.list(player).notes)
  end)

  it('gives increasing ids that are never reused after a deletion', function()
    store.add(player, 'First')
    store.add(player, 'Second')
    store.remove(player, 2)
    local result = store.add(player, 'Third')

    assert.same({ 1, 3 }, { result.notes[1].id, result.notes[2].id })
  end)

  it('refuses a duplicate title with a field error', function()
    store.add(player, 'Buy bread')
    local result = store.add(player, 'Buy bread')

    assert.equal(outcomes.Rejected, result.outcome)
    assert.equal('Title already used', result.fieldErrors.title)
    assert.equal(1, #result.notes)
  end)

  it('lets two players use the same title', function()
    store.add(player, 'Buy bread')
    local result = store.add(other_player, 'Buy bread')

    assert.equal(outcomes.Accepted, result.outcome)
  end)

  it('refuses a title that is too short', function()
    local result = store.add(player, 'ab')

    assert.equal(outcomes.Rejected, result.outcome)
    assert.equal('Title must have 3 to 40 characters', result.fieldErrors.title)
    assert.same({}, result.notes)
  end)

  it('refuses a title that is too long', function()
    local result = store.add(player, string.rep('a', limits.title_max_length + 1))

    assert.equal(outcomes.Rejected, result.outcome)
  end)

  it('accepts titles of exactly the minimum and the maximum length', function()
    assert.equal(outcomes.Accepted, store.add(player, string.rep('a', limits.title_min_length)).outcome)
    assert.equal(outcomes.Accepted, store.add(player, string.rep('b', limits.title_max_length)).outcome)
  end)

  it('counts characters with utf8.len, not bytes', function()
    local accented_maximum = string.rep('é', limits.title_max_length)
    assert.is_true(#accented_maximum > limits.title_max_length)

    assert.equal(outcomes.Accepted, store.add(player, accented_maximum).outcome)
    assert.equal(outcomes.Rejected, store.add(player, accented_maximum .. 'é').outcome)
    assert.equal(outcomes.Accepted, store.add(player, "Réunion d'été").outcome)
  end)

  it('refuses a title that is not text or not valid UTF-8, with the wrong length text', function()
    for _, title in ipairs({ 42, {}, 'bad \255\254 bytes' }) do
      local result = store.add(player, title)
      assert.equal(outcomes.Rejected, result.outcome)
      assert.equal('Title must have 3 to 40 characters', result.fieldErrors.title)
    end
    assert.equal(outcomes.Rejected, store.add(player, nil).outcome)
  end)

  it('accepts 40 emoji: utf8.len counts 40 code points where the kit counts 80 UTF-16 units', function()
    assert.equal(outcomes.Accepted, store.add(player, string.rep('😀', limits.title_max_length)).outcome)
  end)

  it('refuses the note after the limit and keeps the first fifty', function()
    add_notes(player, limits.notes_per_player_max)

    local result = store.add(player, 'One too many')

    assert.equal(outcomes.Rejected, result.outcome)
    assert.equal('At most 50 notes', result.fieldErrors.title)
    assert.equal(limits.notes_per_player_max, #result.notes)
    assert.equal(limits.notes_per_player_max, #store.list(player).notes)
  end)

  it('says the title is already used, not that the limit is reached, when both apply', function()
    add_notes(player, limits.notes_per_player_max)

    local result = store.add(player, 'Note number 1')

    assert.equal('Title already used', result.fieldErrors.title)
  end)

  it('counts the limit per player', function()
    add_notes(player, limits.notes_per_player_max)

    assert.equal(outcomes.Accepted, store.add(other_player, 'Mine').outcome)
  end)

  it('deletes a note of the player and returns the remaining notes', function()
    store.add(player, 'First')
    store.add(player, 'Second')

    local result = store.remove(player, 1)

    assert.is_true(result.deleted)
    assert.same({ { id = 2, title = 'Second' } }, result.notes)
  end)

  it('does not delete the note of another player', function()
    store.add(player, 'Private')

    local result = store.remove(other_player, 1)

    assert.is_false(result.deleted)
    assert.same({}, result.notes)
    assert.equal(1, #store.list(player).notes)
  end)

  it('reports a note that does not exist, whatever the id looks like', function()
    store.add(player, 'First')

    assert.is_false(store.remove(player, 99).deleted)
    assert.is_false(store.remove(player, '1').deleted)
    assert.is_false(store.remove(player, nil).deleted)
    assert.is_false(store.remove(player, 1.5).deleted)
    assert.equal(1, #store.list(player).notes)
  end)

  it('forgets everything about a player who left', function()
    store.add(player, 'First')
    store.purge(player)

    assert.same({}, store.list(player).notes)
    assert.equal(1, store.add(player, 'Fresh').notes[1].id)
  end)

  it('returns copies: changing a result does not change the store', function()
    local result = store.add(player, 'First')
    result.notes[1].title = 'Changed'
    table.insert(result.notes, { id = 9, title = 'Intruder' })

    assert.same({ { id = 1, title = 'First' } }, store.list(player).notes)
  end)
end)
