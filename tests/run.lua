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
    or message:find('precedent', 1, true) or message:find('everything', 1, true)
    or message:find('tables', 1, true) or message:find('EyeCandy', 1, true) or message:find('messenger', 1, true) then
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
check(cfg.extensions.renamer.auto.enabled == false, 'automatic rename disabled')
check(cfg.extensions.messenger.agent_messages == true, 'messenger phone tools enabled')
check(cfg.extensions.messenger.agent_drafts == true, 'messenger draft tool enabled')
check(cfg.extensions.messenger.inbound_sessions == true, 'messenger phone sessions enabled')
check(vim.deep_equal(cfg.extensions.tables, {}), 'tables enabled with upstream defaults')
check(vim.deep_equal(cfg.extensions.eyecandy, { critter = true }), 'EyeCandy enabled with the critter')
check(config.resolve({ extensions = { eyecandy = { critter = false } } }).extensions.eyecandy.critter == false, 'critter opt-out is preserved')
check(config.resolve({ extensions = { render = false } }).extensions.eyecandy == false, 'EyeCandy defaults off without render')
check(config.resolve({ extensions = { eyecandy = false } }).extensions.eyecandy == false, 'EyeCandy accepts an explicit opt-out')
rejects(function() config.resolve({ extensions = { render = false, eyecandy = {} } }) end, 'EyeCandy requires render')
check(vim.deep_equal(cfg.extensions.everything, {}), 'everything enabled with upstream defaults')
check(config.resolve({ extensions = { everything = false } }).extensions.everything == false, 'everything opt-out is preserved')
check(vim.deep_equal(cfg.extensions.precedent, {}), 'precedent enabled with upstream defaults')
check(config.resolve({ extensions = { precedent = false } }).extensions.precedent == false, 'precedent opt-out is preserved')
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
check(vim.deep_equal(cfg.extensions.classifier, { best_effort = { enabled = true, acknowledge_risk = true,
  disclosure_approved = true, auto = true } }), 'auto classifier with no other classifier settings')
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

local calls, frozen, install_failure, setup_error = {}, false, false, false
package.loaded['straps.registry'] = { trusted_setup_allowed = function() return not frozen end }
package.loaded.straps = { setup = function(opts) calls[#calls + 1] = 'core'; package.loaded.straps.config = opts end }
package.loaded['straps.context_management'] = { account = function() end }
package.loaded['buff.api'] = { version = function() return 1 end, client = function() error('must not start') end }
package.loaded.buff = { setup = function(opts) calls[#calls + 1] = 'browser'; check(opts.headless == true, 'browser opts') end }
for _, item in ipairs(config.modules) do
  local name = item[1]
  package.loaded[item[2]] = { installed = true, setup = function(opts)
    calls[#calls + 1] = name
    if setup_error then error('setup exploded') end
    if name == 'renamer' then check(opts.auto.enabled == false, 'rename opts reach module') end
    if name == 'management' then package.loaded.straps_management.received = opts end
    if name == 'everything' then package.loaded.straps_everything.received = opts end
    if name == 'precedent' then package.loaded.straps_precedent.received = opts end
    if name == 'recipes' then package.loaded.straps_recipes.received = opts end
    if name == 'related' then package.loaded.straps_related.received = opts end
    if name == 'tables' or name == 'eyecandy' then package.loaded[item[2]].received = opts end
    if name == 'classifier' and install_failure then package.loaded.straps_classifier.installed = false end
  end }
end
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
check(calls[#calls] == 'classifier', 'classifier after extensions')
check(vim.deep_equal(package.loaded.straps_tables.received, {}), 'tables upstream defaults reach module')
check(vim.tbl_contains(calls, 'eyecandy'), 'EyeCandy setup runs by default')
check(package.loaded.straps_management.received.auto_check == false, 'management defaults to manual checks')
check(calls[#calls - 4] == 'everything', 'everything immediately before precedent')
check(vim.deep_equal(package.loaded.straps_everything.received, {}), 'everything upstream defaults reach module')
check(calls[#calls - 3] == 'precedent', 'precedent immediately before recipes')
check(vim.deep_equal(package.loaded.straps_precedent.received, {}), 'precedent upstream defaults reach module')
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
package.loaded['buff.api'].version = function() return 2 end
rejects(function() suite.setup(opts) end, 'Buff API v1')
package.loaded['buff.api'].version = function() return 1 end
install_failure = true
rejects(function() suite.setup(opts) end, 'classifier installation failed')
rejects(function() suite.setup(opts) end, 'previous setup failed')
check(suite.status().configured == false, 'failed setup incomplete')
install_failure = false
package.loaded.straps_classifier.installed = true
suite = fresh()
setup_error = true
rejects(function() suite.setup(opts) end, 'setup exploded')
check(suite.status().failure:find('setup exploded', 1, true) ~= nil, 'partial failure recorded')
setup_error = false
suite = fresh()
calls = {}
suite.setup(vim.tbl_extend('force', opts, { extensions = { everything = false, precedent = false, recipes = false, tables = false, eyecandy = {} } }))
check(not vim.tbl_contains(calls, 'everything'), 'everything setup skipped with explicit opt-out')
check(not vim.tbl_contains(calls, 'precedent'), 'precedent setup skipped with explicit opt-out')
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
