return {
  'ducharmemp/straps-suite',
  lazy = false,
  dependencies = {
    'ducharmemp/straps',
    'ducharmemp/straps-divergent',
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
    { 'ducharmemp/straps-render.nvim', commit = '9b92af970038fb52dde7d091ed0fd9eb3eafd465' },
    'ducharmemp/straps-eyecandy',
    'ducharmemp/straps-recipes',
    { 'ducharmemp/straps-related', commit = 'fe5e7acde956f42920bc1ad4c6bfc7df71929cd5' },
    'ducharmemp/straps-classifier',
  },
  init = function(plugin)
    vim.opt.runtimepath:prepend(plugin.dir)
    require('straps_suite').prepare(require('lazy.core.plugin').values(plugin, 'opts', false))
  end,
  config = function(_, opts) require('straps_suite').setup(opts) end,
}
