-- Minimal fake of the FiveM Lua runtime: a manual FIFO scheduler, promises,
-- a manual clock and network events. Nothing runs until the test calls
-- world.run_threads() or world.advance_clock(); no real time passes.
local fivem_fake = {}

local standard_names = {
  'assert', 'error', 'ipairs', 'math', 'next', 'pairs', 'pcall', 'select', 'string', 'table',
  'tonumber', 'tostring', 'type', 'utf8', 'coroutine', 'setmetatable', 'getmetatable',
  'rawget', 'rawset', 'rawequal', 'unpack',
}

local function copy_standard_library(environment)
  for _, name in ipairs(standard_names) do environment[name] = _G[name] end
end

local function new_promise()
  local promise = { resolved = false }
  function promise:resolve(value)
    if self.resolved then return end
    self.resolved = true
    self.value = value
  end
  return promise
end

local function key_set(table_to_scan)
  local keys = {}
  for key in pairs(table_to_scan) do keys[key] = true end
  return keys
end

local function keys_added(before, table_after)
  local added = {}
  for key in pairs(table_after) do
    if not before[key] then added[#added + 1] = key end
  end
  table.sort(added)
  return added
end

local function resume_or_raise(thread)
  local succeeded, yielded = coroutine.resume(thread.coroutine)
  if not succeeded then error(debug.traceback(thread.coroutine, yielded), 0) end
  thread.waiting_on = yielded
end

local function thread_is_runnable(thread)
  return not thread.waiting_on or thread.waiting_on.resolved
end

-- Resumes every runnable thread in creation order, again and again, until
-- every thread is finished or waiting for a promise nobody has resolved.
local function run_threads(threads)
  local progressed = true
  while progressed do
    progressed = false
    local index = 1
    while index <= #threads do
      local thread = threads[index]
      if coroutine.status(thread.coroutine) == 'dead' then
        table.remove(threads, index)
      elseif thread_is_runnable(thread) then
        thread.waiting_on = nil
        resume_or_raise(thread)
        progressed = true
        index = index + 1
      else
        index = index + 1
      end
    end
  end
end

local function install_scheduler(world, environment)
  local threads = {}

  function world.CreateThread(body)
    threads[#threads + 1] = { coroutine = coroutine.create(body) }
  end

  function world.run_threads() run_threads(threads) end

  function world.pending_thread_count() return #threads end

  environment.CreateThread = world.CreateThread
  environment.promise = { new = new_promise }
  environment.Citizen = {
    Await = function(promise)
      if not coroutine.isyieldable() then error('Citizen.Await must run inside a thread', 2) end
      while not promise.resolved do coroutine.yield(promise) end
      return promise.value
    end,
  }
end

local function install_clock(world, environment)
  local timers = {}
  world.now_ms = 0

  environment.Citizen.SetTimeout = function(delay_ms, callback)
    timers[#timers + 1] = { due_ms = world.now_ms + delay_ms, callback = callback }
  end

  local function start_due_timers()
    local remaining = {}
    for _, timer in ipairs(timers) do
      if timer.due_ms <= world.now_ms then
        world.CreateThread(timer.callback)
      else
        remaining[#remaining + 1] = timer
      end
    end
    timers = remaining
  end

  function world.advance_clock(milliseconds)
    world.now_ms = world.now_ms + milliseconds
    start_due_timers()
    world.run_threads()
  end
end

local function install_network(world, environment)
  local handlers_by_event = {}
  local net_events = {}
  world.sent_to_server = {}
  world.sent_to_client = {}
  rawset(environment, 'source', 0)

  local function add_handler(name, handler)
    handlers_by_event[name] = handlers_by_event[name] or {}
    table.insert(handlers_by_event[name], handler)
  end

  environment.RegisterNetEvent = function(name, handler)
    net_events[name] = true
    if handler then add_handler(name, handler) end
  end
  environment.AddEventHandler = add_handler
  environment.TriggerServerEvent = function(name, ...)
    world.sent_to_server[#world.sent_to_server + 1] = { name = name, arguments = table.pack(...) }
  end
  environment.TriggerClientEvent = function(name, target, ...)
    world.sent_to_client[#world.sent_to_client + 1] = { name = name, target = target, arguments = table.pack(...) }
  end

  local function call_handlers(name, ...)
    for _, handler in ipairs(handlers_by_event[name] or {}) do handler(...) end
  end

  -- A local event (playerDropped and the like): no net registration needed.
  function world.trigger_local_event(player_source, name, ...)
    rawset(environment, 'source', player_source)
    call_handlers(name, ...)
    rawset(environment, 'source', 0)
  end

  -- An event coming over the network: refused unless the script registered it
  -- with RegisterNetEvent, as FiveM does.
  function world.receive_network_event(player_source, name, ...)
    if not net_events[name] then error('network event not registered: ' .. name, 2) end
    world.trigger_local_event(player_source, name, ...)
  end
end

-- The manifest is read with stub functions so the tests load exactly the
-- files, in exactly the order, that FiveM would load.
function fivem_fake.read_manifest(manifest_path)
  local manifest = { shared = {}, client = {}, server = {}, dependencies = {}, fields = {} }

  local function append_all(target, files)
    if type(files) == 'string' then files = { files } end
    for _, file in ipairs(files) do target[#target + 1] = file end
  end
  local function record_field(name)
    return function(value) manifest.fields[name] = value end
  end

  local environment = {
    fx_version = record_field('fx_version'),
    game = record_field('game'),
    lua54 = record_field('lua54'),
    name = record_field('name'),
    description = record_field('description'),
    version = record_field('version'),
    repository = record_field('repository'),
    license = record_field('license'),
    dependency = function(name) table.insert(manifest.dependencies, name) end,
    shared_script = function(files) append_all(manifest.shared, files) end,
    client_scripts = function(files) append_all(manifest.client, files) end,
    server_scripts = function(files) append_all(manifest.server, files) end,
  }
  local chunk = assert(loadfile(manifest_path, 't', environment))
  chunk()
  return manifest
end

local manifest_path = 'omk_example_lua/fxmanifest.lua'
local resource_directory = 'omk_example_lua/'
local sdk_script_prefix = '@'

-- A fresh world with a global environment table: the example files are loaded
-- into it, never into the real _G, so what a file defines can be measured.
function fivem_fake.new_world()
  local world = { environment = {} }
  copy_standard_library(world.environment)
  install_scheduler(world, world.environment)
  install_clock(world, world.environment)
  install_network(world, world.environment)

  -- Returns the global names the file added to the environment.
  function world.load_file(relative_path)
    local before = key_set(world.environment)
    local chunk = assert(loadfile(relative_path, 't', world.environment))
    chunk()
    return keys_added(before, world.environment)
  end

  -- Loads shared then side scripts, in manifest order. Files that come from
  -- another resource ('@omk_ui/lib/client.lua') are replaced by the fake
  -- OmkUi the test installed. Returns the globals each file added, by file.
  function world.load_resource(side)
    local manifest = fivem_fake.read_manifest(manifest_path)
    local added_by_file = {}
    for _, group in ipairs({ manifest.shared, manifest[side] }) do
      for _, file in ipairs(group) do
        if file:sub(1, #sdk_script_prefix) ~= sdk_script_prefix then
          added_by_file[file] = world.load_file(resource_directory .. file)
        end
      end
    end
    return added_by_file
  end

  -- After loading: any later read of an unknown global or write of a new one
  -- is an error, so a typo or a leaked global fails the test that runs it.
  function world.forbid_new_globals()
    setmetatable(world.environment, {
      __index = function(_, name) error('read of unknown global ' .. tostring(name), 2) end,
      __newindex = function(_, name) error('write of global ' .. tostring(name), 2) end,
    })
  end

  return world
end

return fivem_fake
