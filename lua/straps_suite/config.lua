local M = {}

M.modules = {
  { 'divergent', 'straps-divergent' },
  { 'org', 'straps-org' },
  { 'exoskeleton', 'straps_collab' },
  { 'chartifier', 'straps_chartifier' },
  { 'diagrams', 'straps_diagrams' },
  { 'tables', 'straps_tables' },
  { 'buff', 'straps-buff' },
  { 'kagi', 'straps_kagi' },
  { 'renamer', 'straps_renamer' },
  { 'messenger', 'straps_messenger' },
  { 'management', 'straps_management' },
  { 'render', 'straps-render' },
  { 'eyecandy', 'straps_eyecandy' },
  { 'everything', 'straps_everything' },
  { 'precedent', 'straps_precedent' },
  { 'brief', 'straps_brief' },
  { 'recipes', 'straps_recipes' },
  { 'related', 'straps_related' },
  { 'classifier', 'straps_classifier' },
}

local function semantic_defaults()
  local dir = vim.fn.stdpath('data') .. '/straps-related'
  return { helper = dir .. '/straps-semantic', model = dir .. '/model.onnx', tokenizer = dir .. '/tokenizer.json' }
end

local sonnet, luna = 'claude-sonnet-5-6', 'gpt-6-luna'

function M.resolve(opts)
  assert(opts == nil or type(opts) == 'table', 'straps-suite: options must be a table')
  opts = opts or {}
  local allowed = { core = true, extensions = true, browser = true, keymaps = true, attention = true }
  for key in pairs(opts) do assert(allowed[key], 'straps-suite: unknown option ' .. tostring(key)) end
  for _, key in ipairs({ 'core', 'extensions', 'browser' }) do
    assert(opts[key] == nil or type(opts[key]) == 'table', 'straps-suite: ' .. key .. ' must be a table')
  end
  assert(opts.attention == nil or type(opts.attention) == 'boolean', 'straps-suite: attention must be boolean')
  assert(opts.keymaps == nil or opts.keymaps == false or type(opts.keymaps) == 'string' and opts.keymaps ~= '',
    'straps-suite: keymaps must be false or a nonempty prefix')
  local cfg = {
    core = { max_spawn_depth = 4, compact_keep_turns = 2,
      context_management = { enabled = false, mode = 'mechanical', trigger = 0.85, target = 0.7, keep_turns = 2,
        reserve_tokens = 4096, minimum_savings = 128, idle_compaction = false } },
    extensions = { divergent = {}, chartifier = {}, diagrams = {}, tables = {}, buff = {}, kagi = {}, org = {},
      exoskeleton = { assessment = { openai = { model = 'gpt-6.1-sol', effort = 'low' },
        anthropic = { model = sonnet }, llamacpp = { model = 'session' } } },
      messenger = { session_sync = true, inbound_sessions = true },
      management = { auto_check = false },
      render = {},
      eyecandy = vim.tbl_get(opts, 'extensions', 'render') ~= false and { critter = true } or false,
      everything = {},
      precedent = { model = 'session' },
      brief = { models = { openai = luna, anthropic = sonnet, llamacpp = 'session' } },
      recipes = {}, related = { semantic = semantic_defaults() },
      renamer = { auto = { enabled = true }, openai_model = luna, anthropic_model = sonnet, codex_model = 'session',
        llamacpp_model = 'session' },
      classifier = { models = { typesafe = 'jev-latest', openai = luna, anthropic = sonnet },
        best_effort = { enabled = true, acknowledge_risk = true, disclosure_approved = true, auto = true } } },
    browser = {}, keymaps = '<leader>t', attention = true,
  }
  for key, value in pairs(opts.extensions or {}) do
    assert(cfg.extensions[key] ~= nil, 'straps-suite: unknown extension ' .. tostring(key))
    assert(value == false or type(value) == 'table', 'straps-suite: extension ' .. key .. ' must be false or a table')
  end
  cfg = vim.tbl_deep_extend('force', cfg, vim.deepcopy(opts))
  local messenger = cfg.extensions.messenger
  if messenger then
    messenger.agent_drafts = nil
    messenger.agent_messages = nil
  end
  if cfg.extensions.related and cfg.extensions.related.semantic == false then cfg.extensions.related.semantic = nil end
  assert(cfg.extensions.buff ~= false or next(cfg.browser) == nil, 'straps-suite: browser settings require the Buff extension')
  assert(cfg.extensions.eyecandy == false or cfg.extensions.render ~= false, 'straps-suite: EyeCandy requires render')
  return cfg
end

return M
