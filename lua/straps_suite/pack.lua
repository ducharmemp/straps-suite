local M = {}
local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h:h')

function M.setup(opts)
  local dependencies = {}
  for _, dep in ipairs(dofile(root .. '/lazy.lua').dependencies) do
    local spec = type(dep) == 'string' and { dep } or dep
    dependencies[#dependencies + 1] = { src = 'https://github.com/' .. spec[1], version = spec.commit }
  end
  vim.pack.add(dependencies, { load = false })
  local suite = require('straps_suite')
  suite.prepare(opts)
  return suite.setup(opts)
end

return M
