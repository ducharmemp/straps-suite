local script = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p')
local suite_root = vim.fn.fnamemodify(script, ':h:h')
local names = { 'straps', 'buff', 'straps-buff', 'straps-chartifier', 'straps-classifier', 'straps-diagrams', 'straps-divergent',
  'straps-management', 'straps-render', 'straps-eyecandy', 'straps-everything', 'straps-tables',
  'straps-brief',
  'straps-org', 'straps-exoskeleton', 'straps-kagi', 'straps-renamer', 'straps-messaging', 'straps-precedent', 'straps-recipes', 'straps-related' }
local modes = { 'defaults', 'manual', 'disabled', 'related', 'late', 'conflict', 'skipped', 'missing org', 'own org', 'without org', 'missing classifier', 'failed classifier' }
local omitted = { skipped = 'straps-kagi', ['missing classifier'] = 'straps-classifier', ['missing org'] = 'straps-org' }
local mode = vim.env.STRAPS_SUITE_MODE
local count = 0
local offset = tonumber(vim.env.STRAPS_SUITE_OFFSET) or 0
local negate = tonumber(vim.env.STRAPS_SUITE_NEGATE)

local function check(value, message)
  count = count + 1
  local index = offset + count
  if negate == index then value = not value end
  assert(value, ('integration assertion %d: %s'):format(index, message))
end

local function child(which, start, inversion)
  return vim.system({ vim.v.progpath, '--headless', '-u', 'NONE', '-l', script }, {
    text = true,
    env = { STRAPS_SUITE_MODE = which, STRAPS_SUITE_OFFSET = tostring(start),
      STRAPS_SUITE_NEGATE = inversion and tostring(inversion) or '' },
  }):wait(60000)
end

local function orchestrate()
  local runs, total = {}, 0
  for _, which in ipairs(modes) do
    local result = child(which, total, negate)
    if result.code ~= 0 then error(which .. ': ' .. (result.stderr or '') .. (result.stdout or '')) end
    local assertions = tonumber(((result.stdout or '') .. (result.stderr or '')):match('SUITE_ASSERTIONS=(%d+)'))
    assert(assertions and assertions > 0, which .. ': missing assertion count')
    runs[#runs + 1] = { mode = which, offset = total, count = assertions }
    total = total + assertions
  end
  assert(not negate or negate >= 1 and negate <= total, 'STRAPS_SUITE_NEGATE is outside assertion range')
  if not negate then
    for _, run in ipairs(runs) do
      for i = 1, run.count do
        local index = run.offset + i
        local result = child(run.mode, run.offset, index)
        local output = (result.stdout or '') .. (result.stderr or '')
        assert(result.code ~= 0 and output:find('integration assertion ' .. index .. ':', 1, true),
          ('assertion negation %d failed to produce its assertion failure: %s'):format(index, output))
      end
    end
  end
  print(('straps-suite integration: %d assertions; %d assertion-negation subprocesses passed'):format(total, negate and 0 or total))
end

local function exercise()
  local temporary = vim.fn.tempname()
  vim.fn.mkdir(temporary, 'p')
  vim.env.HOME = temporary .. '/home'
  for _, kind in ipairs({ 'CONFIG', 'DATA', 'STATE', 'CACHE' }) do
    vim.env['XDG_' .. kind .. '_HOME'] = temporary .. '/' .. kind:lower()
    vim.fn.mkdir(vim.env['XDG_' .. kind .. '_HOME'], 'p')
  end
  vim.env.XDG_RUNTIME_DIR = temporary .. '/runtime'
  vim.fn.mkdir(vim.env.HOME, 'p')
  vim.fn.mkdir(vim.env.XDG_RUNTIME_DIR, 'p', 448)
  local ok, err = xpcall(function()
    vim.o.packpath = vim.env.VIMRUNTIME
    local sources
    if vim.env.STRAPS_SUITE_SOURCES and vim.env.STRAPS_SUITE_SOURCES ~= '' then
      sources = vim.json.decode(vim.env.STRAPS_SUITE_SOURCES)
    else
      local eco = vim.env.STRAPS_SUITE_ECO_ROOT or vim.fn.fnamemodify(suite_root, ':h')
      sources = {}
      for _, name in ipairs(names) do sources[name] = eco .. '/' .. name end
      sources['straps-render'] = eco .. '/straps-render.nvim'
      if not vim.uv.fs_stat(sources['straps-messaging']) then
        sources['straps-messaging'] = eco .. '/straps-message-protocol'
      end
      sources.buff = eco .. '/straps-buff/.deps/buff'
    end
    for _, name in ipairs(names) do
      local path = sources[name]
      assert(type(path) == 'string' and vim.fn.isdirectory(path .. '/lua') == 1, 'missing runtime: ' .. name)
      if name ~= omitted[mode] then vim.opt.runtimepath:append(path) end
    end
    vim.opt.runtimepath:append(suite_root)
    local suite = require('straps_suite')
    if mode == 'late' then
      vim.cmd.source(sources['straps-chartifier'] .. '/plugin/straps_chartifier.lua')
      local accepted, failure = pcall(suite.prepare)
      check(not accepted, 'late preparation must fail')
      check(tostring(failure):find('prepare must run before', 1, true) ~= nil, 'late preparation diagnostic')
      check(not suite.status().prepared, 'late preparation must leave suite unprepared')
      return
    end
    local function check_runs_stop(cause)
      local registry = require('straps.registry')
      vim.cmd('Straps -- fixture request')
      local session = vim.api.nvim_get_current_buf()
      local call, requests, notices, notify = registry.call, 0, {}, vim.notify
      registry.call = function(name, ...)
        if name == 'fn.provider' then requests = requests + 1; error('offline fixture must not dispatch') end
        return call(name, ...)
      end
      vim.notify = function(message)
        if vim.startswith(message, 'straps-suite: ') then
          notices[#notices + 1] = message
          error('fixture notice failed')
        end
      end
      require('straps.loop').start(session)
      vim.wait(5000, function() return not require('straps.loop').running(session) end, 5)
      registry.call, vim.notify = call, notify
      check(vim.b[session].straps_session == true, 'a session opens without the classifier')
      check(registry.get('hook.guard.classifier') == nil, 'classifier guard absent')
      check(requests == 0, 'run without the classifier sends no provider request')
      check(vim.b[session].straps_run_reason == 'cancelled', 'run without the classifier is cancelled')
      check(#notices == 1 and notices[1]:find(cause, 1, true) ~= nil, 'notice gives the first cause of the cancelled run')
      check(notices[1]:find('Fix it or set extensions.classifier = false, then restart Neovim.', 1, true) ~= nil,
        'notice gives both remedies with a restart')
    end
    local opts = mode == 'disabled' and {
      extensions = { chartifier = false, diagrams = false, tables = false, renamer = false, recipes = false, related = false,
        management = false, everything = false, precedent = false, brief = false, messenger = { agent_messages = true, agent_drafts = true } },
    }
      or mode == 'manual' and { extensions = { renamer = { auto = { enabled = false } } } }
      or mode == 'related' and { extensions = { related = { limit = 1 } } }
      or mode == 'without org' and { extensions = { org = false } }
      or mode == 'own org' and { extensions = { org = { prefix = '<Leader>x' } } }
      or { core = { context_management = { enabled = true } } }
    suite.prepare(opts)
    check(vim.g.loaded_straps_tables == true, 'prepare suppresses the tables plugin script')
    vim.cmd('runtime! plugin/**/*.lua')
    if mode == 'conflict' then
      local accepted, failure = pcall(suite.setup, { core = { compact_keep_turns = 3 } })
      check(not accepted, 'setup must reject changed prepared options')
      check(tostring(failure):find('configuration changed', 1, true) ~= nil, 'conflict diagnostic')
      check(not suite.status().configured, 'conflicting setup must leave suite unconfigured')
      return
    end
    if mode == 'missing classifier' or mode == 'failed classifier' then
      if mode == 'failed classifier' then
        require('straps_classifier.entries').register_guard = function() error('guard refused') end
      end
      local accepted, failure = pcall(suite.setup, opts)
      check(not accepted, 'setup must fail without the classifier')
      local reason = mode == 'missing classifier' and "module 'straps_classifier' not found" or 'classifier installation failed'
      check(tostring(failure):find(reason, 1, true) ~= nil, 'classifier diagnostic')
      check(suite.status().configured == false and suite.status().failure ~= nil, 'classifier failure recorded')
      local changed = vim.tbl_extend('force', opts, { extensions = { classifier = false } })
      local again, conflict = pcall(suite.setup, changed)
      check(not again and tostring(conflict):find('configuration changed', 1, true) ~= nil, 'opting out needs a restart')
      check_runs_stop(reason)
      return
    end
    if mode == 'skipped' then
      local recipes, notices, notify = require('straps_recipes'), {}, vim.notify
      local setup = recipes.setup
      recipes.setup = function(...) setup(...); error('stopped after registration') end
      vim.notify = function(message) notices[#notices + 1] = message end
      suite.setup(opts)
      vim.notify = notify
      local registry, status = require('straps.registry'), suite.status()
      check(status.configured, 'suite configured with skipped extensions')
      check(vim.tbl_count(status.skipped) == 2, 'two extensions skipped')
      check(status.skipped.kagi:find("module 'straps_kagi' not found$") ~= nil, 'missing kagi skipped')
      check(status.skipped.recipes:find('stopped after registration$') ~= nil, 'failing recipes skipped')
      check(#notices == 1 and notices[1]:find('extensions.kagi = false', 1, true) ~= nil
        and notices[1]:find('extensions.recipes = false', 1, true) ~= nil, 'one notice names both skipped extensions')
      check(registry.get('tool.search') == nil, 'missing kagi has no tool')
      for _, event in ipairs({ 'on_run_start', 'after_tool', 'on_run_end' }) do
        check(registry.get('hook.' .. event .. '.recipes') == nil, 'failing recipes leaves no subscriber ' .. event)
      end
      check(registry.get('hook.after_tool.related') ~= nil, 'extension after the failing one is set up')
      check(registry.get('hook.guard.classifier') ~= nil, 'classifier guard installed with skipped extensions')
      check(registry.get('hook.on_run_start.straps_suite') == nil, 'skipped extensions leave runs enabled')
      return
    end
    if mode == 'missing org' or mode == 'without org' or mode == 'own org' then
      local notices, notify = {}, vim.notify
      vim.notify = function(message) notices[#notices + 1] = message end
      if mode == 'own org' then require('straps-org').setup({ prefix = '<Leader>z' }) end
      suite.setup(opts)
      vim.notify = notify
      local registry, status = require('straps.registry'), suite.status()
      check(status.configured and registry.get('hook.guard.classifier') ~= nil, 'suite configured with ' .. mode)
      local function guarded()
        return vim.iter(registry.guard_entries()):any(function(entry) return entry.name == 'hook.guard.straps_org' end)
      end
      if mode == 'own org' then
        check(vim.deep_equal(status.skipped, {}), 'own org skips nothing')
        check(vim.deep_equal(notices, { 'straps-suite: straps-org was set up already, so these options have no effect' }), 'own org gives one notice')
        check(require('straps-org.config').options().prefix == '<Leader>z', 'own org keeps the options of the user')
        check(guarded() and registry.get('tool.org_start') ~= nil and registry.get('tool.collab_goal_status') ~= nil, 'own org has notebooks and goals')
        return
      end
      local reason = mode == 'missing org' and 'it requires org, which was not set up' or 'it requires org, and extensions.org is false'
      check(status.skipped.exoskeleton == reason, mode .. ' skips exoskeleton')
      check((status.skipped.org ~= nil) == (mode == 'missing org'), mode .. ' as a skipped extension')
      check(#notices == 1 and notices[1]:find('exoskeleton was not set up: ' .. reason, 1, true) ~= nil, mode .. ' gives one notice')
      check(not guarded(), mode .. ' defines no guard')
      check((vim.g.straps_org_disabled == true) == (mode == 'without org'), mode .. ' and the switch of straps-org')
      vim.cmd('filetype plugin on')
      vim.cmd('edit ' .. vim.fn.tempname() .. '.org')
      check(vim.bo.filetype == 'org' and vim.fn.exists(':Org') == 0, mode .. ' defines no :Org')
      check(vim.fn.maparg('<Leader>oa', 'n', false, true).callback == nil and vim.fn.maparg('<Leader>o', 'n', false, true).callback == nil, mode .. ' maps no keys')
      for _, entry in ipairs({ 'tool.org_read', 'tool.org_start', 'tool.collab_goal_status', 'fn.system_prompt_layer.collab' }) do
        check(registry.get(entry) == nil, mode .. ' defines no ' .. entry)
      end
      return
    end
    local helper_calls = 0
    local system = vim.system
    vim.system = function(argv, ...)
      if type(argv) == 'table' and argv[2] == '--state' then helper_calls = helper_calls + 1 end
      return system(argv, ...)
    end
    suite.setup(opts)
    local registry = require('straps.registry')
    check(suite.status().configured, 'suite configured after real plugin startup')
    if mode == 'defaults' or mode == 'manual' then
      local renamer = require('straps_renamer')
      local path = temporary .. '/saved.straps'
      vim.fn.writefile({ '%%[straps:user]%%', 'name this session' }, path)
      local saved = vim.fn.bufadd(path)
      vim.fn.bufload(saved)
      vim.b[saved].straps_session = true
      local attempts, target, original = 0, nil, renamer.rename
      renamer.rename = function(bufnr) attempts, target = attempts + 1, bufnr; return true end
      vim.api.nvim_exec_autocmds('User', { pattern = 'StrapsRunStart', data = { bufnr = saved } })
      renamer.rename = original
      if mode == 'manual' then
        check(attempts == 0, 'opting out prevents a run-start rename attempt')
        check(renamer.config.auto.enabled == false, 'renamer receives the opt-out')
        check(vim.fn.exists(':StrapsRenameAuto') == 2, 'opting out keeps the manual command')
        return
      end
      check(attempts == 1, 'first run attempts one rename by default')
      check(target == saved, 'run-start rename targets the saved session')
      check(renamer.config.auto.enabled == true, 'automatic renaming enabled by default')
    end
    check(vim.fn.exists(':StrapsUpdates') == (mode == 'disabled' and 0 or 2), 'management command follows suite settings')
    check(vim.g.loaded_straps == true, 'core plugin script loaded')
    check(vim.fn.exists(':BuffStart') == 2, 'Buff plugin script loaded')
    check(vim.fn.exists(':MessengerReceive') == 2, 'messenger commands registered')
    vim.api.nvim_exec_autocmds('FocusGained', {})
    vim.wait(100, function() return false end)
    check(helper_calls == 0, 'unpaired messenger runs no helper')
    local messenger = require('straps_messenger')
    check(type(messenger.status) ~= 'function' or messenger.status() == 'unpaired',
      'messenger reports phone sessions unpaired when it has the option')
    local settings = suite.status().configuration.extensions.messenger
    for _, key in ipairs({ 'agent_messages', 'agent_drafts' }) do
      check(settings[key] == nil, 'unexpected messenger setting: ' .. key)
    end
    for _, name in ipairs({ 'message_app', 'ask_app', 'messenger_draft' }) do
      check(registry.get('tool.' .. name) == nil, 'unexpected messenger tool: ' .. name)
    end
    for _, name in ipairs({ 'tool.everything_open', 'tool.everything_edit', 'fn.everything_adapter.github-issues' }) do
      check((registry.get(name) ~= nil) == (mode ~= 'disabled'), name .. ' follows suite settings')
    end
    check(vim.fn.exists(':StrapsEverything') == (mode == 'disabled' and 0 or 2), 'everything command follows suite settings')
    check((registry.get('tool.precedent') ~= nil) == (mode ~= 'disabled'), 'precedent registration follows suite settings')
    check((registry.get('tool.brief') ~= nil) == (mode ~= 'disabled'), 'brief registration follows suite settings')
    if mode ~= 'disabled' then
      check(registry.call('fn.capability', 'precedent', {}) == 'net', 'precedent requires net')
      check(registry.call('fn.capability', 'brief', {}) == 'net', 'brief requires net')
    end
    for _, event in ipairs({ 'on_run_start', 'after_tool', 'on_run_end' }) do
      check((registry.get('hook.' .. event .. '.recipes') ~= nil) == (mode ~= 'disabled'), 'recipes subscriber ' .. event)
    end
    check((registry.get('tool.semantic_search') ~= nil) == (mode ~= 'disabled'), 'semantic search follows related')
    local ungrantable = { ['tool.registry_define'] = 'define', ['tool.buff_screenshot'] = 'agent_tool' }
    local grantable = { read = true }
    for _, category in ipairs(registry.call('fn.capability')) do grantable[category] = true end
    local uncovered = {}
    for _, name in ipairs(registry.names('tool')) do
      local category = registry.try_call('fn.capability', name:sub(6), {})
      if not grantable[category] and ungrantable[name] ~= category then
        uncovered[#uncovered + 1] = name .. '=' .. tostring(category)
      end
    end
    check(#uncovered == 0, 'tools outside read and grantable categories: ' .. table.concat(uncovered, ', '))
    if mode ~= 'disabled' then
      for _, event in ipairs({ 'on_run_start', 'after_tool', 'after_write', 'on_run_end' }) do
        check(registry.get('hook.' .. event .. '.related') ~= nil, 'related subscriber ' .. event)
      end
      check(require('straps_related').config().limit == (mode == 'related' and 1 or 5), 'related plugin default or lower override')
      check(registry.get('hook.guard.classifier') ~= nil, 'related learning keeps classifier guard installed')
      check(require('straps_classifier').installed == true, 'related learning keeps classifier installed')
      check(require('straps_classifier').config.best_effort.auto == true, 'related learning keeps classifier auto mode')
      local project = temporary .. '/project'
      vim.fn.mkdir(project .. '/.git', 'p')
      local peers = { 'a', 'b', 'c', 'd', 'e', 'f' }
      for _, name in ipairs(vim.list_extend({ 'target' }, peers)) do vim.fn.writefile({ name }, project .. '/' .. name) end
      vim.cmd.cd(vim.fn.fnameescape(project))
      local buffer = vim.api.nvim_create_buf(false, true)
      vim.b[buffer].straps_session = true
      registry.ensure_scope(buffer)
      local ctx = { bufnr = buffer, cancelled = function() return false end }
      local hooks = require('straps_related.hooks')
      vim.env.STRAPS_RELATED_SQLITE_LIB = nil
      for _ = 1, 2 do
        hooks.start(ctx)
        for _, peer in ipairs(peers) do hooks.after_tool('read_file', { path = peer }, peer .. ' content', true, ctx) end
        hooks.after_write('target', ctx)
        hooks.finish(ctx, 'ok')
      end
      local total, rows = require('straps_related.store').query(project, 'target')
      check(total == 2, 'packaged SQLite committed both classifier-enabled writing turns')
      check(#rows == 6, 'packaged SQLite retained all six learned edges')
      for _, row in ipairs(rows) do check(row.reads == 2 and row.writes == 0, 'related edge retains two prior reads') end
      hooks.start(ctx)
      local result = hooks.after_tool('read_file', { path = 'target' }, 'target content', true, ctx)
      check(result and result:find('Historical related files', 1, true) ~= nil, 'classifier-enabled reads receive history')
      local hints = {}
      for path in (result or ''):gmatch('\n"([^"]+)" reads=2 writes=0') do hints[#hints + 1] = path end
      local expected = mode == 'related' and { 'a' } or { 'a', 'b', 'c', 'd', 'e' }
      check(vim.deep_equal(hints, expected), 'related footer contains exact default five or overridden one short hints')
      check(result and result:find('"f"', 1, true) == nil, 'related footer excludes sixth eligible path')
      if mode == 'related' then
        check(result and result:find('"b"', 1, true) == nil, 'related lower override excludes second eligible path')
      end
      check(result and #result - #'target content' <= 384, 'related footer stays within byte budget')
      hooks.finish(ctx, 'ok')
      if mode == 'related' then return end
    end
    if mode == 'disabled' then
      check(registry.get('hook.after_tool.related') == nil, 'disabled related has no subscriber')
      check(registry.get('tool.show_chart') == nil, 'disabled chartifier has no tool')
      check(registry.get('tool.show_diagram') == nil, 'disabled diagrams has no tool')
      check(registry.get('tool.show_table') == nil, 'disabled tables has no table tool')
      check(registry.get('tool.show_tree') == nil, 'disabled tables has no tree tool')
      check(registry.get('fn.renamer_excerpt') == nil, 'disabled renamer has no registry functions')
      check(vim.fn.exists(':StrapsRenameAuto') == 0, 'disabled renamer has no command')
      local automatic = vim.tbl_filter(function(autocmd) return autocmd.group_name == 'straps_renamer_auto' end,
        vim.api.nvim_get_autocmds({ event = 'User', pattern = 'StrapsRunStart' }))
      check(#automatic == 0, 'disabled renamer has no run-start autocmd')
      check(require('buff').state() == 'stopped', 'disabled mode does not start Buff')
      check(require('straps').config.context_management.enabled == false, 'context management disabled by default')
      return
    end
    for _, marker in ipairs({ 'tool.fork', 'tool.org_start', 'tool.collab_goal_status', 'tool.show_chart', 'tool.show_diagram',
      'tool.show_table', 'tool.show_tree',
      'tool.buff_operate', 'tool.search', 'fn.renamer_excerpt', 'hook.guard.classifier' }) do
      check(registry.get(marker) ~= nil, 'extension registry marker ' .. marker)
    end
    local opened = require('straps_tables').show_table({ columns = { 'name' }, rows = { { 'sample' } } })
    check(vim.startswith(opened, 'opened a table'), 'show_table opens a table: ' .. tostring(opened))
    local views = vim.fn.getwininfo()
    check(vim.iter(views):any(function(view) return vim.bo[view.bufnr].filetype == 'strapstable' end), 'table split visible')
    check(require('straps_classifier').installed == true, 'classifier installed')
    check(require('straps_classifier').config.best_effort.auto == true, 'classifier runs in auto mode')
    local recipe_project = temporary .. '/recipe-project'
    vim.fn.mkdir(recipe_project .. '/.git', 'p')
    vim.cmd.cd(vim.fn.fnameescape(recipe_project))
    local recipe_buffer = vim.api.nvim_create_buf(false, true)
    vim.b[recipe_buffer].straps_session = true
    registry.ensure_scope(recipe_buffer)
    local previous_scope = registry.set_active_scope(recipe_buffer)
    local result = 'fixture result'
    local sequence = { 'grep', 'glob', 'read_file' }
    for run = 1, 3 do
      local ctx = { bufnr = recipe_buffer, cancelled = function() return false end }
      local _, start_errors = registry.call_hooks('hook.on_run_start', ctx)
      for index, name in ipairs(sequence) do
        local input = { path = 'fixture' }
        local text = result
        for _, entry in ipairs(registry.hook_entries('hook.after_tool')) do
          local replacement = registry.call(entry.name, name, input, text, true, ctx)
          if replacement ~= nil then text = replacement end
        end
        local visible, success = registry.after_guards(name, input, text, true, ctx)
        if run == 3 and index == #sequence then
          check(success and vim.startswith(visible, result .. '\n[straps-recipes] ' .. table.concat(sequence, ' → ')),
            'classifier-installed run returns the recurring recipe nudge after the original result')
        else
          check(success and visible == result, 'recipes leaves unrelated or unlearned results unchanged')
        end
      end
      local _, end_errors = registry.call_hooks('hook.on_run_end', ctx, 'ok')
      check(#start_errors == 0 and #end_errors == 0, 'recipes run lifecycle subscribers completed')
    end
    registry.set_active_scope(previous_scope)
    vim.cmd.cd(vim.fn.fnameescape(suite_root))
    check(require('buff').state() == 'stopped', 'setup does not start Buff')
    local core = require('straps')
    check(core.config.context_management.enabled == true, 'context management enabled')
    check(core.config.context_management.mode == 'mechanical', 'mechanical mode selected')
    local management = require('straps.context_management')
    local prepared = { provider = 'openai', model = 'suite-fixture', body = { messages = {} },
      model_entry = { context_limit = 20000 }, output_reserve = 2000 }
    local budget = management.account(prepared, {})
    check(budget.limit == 13904, 'allowance subtracts output and suite retrieval reserves')
    check(budget.output_reserve == 2000, 'account preserves output reservation')
    local accepted, failure = pcall(management.account, { body = {} }, {})
    check(not accepted, 'account rejects missing allowance')
    check(tostring(failure):find('unknown input allowance', 1, true) ~= nil, 'missing allowance diagnostic')
    prepared.output_reserve = nil
    accepted, failure = pcall(management.account, prepared, {})
    check(not accepted, 'combined context requires output reservation')
    check(tostring(failure):find('explicit output reservation', 1, true) ~= nil, 'missing output reservation diagnostic')
    local state = require('straps.state')
    local buffer = vim.api.nvim_create_buf(false, true)
    state.append(buffer, 'system', nil, 'system instructions')
    state.append(buffer, 'user', nil, 'original user constraint')
    for i = 1, 4 do
      state.append(buffer, 'assistant', nil, 'assistant prose ' .. i)
      state.append(buffer, 'tool_use', { id = 't' .. i, name = 'read_file' }, '{"path":"fixture"}')
      state.append(buffer, 'tool_result', { id = 't' .. i }, 'evidence ' .. i .. string.rep('x', 9000))
    end
    state.append(buffer, 'user', nil, 'continue')
    vim.b[buffer].straps_context_management = { input_limit = 20000, trigger = 0.3, target = 0.9 }
    local provider = registry.get('fn.provider')
    registry.define({ name = 'fn.provider', kind = 'fn', source = "return function() error('offline fixture must not dispatch') end" })
    local before = table.concat(vim.api.nvim_buf_get_lines(buffer, 0, -1, false), '\n')
    management.boundary(buffer, { bufnr = buffer, cancelled = function() return false end }, {}, {})
    registry.define(provider)
    local after = table.concat(vim.api.nvim_buf_get_lines(buffer, 0, -1, false), '\n')
    local metrics = vim.b[buffer].straps_context_compaction
    check(metrics.status == 'applied', 'real mechanical boundary applies compaction')
    check(metrics.after.tokens < metrics.before.tokens, 'mechanical compaction reduces accounted input')
    check(#after < #before, 'mechanical compaction reduces transcript bytes')
    check(after:find('original user constraint', 1, true) ~= nil, 'mechanical compaction preserves user constraint')
    check(after:find('evidence 4' .. string.rep('x', 9000), 1, true) ~= nil, 'mechanical compaction retains latest evidence')
    local id = after:match('%[straps%-context:([%w_-]+)%]')
    check(id ~= nil, 'compaction inserts archive reference')
    local archived = require('straps.context_archive').get(buffer, id)
    check(archived and archived.sources[1].text:find('evidence 1', 1, true) ~= nil, 'archive stores replaced evidence')
  end, debug.traceback)
  vim.cmd.cd(vim.fn.fnameescape(suite_root))
  vim.fn.delete(temporary, 'rf')
  if not ok then error(err, 0) end
  print('SUITE_ASSERTIONS=' .. count)
end

local ok, err = xpcall(mode and exercise or orchestrate, debug.traceback)
if not ok then
  io.stderr:write(tostring(err) .. '\n')
  vim.cmd('cquit 1')
else
  vim.cmd('qa!')
end
