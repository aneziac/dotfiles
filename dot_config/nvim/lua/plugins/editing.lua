vim.pack.add({
  { src = 'https://github.com/folke/sidekick.nvim' },
  { src = 'https://github.com/folke/snacks.nvim' },
  { src = 'https://github.com/saghen/blink.cmp' },
  { src = 'https://github.com/windwp/nvim-autopairs' },
  { src = 'https://github.com/kylechui/nvim-surround' },
  { src = 'https://github.com/nvim-mini/mini.nvim' },
})

-- Nvim surround
require('nvim-surround').setup({})

-- Autopairs
local npairs = require('nvim-autopairs')
local Rule = require('nvim-autopairs.rule')

npairs.setup({})

-- Split `$|$` onto three lines with the closing `$` in the same column as the
-- opening one and the cursor one shiftwidth deeper. Done by hand so it also
-- works in filetypes without a math-aware indentexpr (e.g. plaintex).
local function indent_to(width)
  if vim.bo.expandtab then return string.rep(' ', width) end
  local ts = vim.bo.tabstop
  return string.rep('\t', math.floor(width / ts)) .. string.rep(' ', width % ts)
end

function _G.__npairs_dollar_cr()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  local dollar_col = vim.fn.strdisplaywidth(line:sub(1, col - 1))
  local inner = indent_to(dollar_col + vim.fn.shiftwidth())
  vim.api.nvim_buf_set_lines(0, row - 1, row, true, {
    line:sub(1, col),
    inner,
    indent_to(dollar_col) .. line:sub(col + 1),
  })
  vim.api.nvim_win_set_cursor(0, { row + 1, #inner })
end

npairs.add_rule(Rule('$', '$', { 'typst', 'tex', 'plaintex', 'latex', 'markdown', 'quarto' })
  :with_move(function(opts) return opts.char == '$' end)
  :replace_map_cr(function() return '<C-g>u<CMD>lua _G.__npairs_dollar_cr()<CR>' end))

-- Mini
require('mini.ai').setup({
  n_lines = 500,
  custom_textobjects = {
    ['$'] = { '%$().-()%$' },
  },
})

-- Sidekick
vim.lsp.config('copilot', {})
vim.lsp.enable('copilot')
require('sidekick').setup({
  cli = {
    mux = {
      backend = "tmux",
      enabled = true,
    },
  },
})

vim.keymap.set('n', '<leader>aa', function() require('sidekick.cli').toggle() end, { desc = 'Sidekick Toggle' })
vim.keymap.set('n', '<leader>as', function() require('sidekick.cli').select() end, { desc = 'Select CLI Tool' })
vim.keymap.set({'n', 'x'}, '<leader>at', function() require('sidekick.cli').send({ msg = '{this}' }) end, { desc = 'Send This' })
vim.keymap.set('x', '<leader>av', function() require('sidekick.cli').send({ msg = '{selection}' }) end, { desc = 'Send Selection' })
vim.keymap.set('n', '<leader>af', function() require('sidekick.cli').send({ msg = '{file}' }) end, { desc = 'Send File' })

-- Blink
require('blink.cmp').setup({
  fuzzy = {
    implementation = "lua"
  },
  keymap = {
    ['<C-n>'] = { 'select_next', 'fallback' },
    ['<C-p>'] = { 'select_prev', 'fallback' },
    ['<C-y>'] = { 'accept', 'fallback' },
    ['<C-space>'] = { 'show', 'fallback' },
    ["<Tab>"] = {
      "snippet_forward",
      function() return require("sidekick").nes_jump_or_apply() end,
      function() return vim.lsp.inline_completion.get() end,
      "fallback",
    },
  },
  sources = {
    default = { 'lsp', 'path', 'buffer' },
  },
})

-- Snacks
local Snacks = require('snacks')
Snacks.setup({
  input = { enabled = true },
  explorer = { enabled = true },
  lazygit = { enabled = true },
  gh = { enabled = true },
  words = { enabled = true },
  indent = { enabled = true },
  quickfile = { enabled = true },
})

vim.keymap.set('n', '\\', function() Snacks.explorer() end, { desc = 'Explorer' })
vim.keymap.set('n', '<F1>', function() Snacks.explorer() end, { desc = 'Explorer' })
vim.keymap.set('n', '<leader>l', function() Snacks.lazygit() end, { desc = 'Lazygit' })
vim.keymap.set('n', '<leader>gi', function() Snacks.picker.gh_issue() end, { desc = "GitHub Issues (open)" })
vim.keymap.set('n', '<leader>gI', function() Snacks.picker.gh_issue({ state = "all" }) end, { desc = "GitHub Issues (all)" })
vim.keymap.set('n', '<leader>gp', function() Snacks.picker.gh_pr() end, { desc = "GitHub Pull Requests (open)" })
vim.keymap.set('n', '<leader>gP', function() Snacks.picker.gh_pr({ state = "all" }) end, { desc = "GitHub Pull Requests (all)" })
