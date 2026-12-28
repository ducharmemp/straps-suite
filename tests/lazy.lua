local script = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p')
local root = vim.fn.fnamemodify(script, ':h:h')
local child = vim.env.STRAPS_SUITE_STARTUP_CHILD == '1'
local mode = vim.env.STRAPS_SUITE_MODE or 'defaults'
local negate = tonumber(vim.env.STRAPS_SUITE_NEGATE)
local count = 0
local function check(value, message)
  count = count + 1
  if negate == count then value = not value end
  assert(value, ('startup assertion %d: %s'):format(count, message))
end

if not child then
  local executable = vim.env.STRAPS_SUITE_STARTUP_NVIM or vim.v.progpath
  local function run(which, inversion)
    local temporary = vim.fn.tempname()
    vim.fn.mkdir(temporary, 'p')
    local env = { HOME = temporary, XDG_CONFIG_HOME = temporary .. '/config', XDG_DATA_HOME = temporary .. '/data',
      XDG_STATE_HOME = temporary .. '/state', XDG_CACHE_HOME = temporary .. '/cache', XDG_RUNTIME_DIR = temporary .. '/runtime',
      STRAPS_SUITE_STARTUP_CHILD = '1', STRAPS_SUITE_MODE = which, STRAPS_SUITE_NEGATE = inversion and tostring(inversion) or '' }
    vim.fn.mkdir(env.XDG_RUNTIME_DIR, 'p', 448)
    local command = { executable, '--headless', '-i', 'NONE' }
    if not vim.env.STRAPS_SUITE_STARTUP_NVIM then vim.list_extend(command, { '-u', script }) end
    local result = vim.system(command, { text = true, env = env }):wait(60000)
    vim.fn.delete(temporary, 'rf')
    return result, (result.stdout or '') .. (result.stderr or '')
  end
  local ok, err = xpcall(function()
    local modes = { 'defaults', 'disabled', 'eyecandy' }
    for _, which in ipairs(vim.env.STRAPS_SUITE_STARTUP_MODE and { vim.env.STRAPS_SUITE_STARTUP_MODE } or modes) do
      local result, output = run(which, negate)
      assert(result.code == 0, which .. ': ' .. output)
      local total = tonumber(output:match('SUITE_STARTUP_ASSERTIONS=(%d+)'))
      assert(total and total > 0, 'missing startup assertion count: ' .. output)
      if not negate then
        for index = 1, total do
          result, output = run(which, index)
          assert(result.code ~= 0 and output:find('startup assertion ' .. index .. ':', 1, true),
            ('counterfactual %s/%d did not fail at its assertion: %s'):format(which, index, output))
        end
      end
      print(('straps-suite startup %s: %d assertions and counterfactuals passed'):format(which, total))
    end
  end, debug.traceback)
  if not ok then io.stderr:write(err .. '\n'); vim.cmd('cquit 1') end
  vim.cmd('qa!')
  return
end

local errors = {}
local notify = vim.notify
vim.notify = function(message, level, opts)
  if level == vim.log.levels.ERROR then errors[#errors + 1] = tostring(message) end
  return notify(message, level, opts)
end

local pin, render_pin, discovered
if not vim.env.STRAPS_SUITE_STARTUP_NVIM then
  local sources = vim.json.decode((assert(vim.env.STRAPS_SUITE_SOURCES, 'missing STRAPS_SUITE_SOURCES')))
  sources['buff.nvim'], sources.buff = sources.buff, nil
  sources['straps-render.nvim'], sources['straps-render'] = sources['straps-render'], nil
  vim.api.nvim_create_autocmd('SourcePre', { pattern = '*/plugin/*', callback = function()
    if vim.g.suite_prepared_before_dependencies == nil then
      local suite = package.loaded.straps_suite
      vim.g.suite_prepared_before_dependencies = suite ~= nil and suite.status().prepared
    end
  end })
  local opts = mode == 'disabled' and {
    extensions = { chartifier = false, diagrams = false, tables = false, renamer = false, recipes = false, related = false,
      management = false, everything = false, precedent = false, brief = false, render = false },
  } or mode == 'eyecandy' and { extensions = { eyecandy = {} } } or {}
  if vim.env.STRAPS_SUITE_MANAGER == 'pack' then
    sources['straps-suite'] = root
    local lock = { plugins = {} }
    for name, source in pairs(sources) do
      local dir = vim.fn.stdpath('data') .. '/site/pack/core/opt/' .. name
      vim.fn.mkdir(dir, 'p')
      for entry in vim.fs.dir(source) do
        assert(vim.uv.fs_symlink(source .. '/' .. entry, dir .. '/' .. entry))
      end
      lock.plugins[name] = { src = 'https://github.com/ducharmemp/' .. name, rev = string.rep('0', 40) }
    end
    vim.fn.mkdir(vim.fn.stdpath('config'), 'p')
    vim.fn.writefile({ vim.json.encode(lock) }, vim.fn.stdpath('config') .. '/nvim-pack-lock.json')
    vim.pack.add({ 'https://github.com/ducharmemp/straps-suite' })
    require('straps_suite.pack').setup(opts)
    discovered = 0
    for _, plugin in ipairs(vim.pack.get(nil, { info = false })) do
      if plugin.active and plugin.spec.name ~= 'straps-suite' then discovered = discovered + 1 end
      if plugin.spec.name == 'buff.nvim' then pin = plugin.spec.version end
      if plugin.spec.name == 'straps-render.nvim' then render_pin = plugin.spec.version end
    end
  else
    vim.opt.runtimepath:prepend(assert(vim.env.STRAPS_SUITE_LAZY, 'missing STRAPS_SUITE_LAZY'))
    local specs = { { 'ducharmemp/straps-suite', dir = root, opts = opts } }
    for name, dir in pairs(sources) do
      specs[#specs + 1] = { 'ducharmemp/' .. name, dir = dir, optional = true }
    end
    require('lazy').setup(specs, {
      local_spec = false, install = { missing = false }, checker = { enabled = false },
      change_detection = { enabled = false }, rocks = { enabled = false },
      lockfile = vim.fn.stdpath('config') .. '/lazy-lock.json',
    })
    local plugins = require('lazy.core.config').plugins
    discovered = #(plugins['straps-suite'].dependencies or {})
    pin = plugins['buff.nvim'] and plugins['buff.nvim'].commit
    render_pin = plugins['straps-render.nvim'] and plugins['straps-render.nvim'].commit
  end
end

vim.api.nvim_create_autocmd('VimEnter', { once = true, callback = vim.schedule_wrap(function()
  local ok, err = xpcall(function()
    local registry = require('straps.registry')
    check(vim.v.vim_did_enter == 1, 'assertions run after VimEnter')
    check(#errors == 0 and vim.v.errmsg == '', 'startup has no errors: ' .. table.concat(errors, '; ') .. vim.v.errmsg)
    check(require('straps_suite').status().configured, 'suite configured')
    check(vim.g.suite_prepared_before_dependencies == true, 'prepare precedes dependency plugin scripts')
    if vim.env.STRAPS_SUITE_STARTUP_NVIM then
      check(vim.g.suite_configured_before_dependencies == true, 'Nixvim setup precedes dependency plugin scripts')
    else
      check(discovered == 21, 'manager discovered all suite dependencies')
      check(pin == 'f1bdd8eb5930eade7de888ae3431eafd0ad126b7', 'manager requested compatible Buff')
      check(render_pin == '6cb7192abe3c6095721bf8cfa26c60977dde3f24', 'manager requested compatible Render')
    end
    check(vim.g.loaded_straps == true, 'core plugin script loaded')
    check(vim.fn.exists(':BuffStart') == 2, 'Buff plugin script loaded')
    check(vim.fn.exists(':MessengerReceive') == 2, 'messenger commands registered')
    check(vim.fn.exists(':StrapsUpdates') == (mode == 'disabled' and 0 or 2), 'management command follows suite settings')
    check(vim.g.loaded_straps_chartifier == true, 'chartifier automatic setup suppressed')
    check(vim.g.loaded_straps_diagrams == true, 'diagrams automatic setup suppressed')
    check(vim.g.loaded_straps_tables == true, 'tables automatic setup suppressed')
    check(require('straps_eyecandy').ready() == (mode ~= 'disabled'), 'EyeCandy follows Render by default')
    for _, name in ipairs({ 'tool.show_table', 'tool.show_tree' }) do
      check((registry.get(name) ~= nil) == (mode ~= 'disabled'), name .. ' follows suite settings after VimEnter')
    end
    check(vim.g.loaded_straps_renamer == true, 'renamer automatic setup suppressed')
    for _, marker in ipairs({ 'tool.fork', 'tool.org_start', 'tool.collab_goal_status', 'tool.buff_operate', 'tool.search', 'hook.guard.classifier' }) do
      check(registry.get(marker) ~= nil, 'registered ' .. marker)
    end
    check(require('buff').state() == 'stopped', 'no browser started')
    check(vim.fn.isdirectory(vim.fn.stdpath('state') .. '/straps-related/semantic') == 0, 'startup skips indexing')
    if vim.env.STRAPS_SUITE_STARTUP_NVIM and mode == 'defaults' then
      local semantic = require('straps_related').config().semantic
      check(vim.fn.executable(semantic.helper) == 1, 'packaged semantic helper')
      check(vim.fn.filereadable(semantic.model) == 1, 'packaged model')
      check(vim.fn.filereadable(semantic.tokenizer) == 1, 'packaged tokenizer')
      if not negate or negate == count + 1 then
        local root = vim.fn.tempname()
        vim.fn.mkdir(root, 'p')
        vim.fn.writefile({ 'return function() return 1 end' }, root .. '/sample.lua')
        local result = vim.system({ semantic.helper, 'index', root, root .. '/state', semantic.model, semantic.tokenizer }):wait(60000)
        vim.fn.delete(root, 'rf')
        check(result.code == 0 and vim.json.decode(result.stdout).indexed == 1, 'packaged inference: ' .. result.stderr)
      else
        count = count + 1
      end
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
    if mode == 'disabled' then
      check(registry.get('hook.after_tool.related') == nil, 'disabled related has no subscriber')
      check(registry.get('tool.show_chart') == nil, 'disabled chartifier has no tool')
      check(registry.get('tool.show_diagram') == nil, 'disabled diagrams has no tool')
      check(registry.get('fn.renamer_excerpt') == nil, 'disabled renamer has no function')
      check(vim.fn.exists(':StrapsRenameAuto') == 0, 'disabled renamer has no command')
      local automatic = vim.tbl_filter(function(item) return item.group_name == 'straps_renamer_auto' end,
        vim.api.nvim_get_autocmds({ event = 'User', pattern = 'StrapsRunStart' }))
      check(#automatic == 0, 'disabled renamer has no run-start autocmd')
    else
      check(registry.get('hook.after_tool.related') ~= nil, 'related subscriber registered')
      check(require('straps_related').config().limit == 5, 'related plugin defaults to five suggestions')
      check(registry.get('tool.show_chart') ~= nil, 'chartifier tool registered')
      check(registry.get('tool.show_diagram') ~= nil, 'diagrams tool registered')
      check(registry.get('fn.renamer_excerpt') ~= nil, 'renamer function registered')
      check(require('straps_renamer').config.auto.enabled == true, 'automatic renaming enabled by default')
    end
    check(vim.fn.exists(':StrapsRenderRefresh') == (mode == 'disabled' and 0 or 2), 'renderer follows suite settings')
    if vim.env.STRAPS_SUITE_STARTUP_NVIM and mode == 'defaults' then
      local buf = vim.api.nvim_create_buf(false, true)
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, { '%%[straps:assistant]%%', '**hello**' })
      vim.bo[buf].filetype = 'straps'
      check(vim.wait(1000, function()
        local ns = vim.api.nvim_get_namespaces()['straps-render:markdown']
        if not ns then return false end
        for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })) do
          if mark[2] == 1 and mark[3] == 2 and mark[4].hl_group == 'StrapsRenderBold' then return true end
        end
        return false
      end), 'renderer decorates the assistant message')
    end
    check(vim.fn.filereadable(vim.fn.stdpath('config') .. '/lazy-lock.json') == 0, 'no lazy lock file written')
    print('SUITE_STARTUP_ASSERTIONS=' .. count)
  end, debug.traceback)
  if not ok then io.stderr:write(err .. '\n'); vim.cmd('cquit 1') end
  vim.cmd('qa!')
end) })
