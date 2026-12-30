return {
  'ducharmemp/straps-suite',
  lazy = false,
  dependencies = {
    'ducharmemp/straps',
    'ducharmemp/straps-divergent',
    'ducharmemp/straps-org',
    'ducharmemp/straps-exoskeleton',
    'ducharmemp/straps-chartifier',
    'ducharmemp/straps-diagrams',
    'ducharmemp/straps-tables',
    { 'ducharmemp/buff.nvim', commit = 'f1bdd8eb5930eade7de888ae3431eafd0ad126b7' },
    'ducharmemp/straps-buff',
    'ducharmemp/straps-kagi',
    'ducharmemp/straps-renamer',
    'ducharmemp/straps-messaging',
    'ducharmemp/straps-management',
    { 'ducharmemp/straps-render.nvim', commit = 'aac356a38a7875389231b7e453b30acb9423f00f' },
    'ducharmemp/straps-eyecandy',
    'ducharmemp/straps-everything',
    'ducharmemp/straps-precedent',
    'ducharmemp/straps-brief',
    'ducharmemp/straps-recipes',
    { 'ducharmemp/straps-related', commit = '49d86ee048c16c75e0ffcbc4fb811004a82a44a0' },
    'ducharmemp/straps-classifier',
  },
  init = function(plugin)
    vim.opt.runtimepath:prepend(plugin.dir)
    require('straps_suite').prepare(require('lazy.core.plugin').values(plugin, 'opts', false))
  end,
  config = function(_, opts) require('straps_suite').setup(opts) end,
}
