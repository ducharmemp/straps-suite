local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h')
vim.opt.runtimepath:prepend(root)
if vim.env.STRAPS_SUITE_UNIT_CHILD ~= '1' then
  local function run(inversion)
    local result = vim.system({ vim.v.progpath, '--headless', '-u', 'NONE', '-l', root .. '/tests/run.lua' }, {
      text = true, env = { STRAPS_SUITE_UNIT_CHILD = '1', STRAPS_SUITE_NEGATE = inversion and tostring(inversion) or '' },
    }):wait(60000)
    return result.code, (result.stdout or '') .. (result.stderr or '')
  end
  local code, output = run()
  assert(code == 0, output)
  local total = assert(tonumber(output:match('straps%-suite unit assertions: (%d+)')), output)
  local counterfactuals = {}
  for index in output:gmatch('UNIT_COUNTERFACTUAL_ASSERTION=(%d+)') do counterfactuals[#counterfactuals + 1] = tonumber(index) end
  for _, index in ipairs(counterfactuals) do
    code, output = run(index)
    assert(code ~= 0 and output:find('unit assertion ' .. index .. ':', 1, true),
      ('unit counterfactual %d did not fail at its assertion: %s'):format(index, output))
  end
  print(('straps-suite unit: %d assertions; %d extension assertion counterfactuals passed'):format(total, #counterfactuals))
  return
end
local checks = 0
local function check(value, message)
  checks = checks + 1
  if message:find('related', 1, true) or message:find('recipes', 1, true) or message:find('management', 1, true)
    or message:find('brief', 1, true)
    or message:find('precedent', 1, true) or message:find('everything', 1, true)
    or message:find('tables', 1, true) or message:find('EyeCandy', 1, true) or message:find('messenger', 1, true)
    or message:find('skipped', 1, true) or message:find('stops runs', 1, true)
    or message:find('title', 1, true) or message:find('judge', 1, true) or message:find('review', 1, true)
    or message:find('models', 1, true) or message:find('automatic rename', 1, true) then
    print('UNIT_COUNTERFACTUAL_ASSERTION=' .. checks)
  end
  if tonumber(vim.env.STRAPS_SUITE_NEGATE) == checks then value = not value end
  assert(value, ('unit assertion %d: %s'):format(checks, message))
end
local function rejects(fn, text)
  local ok, err = pcall(fn)
  check(not ok and tostring(err):find(text, 1, true) ~= nil, 'expected refusal: ' .. text)
end
local config = require('straps_suite.config')
local cfg = config.resolve()
check(cfg.core.max_spawn_depth == 4, 'spawn depth')
check(cfg.core.context_management.enabled == false, 'context disabled by default')
check(cfg.core.context_management.mode == 'mechanical', 'mechanical mode')
check(cfg.core.context_management.trigger == 0.85, 'trigger')
check(cfg.core.context_management.target == 0.7, 'target')
check(cfg.core.context_management.reserve_tokens == 4096, 'retrieval reserve')
check(cfg.core.auto_compact_tokens == nil and cfg.core.auto_compact_bytes == nil, 'legacy thresholds unset')
check(cfg.extensions.renamer.auto.enabled == true, 'automatic rename enabled by default')
local manual = config.resolve({ extensions = { renamer = { auto = { enabled = false } } } })
check(manual.extensions.renamer.auto.enabled == false, 'automatic rename opt-out is preserved')
check(cfg.extensions.messenger.session_sync == true, 'messenger session sync enabled')
local legacy = config.resolve({ extensions = { messenger = { agent_messages = true, agent_drafts = true } } })
for _, key in ipairs({ 'agent_messages', 'agent_drafts' }) do
  check(cfg.extensions.messenger[key] == nil, 'messenger defaults omit ' .. key)
  check(legacy.extensions.messenger[key] == nil, 'messenger ignores ' .. key .. ' = true')
end
check(cfg.extensions.messenger.inbound_sessions == true, 'messenger phone sessions enabled')
check(vim.deep_equal(cfg.extensions.tables, {}), 'tables enabled with upstream defaults')
check(vim.deep_equal(cfg.extensions.eyecandy, { critter = true }), 'EyeCandy enabled with the critter')
check(config.resolve({ extensions = { eyecandy = { critter = false } } }).extensions.eyecandy.critter == false, 'critter opt-out is preserved')
check(config.resolve({ extensions = { render = false } }).extensions.eyecandy == false, 'EyeCandy defaults off without render')
check(config.resolve({ extensions = { eyecandy = false } }).extensions.eyecandy == false, 'EyeCandy accepts an explicit opt-out')
rejects(function() config.resolve({ extensions = { render = false, eyecandy = {} } }) end, 'EyeCandy requires render')
check(vim.deep_equal(cfg.extensions.everything, {}), 'everything enabled with upstream defaults')
check(config.resolve({ extensions = { everything = false } }).extensions.everything == false, 'everything opt-out is preserved')
check(vim.deep_equal(cfg.extensions.precedent, { model = 'session' }), 'precedent enabled with the session model')
check(config.resolve({ extensions = { precedent = false } }).extensions.precedent == false, 'precedent opt-out is preserved')
check(vim.deep_equal(cfg.extensions.brief, { models = { openai = 'gpt-6-luna', anthropic = 'claude-sonnet-5-6',
  llamacpp = 'session' } }), 'brief follows the session provider with suite model defaults')
local selection = config.resolve({ extensions = { brief = { models = { openai = 'custom' } } } }).extensions.brief.models
check(selection.openai == 'custom' and selection.anthropic == 'claude-sonnet-5-6', 'brief preserves other provider defaults')
check(vim.deep_equal(cfg.extensions.recipes, {}), 'recipes enabled with upstream defaults')
check(config.resolve({ extensions = { recipes = false } }).extensions.recipes == false, 'recipes opt-out is preserved')
check(config.resolve({ extensions = { management = false } }).extensions.management == false, 'management opt-out')
local automatic = config.resolve({ extensions = { management = { auto_check = true } } })
check(automatic.extensions.management.auto_check == true, 'management automatic checks require opt-in')
local dir = vim.fn.stdpath('data') .. '/straps-related/'
check(vim.deep_equal(cfg.extensions.related.semantic, { helper = dir .. 'straps-semantic', model = dir .. 'model.onnx',
  tokenizer = dir .. 'tokenizer.json' }), 'related semantic search defaults')
check(vim.deep_equal(config.resolve({ extensions = { related = { semantic = false } } }).extensions.related, {}), 'related history alone')
check(config.resolve({ extensions = { related = { limit = 1 } } }).extensions.related.limit == 1, 'related limit override')
check(cfg.extensions.classifier.cutoffs == nil, 'no personal hazard bypass')
check(vim.deep_equal(cfg.extensions.classifier.best_effort, { enabled = true, acknowledge_risk = true,
  disclosure_approved = true, auto = true }), 'auto classifier settings')
local ext = cfg.extensions
check(vim.deep_equal(ext.classifier.models, { typesafe = 'jev-latest', openai = 'gpt-6-luna', anthropic = 'claude-sonnet-5-6' }),
  'suite supplies all classifier models')
check(ext.renamer.openai_model == 'gpt-6-luna' and ext.renamer.anthropic_model == 'claude-sonnet-5-6', 'title models')
check(ext.renamer.codex_model == 'session' and ext.renamer.llamacpp_model == 'session', 'session titles on Codex and llama.cpp')
check(ext.precedent.model == 'session', 'precedent follows the session')
check(vim.deep_equal(ext.exoskeleton.assessment, { openai = { model = 'gpt-6.1-sol', effort = 'low' },
  anthropic = { model = 'claude-sonnet-5-6' }, llamacpp = { model = 'session' } }), 'review defaults')
local custom = config.resolve({ extensions = { renamer = { openai_model = 'titles' }, classifier = { models = { openai = 'judge' } },
  brief = { provider = 'anthropic', model = 'selection' },
  exoskeleton = { assessment = { openai = { model = 'review' } } }, precedent = { model = 'examples' } } }).extensions
check(custom.renamer.openai_model == 'titles' and custom.renamer.codex_model == 'session', 'title override preserves other routes')
check(custom.classifier.models.openai == 'judge' and custom.classifier.models.typesafe == 'jev-latest', 'judge override preserves TypeSafe')
check(custom.exoskeleton.assessment.openai.model == 'review' and custom.exoskeleton.assessment.openai.effort == 'low', 'review effort persists')
check(custom.precedent.model == 'examples', 'precedent model override')
check(custom.brief.provider == 'anthropic' and custom.brief.model == 'selection', 'brief provider and model override')
local strict = config.resolve({ extensions = { classifier = { best_effort = false } } })
check(strict.extensions.classifier.best_effort == false, 'strict classifier on request')
local narrowed = config.resolve({ extensions = { classifier = { best_effort = { operator_scope = 'Never touch prod.' } } } })
check(narrowed.extensions.classifier.best_effort.auto == true, 'restrictions keep auto')
check(narrowed.extensions.classifier.best_effort.operator_scope == 'Never touch prod.', 'restrictions merge')
local trusted = config.resolve({ extensions = { classifier = { best_effort = { environment = { 'Source control: git.example.com/team' } } } } })
check(trusted.extensions.classifier.best_effort.auto == true, 'environment keeps auto')
check(vim.deep_equal(trusted.extensions.classifier.best_effort.environment, { 'Source control: git.example.com/team' }), 'environment merges')
local override = config.resolve({ core = { context_management = { enabled = true } }, extensions = { renamer = false } })
check(override.core.context_management.enabled == true, 'enable context')
check(override.core.context_management.mode == 'mechanical', 'enabling context keeps mechanical mode')
check(override.extensions.renamer == false, 'disable extension')
rejects(function() config.resolve({ wrong = true }) end, 'unknown option')
rejects(function() config.resolve({ extensions = { wrong = {} } }) end, 'unknown extension')
rejects(function() config.resolve({ extensions = { kagi = true } }) end, 'must be false or a table')
rejects(function() config.resolve({ keymaps = '' }) end, 'nonempty prefix')
rejects(function() config.resolve({ attention = 'yes' }) end, 'must be boolean')
rejects(function() config.resolve({ extensions = { buff = false }, browser = { headless = true } }) end, 'require the Buff extension')
rejects(function() config.resolve(false) end, 'must be a table')

local calls, frozen, install_failure, setup_error, partial = {}, false, false, false, nil
local entries, guards = {}, {}
package.loaded['straps.registry'] = {
  trusted_setup_allowed = function() return not frozen end,
  names = function() return vim.tbl_keys(entries) end,
  guard_entries = function() return vim.deepcopy(guards) end,
  define = function(spec) entries[spec.name] = spec end,
  remove = function(name) entries[name] = nil end,
}
package.loaded.straps = { setup = function(opts) calls[#calls + 1] = 'core'; package.loaded.straps.config = opts end }
package.loaded['straps.context_management'] = { account = function() end }
package.loaded['buff.api'] = { version = function() return 1 end, client = function() error('must not start') end }
package.loaded.buff = { setup = function(opts) calls[#calls + 1] = 'browser'; package.loaded.buff.received = opts end }
for _, item in ipairs(config.modules) do
  local name = item[1]
  package.loaded[item[2]] = { installed = true, setup = function(opts)
    calls[#calls + 1] = name
    if setup_error then error('setup exploded') end
    if partial and partial.name == name then
      entries['tool.partial'] = { name = 'tool.partial' }
      if partial.guard then guards[#guards + 1] = { name = 'hook.guard.partial' } end
      error('stopped halfway\ntraceback line')
    end
    if name == 'renamer' then package.loaded.straps_renamer.received = opts end
    if name == 'management' then package.loaded.straps_management.received = opts end
    if name == 'everything' then package.loaded.straps_everything.received = opts end
    if name == 'precedent' then package.loaded.straps_precedent.received = opts end
    if name == 'brief' then package.loaded.straps_brief.received = opts end
    if name == 'recipes' then package.loaded.straps_recipes.received = opts end
    if name == 'related' then package.loaded.straps_related.received = opts end
    if name == 'tables' or name == 'eyecandy' then package.loaded[item[2]].received = opts end
    if name == 'classifier' and install_failure then package.loaded.straps_classifier.installed = false end
  end }
end
local org = package.loaded['straps-org']
local org_ready, org_reason, org_opts = true, nil, nil
org.setup = function() error('the suite must call ensure') end
org.ensure = function(opts)
  calls[#calls + 1], org_opts = 'org', opts
  return org_ready or nil, org_reason
end
org.is_ready = function() return false end
local messenger_status = 'running'
package.loaded.straps_messenger.status = function() return messenger_status end
local function fresh()
  package.loaded.straps_suite = nil
  vim.g.loaded_straps_chartifier = nil
  vim.g.loaded_straps_diagrams = nil
  vim.g.loaded_straps_tables = nil
  vim.g.loaded_straps_renamer = nil
  return require('straps_suite')
end
local opts = { browser = { headless = true }, keymaps = false, attention = false }
local suite = fresh()
suite.prepare(opts)
check(vim.g.loaded_straps_chartifier == true and vim.g.loaded_straps_diagrams == true and vim.g.loaded_straps_renamer == true,
  'automatic plugin scripts suppressed')
check(vim.g.loaded_straps_tables == true, 'prepare suppresses tables automatic setup')
rejects(function() suite.setup({ attention = false }) end, 'configuration changed')
suite.setup(opts)
check(calls[1] == 'core' and calls[2] == 'browser', 'core/browser setup order')
check(vim.deep_equal(suite.status().skipped, {}), 'no extension skipped by default')
check(package.loaded.buff.received.headless == true, 'browser opts')
check(package.loaded.straps_renamer.received.auto.enabled == true, 'rename opts reach module')
check(calls[#calls] == 'classifier', 'classifier after extensions')
check(vim.deep_equal(package.loaded.straps_tables.received, {}), 'tables upstream defaults reach module')
check(vim.tbl_contains(calls, 'eyecandy'), 'EyeCandy setup runs by default')
check(package.loaded.straps_management.received.auto_check == false, 'management defaults to manual checks')
check(calls[#calls - 5] == 'everything', 'everything immediately before precedent')
check(vim.deep_equal(package.loaded.straps_everything.received, {}), 'everything upstream defaults reach module')
check(calls[#calls - 4] == 'precedent', 'precedent immediately before brief')
check(vim.deep_equal(package.loaded.straps_precedent.received, { model = 'session' }), 'precedent model setting reaches module')
check(calls[#calls - 3] == 'brief', 'brief immediately before recipes')
check(vim.deep_equal(package.loaded.straps_brief.received, cfg.extensions.brief), 'brief defaults reach module')
check(calls[#calls - 2] == 'recipes', 'recipes immediately before related and classifier')
check(vim.deep_equal(package.loaded.straps_recipes.received, {}), 'recipes upstream defaults reach module')
check(calls[#calls - 1] == 'related', 'related immediately before classifier')
check(vim.deep_equal(package.loaded.straps_related.received, cfg.extensions.related), 'semantic settings reach related')
check(package.loaded.straps.config.context_management.enabled == false, 'context passed to core')
local count = #calls
suite.setup(opts)
check(#calls == count, 'repeat setup does not call dependencies')
local status = suite.status()
status.configuration.core.max_spawn_depth = 99
check(suite.status().configuration.core.max_spawn_depth == 4, 'status configuration isolated')
check(status.configured == true, 'completed state')
suite = fresh()
vim.g.loaded_straps_renamer = true
rejects(function() suite.prepare(opts) end, 'before chartifier, diagrams, tables and renamer')
check(not vim.g.loaded_straps_chartifier and not vim.g.loaded_straps_diagrams, 'late prepare makes no partial suppression')
suite = fresh()
vim.g.loaded_straps_diagrams = true
rejects(function() suite.prepare(opts) end, 'before chartifier, diagrams, tables and renamer')
check(not vim.g.loaded_straps_chartifier and not vim.g.loaded_straps_renamer, 'late diagrams prepare makes no partial suppression')
suite = fresh()
vim.g.loaded_straps_tables = true
rejects(function() suite.prepare(opts) end, 'before chartifier, diagrams, tables and renamer')
check(not vim.g.loaded_straps_chartifier and not vim.g.loaded_straps_diagrams and not vim.g.loaded_straps_renamer,
  'late tables prepare makes no partial suppression')
suite = fresh()
frozen = true
rejects(function() suite.setup(opts) end, 'precede sessions')
check(not suite.status().prepared, 'preflight failure precedes mutation')
frozen = false
local run_hook = 'hook.on_run_start.straps_suite'
check(entries[run_hook] ~= nil, 'preflight failure stops runs')
install_failure = true
rejects(function() suite.setup(opts) end, 'classifier installation failed')
check(entries[run_hook] ~= nil, 'classifier failure stops runs')
rejects(function() suite.setup(opts) end, 'previous setup failed')
check(suite.status().configured == false, 'failed setup incomplete')
install_failure = false
package.loaded.straps_classifier.installed = true
suite = fresh()
setup_error = true
rejects(function() suite.setup(opts) end, 'setup exploded')
check(suite.status().failure:find('setup exploded', 1, true) ~= nil, 'partial failure recorded')
setup_error = false

local notify, notices, stopped = vim.notify, {}, nil
vim.notify = function(message, level) notices[#notices + 1] = { message = message, level = level } end
package.loaded['straps.loop'] = { stop = function(bufnr) stopped = bufnr end }
local function restart()
  entries, guards, calls, notices, partial = { ['tool.core'] = { name = 'tool.core' } }, {}, {}, {}, nil
  return fresh()
end
local function without(module, step)
  local loaded = package.loaded[module]
  package.loaded[module] = nil
  package.preload[module] = function() error('absent ' .. module .. '\nsecond line', 0) end
  step()
  package.preload[module] = nil
  package.loaded[module] = loaded
end
suite = restart()
without('straps_kagi', function() suite.setup(opts) end)
check(suite.status().configured == true, 'suite configured with skipped kagi')
check(not vim.tbl_contains(calls, 'kagi') and vim.tbl_contains(calls, 'renamer') and calls[#calls] == 'classifier',
  'extensions after skipped kagi are set up')
check(vim.deep_equal(suite.status().skipped, { kagi = 'absent straps_kagi' }), 'status names skipped kagi with one error line')
suite.setup(opts)
check(#notices == 1 and notices[1].level == vim.log.levels.ERROR, 'one notice for skipped kagi')
check(notices[1].message == 'straps-suite: kagi was not set up: absent straps_kagi. Fix it or set extensions.kagi = false, then restart Neovim.',
  'notice for skipped kagi gives the reason and the option')
check(entries[run_hook] == nil, 'skipped kagi leaves runs enabled')
suite = restart()
without('straps-render', function() suite.setup(opts) end)
check(not vim.tbl_contains(calls, 'eyecandy'), 'eyecandy skipped without render')
check(suite.status().skipped.eyecandy == 'it requires render, which was not set up', 'status explains skipped eyecandy')
check(#notices == 1 and notices[1].message:find('eyecandy was not set up: it requires render', 1, true) ~= nil,
  'notice explains skipped eyecandy')
suite = restart()
suite.setup(vim.tbl_extend('force', opts, { extensions = { org = { prefix = 'z' } } }))
check(vim.deep_equal(org_opts, { prefix = 'z' }) and #notices == 0, 'org options reach ensure with nothing skipped')
check(vim.fn.index(calls, 'org') + 1 == vim.fn.index(calls, 'exoskeleton'), 'org before exoskeleton with nothing skipped')
suite = restart()
org_reason = 'too late'
suite.setup(opts)
check(#notices == 1 and notices[1].message == 'straps-suite: too late' and notices[1].level == vim.log.levels.WARN, 'org advice with nothing skipped')
suite = restart()
org_ready = false
suite.setup(opts)
org_ready, org_reason = true, nil
check(suite.status().skipped.org == 'too late' and suite.status().skipped.exoskeleton == 'it requires org, which was not set up', 'org refusal is the reason for skipped org')
check(not vim.tbl_contains(calls, 'exoskeleton') and calls[#calls] == 'classifier', 'exoskeleton skipped without org')
suite = restart()
local ensure = org.ensure
org.ensure = nil
suite.setup(opts)
org.ensure = ensure
check(suite.status().skipped.org:find('update straps%-org$') ~= nil, 'old org is skipped')
local without_org = vim.tbl_extend('force', opts, { extensions = { org = false } })
suite = restart()
suite.setup(without_org)
check(vim.deep_equal(suite.status().skipped, { exoskeleton = 'it requires org, and extensions.org is false' }) and not vim.tbl_contains(calls, 'org'),
  'exoskeleton skipped when org is off')
suite = restart()
org.is_ready = function() return true end
suite.setup(without_org)
org.is_ready = function() return false end
check(vim.deep_equal(suite.status().skipped, {}) and vim.tbl_contains(calls, 'exoskeleton'), 'nothing skipped when the user set org up')
suite = restart()
package.loaded['buff.api'].version = function() return 2 end
suite.setup(opts)
package.loaded['buff.api'].version = function() return 1 end
check(suite.status().skipped.buff:find('Buff API v1 is required$') ~= nil, 'incompatible Buff skipped')
check(not vim.tbl_contains(calls, 'browser') and not vim.tbl_contains(calls, 'buff'), 'skipped Buff leaves the browser unconfigured')
suite = restart()
local configure_browser = package.loaded.buff.setup
package.loaded.buff.setup = function() error('browser setup failed') end
local survived = pcall(suite.setup, opts)
package.loaded.buff.setup = configure_browser
check(survived and suite.status().configured, 'suite configured with skipped Buff after a browser setup error')
check(vim.tbl_count(suite.status().skipped) == 1 and suite.status().skipped.buff:find('browser setup failed$') ~= nil,
  'browser setup error is the reason for skipped Buff')
check(not vim.tbl_contains(calls, 'buff') and vim.tbl_contains(calls, 'kagi') and calls[#calls] == 'classifier',
  'extensions after skipped Buff are set up')
suite = restart()
package.loaded.straps_classifier.installed = true
local keymaps, installed_before = require('straps_suite.keymaps'), install_failure
local map = keymaps.setup
install_failure = false
keymaps.setup = function() error('keymaps failed') end
rejects(function() suite.setup(opts) end, 'keymaps failed')
keymaps.setup, install_failure = map, installed_before
check(calls[#calls] == 'classifier' and suite.status().failure:find('keymaps failed', 1, true) ~= nil,
  'keymap failure that stops runs in no session follows classifier setup')
check(entries[run_hook] == nil, 'failure after classifier setup stops runs in no session')
suite = restart()
partial = { name = 'related' }
suite.setup(opts)
check(suite.status().skipped.related:find('stopped halfway$') ~= nil, 'failing related skipped')
check(entries['tool.partial'] == nil, 'entries that skipped related registered are removed')
check(entries['tool.core'] ~= nil, 'entries registered before skipped related stay')
suite = restart()
partial = { name = 'related', guard = true }
rejects(function() suite.setup(opts) end, 'related changed the tool-call guards before its setup failed')
check(suite.status().configured == false and entries[run_hook] ~= nil, 'partly installed guard stops runs')
suite = restart()
without('straps_classifier', function() rejects(function() suite.setup(opts) end, 'absent straps_classifier') end)
check(#calls == 0, 'missing classifier stops runs before core setup')
check(entries[run_hook] ~= nil, 'missing classifier stops runs')
check(suite.status().failure:find('absent straps_classifier', 1, true) ~= nil, 'status reports the missing classifier that stops runs')
suite.stop_run({ bufnr = 7 })
check(stopped == 7, 'run hook stops runs in the starting session')
check(#notices == 1 and notices[1].message:find('before the classifier was installed: absent straps_classifier.'
  .. ' Fix it or set extensions.classifier = false, then restart Neovim.', 1, true) ~= nil, 'notice explains what stops runs')
local record = vim.notify
vim.notify = function() error('notify broke') end
pcall(suite.stop_run, { bufnr = 8 })
vim.notify = record
check(stopped == 8, 'run hook stops runs when the notice raises an error')
install_failure = false
package.loaded.straps_classifier.installed = true
suite.setup(opts)
check(suite.status().configured and suite.status().failure == nil and entries[run_hook] == nil, 'later success no longer stops runs')
rejects(function() suite.setup({ keymaps = '' }) end, 'nonempty prefix')
check(entries[run_hook] == nil, 'rejected options after success stops runs in no session')
suite = restart()
install_failure = true
rejects(function() suite.setup(opts) end, 'classifier installation failed')
rejects(function() suite.setup({ extensions = { classifier = false } }) end, 'configuration changed')
suite.stop_run({ bufnr = 9 })
check(entries[run_hook] ~= nil and notices[1].message:find('classifier installation failed', 1, true) ~= nil
  and not notices[1].message:find('configuration changed', 1, true), 'a later setup keeps the first cause that stops runs')
install_failure = false
package.loaded.straps_classifier.installed = true
suite = restart()
rejects(function() suite.prepare({ wrong = true }) end, 'unknown option')
check(entries[run_hook] ~= nil, 'invalid option stops runs')
suite = restart()
rejects(function() suite.setup({ wrong = true, extensions = { classifier = false } }) end, 'unknown option')
check(entries[run_hook] == nil, 'invalid option without the classifier stops runs in no session')
package.loaded['straps.loop'] = nil
vim.notify = notify
suite = fresh()
calls = {}
suite.setup(vim.tbl_extend('force', opts, { extensions = { everything = false, precedent = false, brief = false, recipes = false,
  tables = false, eyecandy = {} } }))
check(not vim.tbl_contains(calls, 'everything'), 'everything setup skipped with explicit opt-out')
check(not vim.tbl_contains(calls, 'precedent'), 'precedent setup skipped with explicit opt-out')
check(not vim.tbl_contains(calls, 'brief'), 'brief setup skipped with explicit opt-out')
check(not vim.tbl_contains(calls, 'tables'), 'tables setup skipped with explicit opt-out')
check(vim.g.loaded_straps_tables == true, 'tables opt-out suppresses plugin script')
check(vim.deep_equal(package.loaded.straps_eyecandy.received, { critter = true }), 'EyeCandy keeps the critter with empty options')
local render = vim.fn.index(calls, 'render')
check(render >= 0 and vim.fn.index(calls, 'eyecandy') > render, 'EyeCandy setup follows render')
check(not vim.tbl_contains(calls, 'recipes'), 'recipes setup skipped with explicit opt-out')
check(calls[#calls] == 'classifier', 'recipes opt-out keeps classifier setup')
suite = fresh()
local disabled = {}
for _, item in ipairs(config.modules) do disabled[item[1]] = false end
calls = {}
suite.setup({ extensions = disabled, keymaps = false, attention = false })
check(#calls == 1 and calls[1] == 'core', 'disabled extensions not configured')

vim.g.mapleader = ','
vim.keymap.set('n', ',tn', '<cmd>echo "existing"<CR>')
vim.keymap.set('n', ',tv', 'local-only', { buffer = 0 })
local session = vim.api.nvim_create_buf(true, false)
vim.bo[session].filetype = 'straps'
local wk
package.loaded['which-key'] = { add = function(value) wk = value end }
require('straps_suite.keymaps').setup('<leader>t')
check(vim.fn.maparg(',tn', 'n'):find('existing', 1, true) ~= nil, 'preserve global mapping')
check(vim.fn.maparg(',tv', 'n') == 'local-only', 'preserve current buffer mapping')
vim.api.nvim_buf_call(session, function()
  check(vim.fn.maparg(',tv', 'n') == '<Cmd>vertical Straps<CR>', 'local collision does not suppress global vsplit mapping')
end)
check(wk[1][1] == '<leader>t', 'which-key prefix')
vim.api.nvim_buf_call(session, function()
  check(vim.fn.maparg(',tx', 'n', false, true).buffer == 1, 'existing session receives local controls')
end)
local second = vim.api.nvim_create_buf(true, false)
vim.bo[second].filetype = 'straps'
vim.api.nvim_buf_call(second, function() check(vim.fn.maparg(',tc', 'n') == '<Cmd>StrapsContinue<CR>', 'new session controls') end)
check(vim.fn.maparg(',tx', 'n') == '', 'controls not global')
require('straps_suite.keymaps').setup(false)

local attention = require('straps_suite.attention')
attention.setup()
local function event(pattern, data) vim.api.nvim_exec_autocmds('User', { pattern = pattern, data = data }) end
vim.b[session].straps_session, vim.b[session].straps_status = true, 'running'
vim.b[second].straps_session, vim.b[second].straps_status, vim.b[second].straps_parent = true, 'running', session
check(attention.counts().running == 1, 'running excludes child')
check(attention.status() == '1 working', 'working string')
event('StrapsRunEnd', { bufnr = session, reason = 'error' })
check(attention.counts().finished == 1, 'hidden error counts as finished')
check(attention.counts().waiting == attention.counts().finished, 'waiting stays an alias of finished')
event('StrapsRunStart', { bufnr = session })
check(attention.counts().finished == 0, 'new run clears finished')
event('StrapsRunEnd', { bufnr = second, reason = 'ok' })
check(attention.counts().finished == 0, 'child completion ignored')
event('StrapsRunEnd', { bufnr = session, reason = 'cancelled' })
check(attention.counts().finished == 0, 'cancel does not count as finished')
vim.api.nvim_set_current_buf(session)
event('StrapsRunEnd', { bufnr = session, reason = 'ok' })
check(attention.counts().finished == 0, 'visible focused completion seen')
vim.api.nvim_exec_autocmds('FocusLost', {})
event('StrapsRunEnd', { bufnr = session, reason = 'error', cancelled = true })
check(attention.counts().finished == 0, 'cancelled backstop error does not count as finished')
event('StrapsRunEnd', { bufnr = session, reason = 'ok' })
check(attention.counts().finished == 1, 'unfocused completion counts as finished')
check(attention.status() == '1 working 1 finished', 'finished string')
vim.api.nvim_exec_autocmds('BufEnter', { buffer = session })
check(attention.counts().finished == 1, 'unfocused buffer enter retains finished')
vim.api.nvim_exec_autocmds('FocusGained', {})
check(attention.counts().finished == 0, 'focus sees visible completion')
vim.api.nvim_set_current_buf(1)
event('StrapsRunEnd', { bufnr = session, reason = 'ok' })
vim.api.nvim_buf_delete(session, { force = true })
check(attention.counts().finished == 0, 'wipe removes finished')
vim.b[second].straps_status = 'idle'
check(attention.status() == '', 'idle status empty')
local reports = {}
vim.health = {}
for _, severity in ipairs({ 'start', 'ok', 'warn', 'error', 'info' }) do
  vim.health[severity] = function(message) reports[#reports + 1] = severity .. ':' .. message end
end
package.loaded['straps_classifier.health'] = { check = function() reports[#reports + 1] = 'classifier checked' end }
require('straps_suite.health').check()
check(table.concat(reports, '\n'):find('New context management is disabled', 1, true) ~= nil, 'health reports default disabled')
local original_status = suite.status
suite.status = function() return { configured = true, configuration = config.resolve(), skipped = { kagi = 'absent straps_kagi' } } end
reports = {}
require('straps_suite.health').check()
check(vim.tbl_contains(reports, 'error:kagi was not set up: absent straps_kagi'), 'health reports skipped kagi as an error')
check(not table.concat(reports, '\n'):find('kagi is', 1, true), 'health reports skipped kagi once')
package.loaded.straps_messenger.defaults = { helper = 'straps-suite-missing-helper' }
suite.status = function() return { configured = true, configuration = config.resolve() } end
reports = {}
require('straps_suite.health').check()
check(table.concat(reports, '\n'):find('Messenger helper straps-suite-missing-helper is not executable', 1, true) ~= nil,
  'health warns about missing default messenger helper')
suite.status = function() return { configured = true, configuration = config.resolve({ extensions = { messenger = {
  helper = vim.v.progpath } } }) } end
reports = {}
require('straps_suite.health').check()
check(table.concat(reports, '\n'):find('ok:Messenger helper ' .. vim.v.progpath .. ' is available', 1, true) ~= nil,
  'health accepts configured messenger helper')
check(table.concat(reports, '\n'):find('ok:Messenger phone sessions: running', 1, true) ~= nil, 'health reports messenger phone sessions running')
messenger_status = 'relay_unsupported'
reports = {}
require('straps_suite.health').check()
check(table.concat(reports, '\n'):find('warn:Messenger phone sessions: relay_unsupported', 1, true) ~= nil,
  'health warns about a messenger phone sessions problem')
messenger_status = 'unpaired'
reports = {}
require('straps_suite.health').check()
check(table.concat(reports, '\n'):find('info:Messenger phone sessions: unpaired', 1, true) ~= nil, 'health reports messenger unpaired as info')
messenger_status = 'running'
suite.status = function() return { configured = true, configuration = config.resolve({ extensions = { messenger = false } }) } end
reports = {}
require('straps_suite.health').check()
check(table.concat(reports, '\n'):find('Messenger helper', 1, true) == nil, 'disabled messenger skips helper check')
local messenger_module = package.loaded.straps_messenger
package.loaded.straps_messenger = nil
package.preload.straps_messenger = function() error('missing') end
suite.status = function() return { configured = true, configuration = config.resolve() } end
reports = {}
require('straps_suite.health').check()
local missing = table.concat(reports, '\n')
check(missing:find('Messenger helper', 1, true) == nil and missing:find('error:messenger is missing', 1, true) ~= nil,
  'missing messenger reports one error and no helper line')
package.preload.straps_messenger = nil
package.loaded.straps_messenger = messenger_module
suite.status = function() return { configured = true, configuration = config.resolve({ core = {
  context_management = { enabled = true } } }) } end
reports = {}
require('straps_suite.health').check()
check(table.concat(reports, '\n'):find('Unknown input allowance blocks dispatch', 1, true) ~= nil, 'health reports unknown budget')
suite.status = function() return { configured = true, configuration = config.resolve({ core = {
  context_management = { enabled = true, mode = 'summary', context_limit = 10000 } } }) } end
reports = {}
require('straps_suite.health').check()
check(table.concat(reports, '\n'):find('Summary mode makes provider requests', 1, true) ~= nil, 'health reports summary cost')
check(table.concat(reports, '\n'):find('Combined context requires an output reservation', 1, true) ~= nil, 'health reports output reserve')
check(table.concat(reports, '\n'):find('classifier checked', 1, true) ~= nil, 'health delegates classifier')
suite.status = original_status
print('straps-suite unit assertions: ' .. checks)
