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
    assert.same({}, store.list(player))
  end)

  it('accepts a title and returns the player notes with an id', function()
    local result = store.add(player, 'Buy bread')

    assert.equal(outcomes.Accepted, result.outcome)
    assert.is_nil(result.fieldErrors)
    assert.same({ { id = 1, title = 'Buy bread' } }, result.notes)
    assert.same({ { id = 1, title = 'Buy bread' } }, store.list(player))
  end)

  it('gives increasing ids that are never reused after a deletion', function()
    store.add(player, 'First')
    store.add(player, 'Second')
    store.delete(player, 2)
    local result = store.add(player, 'Third')

    assert.same({ 1, 3 }, { result.notes[1].id, result.notes[2].id })
  end)

  it('refuses a duplicate title with a field error', function()
    store.add(player, 'Buy bread')
    local result = store.add(player, 'Buy bread')

    assert.equal(outcomes.Rejected, result.outcome)
    assert.is_string(result.fieldErrors.title)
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
    assert.is_string(result.fieldErrors.title)
    assert.same({}, result.notes)
  end)

  it('refuses a title that is too long', function()
    local result = store.add(player, string.rep('a', limits.title_max + 1))

    assert.equal(outcomes.Rejected, result.outcome)
  end)

  it('accepts titles of exactly the minimum and the maximum length', function()
    assert.equal(outcomes.Accepted, store.add(player, string.rep('a', limits.title_min)).outcome)
    assert.equal(outcomes.Accepted, store.add(player, string.rep('b', limits.title_max)).outcome)
  end)

  it('counts characters with utf8.len, not bytes', function()
    local accented_maximum = string.rep('é', limits.title_max)
    assert.is_true(#accented_maximum > limits.title_max)

    assert.equal(outcomes.Accepted, store.add(player, accented_maximum).outcome)
    assert.equal(outcomes.Rejected, store.add(player, accented_maximum .. 'é').outcome)
    assert.equal(outcomes.Accepted, store.add(player, "Réunion d'été").outcome)
  end)

  it('refuses a title that is not text or not valid UTF-8', function()
    assert.equal(outcomes.Rejected, store.add(player, nil).outcome)
    assert.equal(outcomes.Rejected, store.add(player, 42).outcome)
    assert.equal(outcomes.Rejected, store.add(player, {}).outcome)
    assert.equal(outcomes.Rejected, store.add(player, 'bad \255\254 bytes').outcome)
  end)

  it('refuses the note after the limit and keeps the first fifty', function()
    add_notes(player, limits.notes_per_player)

    local result = store.add(player, 'One too many')

    assert.equal(outcomes.Rejected, result.outcome)
    assert.is_string(result.fieldErrors.title)
    assert.equal(limits.notes_per_player, #result.notes)
    assert.equal(limits.notes_per_player, #store.list(player))
  end)

  it('counts the limit per player', function()
    add_notes(player, limits.notes_per_player)

    assert.equal(outcomes.Accepted, store.add(other_player, 'Mine').outcome)
  end)

  it('deletes a note of the player and returns the remaining notes', function()
    store.add(player, 'First')
    store.add(player, 'Second')

    local result = store.delete(player, 1)

    assert.is_true(result.deleted)
    assert.same({ { id = 2, title = 'Second' } }, result.notes)
  end)

  it('does not delete the note of another player', function()
    store.add(player, 'Private')

    local result = store.delete(other_player, 1)

    assert.is_false(result.deleted)
    assert.same({}, result.notes)
    assert.equal(1, #store.list(player))
  end)

  it('reports a note that does not exist, whatever the id looks like', function()
    store.add(player, 'First')

    assert.is_false(store.delete(player, 99).deleted)
    assert.is_false(store.delete(player, '1').deleted)
    assert.is_false(store.delete(player, nil).deleted)
    assert.is_false(store.delete(player, 1.5).deleted)
    assert.equal(1, #store.list(player))
  end)

  it('forgets everything about a player who left', function()
    store.add(player, 'First')
    store.forget(player)

    assert.same({}, store.list(player))
    assert.equal(1, store.add(player, 'Fresh').notes[1].id)
  end)

  it('returns copies: changing a result does not change the store', function()
    local result = store.add(player, 'First')
    result.notes[1].title = 'Changed'
    table.insert(result.notes, { id = 9, title = 'Intruder' })

    assert.same({ { id = 1, title = 'First' } }, store.list(player))
  end)
end)
