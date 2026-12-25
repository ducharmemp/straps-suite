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
    { 'ducharmemp/straps-render.nvim', commit = '9cc70c902d59dc77f081224ce83e5af65fee2bdb' },
    'ducharmemp/straps-eyecandy',
    'ducharmemp/straps-everything',
    'ducharmemp/straps-precedent',
    'ducharmemp/straps-recipes',
    { 'ducharmemp/straps-related', commit = '77ce67229a8d659d2348c42204877f4e19dc556f' },
    'ducharmemp/straps-classifier',
  },
  init = function(plugin)
    vim.opt.runtimepath:prepend(plugin.dir)
    require('straps_suite').prepare(require('lazy.core.plugin').values(plugin, 'opts', false))
  end,
  config = function(_, opts) require('straps_suite').setup(opts) end,
}
