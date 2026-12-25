local M = {}
local prepared, completed, failure, refusal, classified
local skipped = {}
local specs = require('straps_suite.config')
local suppressed = false

local function first_line(err)
  return (vim.trim(tostring(err)):match('^[^\n]*'):gsub('[%s:]+$', ''))
end

local function refuse_runs(opts, err)
  refusal = refusal or tostring(err)
  if classified or vim.tbl_get(type(opts) == 'table' and opts or {}, 'extensions', 'classifier') == false then return end
  local found, registry = pcall(require, 'straps.registry')
  if not found then return end
  local stopped, why = pcall(registry.define, { name = 'hook.on_run_start.straps_suite', kind = 'hook',
    doc = 'Stop every run, because straps-suite setup failed before the classifier was installed.',
    source = 'return function(ctx) return require("straps_suite").stop_run(ctx) end',
  }, { scope = 'global' })
  if not stopped then return 'straps-suite could not stop runs without the classifier: ' .. tostring(why) end
end

local function fatal(opts, step)
  local ok, result = pcall(step)
  if ok then return result end
  if completed then error(result, 0) end
  local unprotected = refuse_runs(opts, result)
  error(unprotected and tostring(result) .. '\n' .. unprotected or result, 0)
end

local function configuration(opts)
  local cfg = specs.resolve(opts)
  assert(not prepared or vim.deep_equal(prepared, cfg), 'straps-suite: configuration changed; restart Neovim')
  assert(not failure, 'straps-suite: previous setup failed; restart Neovim: ' .. tostring(failure))
  return cfg
end

local function prepare(opts)
  local cfg = configuration(opts)
  if prepared then return M end
  assert(not vim.g.loaded_straps_chartifier and not vim.g.loaded_straps_diagrams and not vim.g.loaded_straps_tables
    and not vim.g.loaded_straps_renamer,
    'straps-suite: prepare must run before chartifier, diagrams, tables and renamer plugin scripts; restart Neovim')
  vim.g.loaded_straps_chartifier = true
  vim.g.loaded_straps_diagrams = true
  vim.g.loaded_straps_tables = true
  vim.g.loaded_straps_renamer = true
  local org = package.loaded['straps-org']
  if cfg.extensions.org == false and not (org and org.is_ready and org.is_ready()) then vim.g.straps_org_disabled = true end
  suppressed = true
  prepared = cfg
  return M
end

function M.prepare(opts)
  return fatal(opts, function() return prepare(opts) end)
end

local function load(module)
  local ok, result = pcall(require, module)
  if not ok then error(result, 0) end
  return result
end

local function load_extension(name, module)
  local extension = load(module)
  assert(type(extension) == 'table' and type(extension.setup) == 'function', 'straps-suite: missing setup in ' .. module)
  if name == 'buff' then
    local api = load('buff.api')
    assert(type(api.version) == 'function' and api.version() == 1 and type(api.client) == 'function',
      'straps-suite: Buff API v1 is required')
    load('buff')
  end
  return extension
end

local function preflight(cfg)
  local registry = require('straps.registry')
  assert(registry.trusted_setup_allowed(), 'straps-suite: setup must precede sessions and guard freezing')
  local loaded = { core = require('straps') }
  skipped = {}
  for _, item in ipairs(specs.modules) do
    local name = item[1]
    if cfg.extensions[name] ~= false then
      local ok, extension = pcall(load_extension, name, item[2])
      if ok then
        loaded[name] = extension
      else
        if name == 'classifier' then error(extension, 0) end
        skipped[name] = first_line(extension)
      end
    end
  end
  if cfg.core.context_management.enabled then
    assert(type(require('straps.context_management').account) == 'function', 'straps-suite: core lacks context management')
  end
  return loaded
end

local function try_extension(name, step)
  local registry = require('straps.registry')
  local guards, present = registry.guard_entries(), {}
  for _, entry in ipairs(registry.names()) do present[entry] = true end
  local ok, err = pcall(step)
  if ok then return end
  assert(vim.deep_equal(registry.guard_entries(), guards),
    ('straps-suite: %s changed the tool-call guards before its setup failed: %s'):format(name, tostring(err)))
  for _, entry in ipairs(registry.names()) do
    if not present[entry] then registry.remove(entry, { scope = 'global' }) end
  end
  skipped[name] = first_line(err)
end

local function set_up_org(org, opts)
  assert(type(org.ensure) == 'function', 'update straps-org')
  local ready, line = org.ensure(opts)
  if not ready then error(line, 0) end
  if line then vim.notify('straps-suite: ' .. line, vim.log.levels.WARN) end
end

local function missing_org(cfg)
  if skipped.org then return 'it requires org, which was not set up' end
  if cfg.extensions.org then return nil end
  local found, org = pcall(require, 'straps-org')
  if found and org.is_ready and org.is_ready() then return nil end
  return 'it requires org, and extensions.org is false'
end

local function setup_extensions(cfg, loaded)
  if loaded.buff then
    try_extension('buff', function() require('buff').setup(vim.deepcopy(cfg.browser)) end)
  end
  for _, item in ipairs(specs.modules) do
    local name = item[1]
    if name == 'eyecandy' and loaded.eyecandy and skipped.render then
      skipped.eyecandy = 'it requires render, which was not set up'
    end
    if name == 'exoskeleton' and loaded.exoskeleton then skipped.exoskeleton = missing_org(cfg) end
    if loaded[name] and not skipped[name] then
      local function run()
        local opts = vim.deepcopy(cfg.extensions[name])
        if name == 'org' then set_up_org(loaded.org, opts) else loaded[name].setup(opts) end
      end
      if name == 'classifier' then
        run()
        assert(loaded[name].installed, 'straps-suite: classifier installation failed: ' .. tostring(loaded[name].install_error))
        classified = true
      else
        try_extension(name, run)
      end
    end
  end
end

local function notify_skipped()
  local lines = {}
  for _, item in ipairs(specs.modules) do
    local reason = skipped[item[1]]
    if reason then
      lines[#lines + 1] = ('straps-suite: %s was not set up: %s. Fix it or set extensions.%s = false, then restart Neovim.')
        :format(item[1], reason, item[1])
    end
  end
  if #lines > 0 then vim.notify(table.concat(lines, '\n'), vim.log.levels.ERROR) end
end

function M.setup(opts)
  return fatal(opts, function()
    local cfg = configuration(opts)
    if completed then return M end
    local loaded = preflight(cfg)
    if not prepared then prepare(opts) end
    local ok, err = pcall(function()
      loaded.core.setup(vim.deepcopy(cfg.core))
      setup_extensions(cfg, loaded)
      require('straps_suite.keymaps').setup(cfg.keymaps)
      if cfg.attention then require('straps_suite.attention').setup() end
    end)
    if not ok then failure = tostring(err); error(err, 0) end
    if refusal then require('straps.registry').remove('hook.on_run_start.straps_suite', { scope = 'global' }) end
    completed, refusal = true, nil
    notify_skipped()
    return M
  end)
end

function M.stop_run(ctx)
  require('straps.loop').stop(ctx.bufnr)
  vim.notify('straps-suite: run stopped because setup failed before the classifier was installed: ' .. first_line(refusal)
    .. '. Fix it or set extensions.classifier = false, then restart Neovim.', vim.log.levels.ERROR)
end

function M.status()
  return { prepared = prepared ~= nil, configured = completed == true, failure = failure or refusal, skipped = vim.deepcopy(skipped),
    configuration = prepared and vim.deepcopy(prepared) or nil, suppressed = suppressed }
end

return M
