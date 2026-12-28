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
    { 'ducharmemp/straps-render.nvim', commit = '6cb7192abe3c6095721bf8cfa26c60977dde3f24' },
    'ducharmemp/straps-eyecandy',
    'ducharmemp/straps-everything',
    'ducharmemp/straps-precedent',
    'ducharmemp/straps-brief',
    'ducharmemp/straps-recipes',
    { 'ducharmemp/straps-related', commit = '9b49dd3c6ead08dc5aa8dc74e543002981e16536' },
    'ducharmemp/straps-classifier',
  },
  init = function(plugin)
    vim.opt.runtimepath:prepend(plugin.dir)
    require('straps_suite').prepare(require('lazy.core.plugin').values(plugin, 'opts', false))
  end,
  config = function(_, opts) require('straps_suite').setup(opts) end,
}
