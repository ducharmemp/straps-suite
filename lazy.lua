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
    { 'ducharmemp/straps-render.nvim', commit = '1d1118eefdf1fa7a39f8b92329bc162561d799a4' },
    'ducharmemp/straps-eyecandy',
    'ducharmemp/straps-everything',
    'ducharmemp/straps-precedent',
    'ducharmemp/straps-recipes',
    { 'ducharmemp/straps-related', commit = '962ef0f54e9dc4690e0d69bc6f35fd77bd7f3012' },
    'ducharmemp/straps-classifier',
  },
  init = function(plugin)
    vim.opt.runtimepath:prepend(plugin.dir)
    require('straps_suite').prepare(require('lazy.core.plugin').values(plugin, 'opts', false))
  end,
  config = function(_, opts) require('straps_suite').setup(opts) end,
}
