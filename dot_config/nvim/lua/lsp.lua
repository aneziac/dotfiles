vim.pack.add({
  { src = 'https://github.com/neovim/nvim-lspconfig' },
  { src = 'https://github.com/j-hui/fidget.nvim' },
  { src = 'https://github.com/tpope/vim-sleuth' },
  { src = 'https://github.com/mfussenegger/nvim-jdtls' },
})

require('fidget').setup({})

-- LSP keymaps on attach
vim.api.nvim_create_autocmd('LspAttach', {
  callback = function(event)
    local map = function(keys, func, desc, mode)
      vim.keymap.set(mode or 'n', keys, func, { buffer = event.buf, desc = desc })
    end

    map('gd', vim.lsp.buf.definition, 'Goto Definition')
    map('gr', vim.lsp.buf.references, 'Goto References')
    map('gI', vim.lsp.buf.implementation, 'Goto Implementation')
    map('gD', vim.lsp.buf.declaration, 'Goto Declaration')
    map('K', vim.lsp.buf.hover, 'Hover')
    map('<leader>rn', vim.lsp.buf.rename, 'Rename')
    map('<leader>ca', vim.lsp.buf.code_action, 'Code Action', { 'n', 'x' })
    map('<leader>th', function()
      vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = event.buf }))
    end, 'Toggle Inlay Hints')
  end,
})

local lsps = {
  { 'rust_analyzer' }, -- rust
  { 'pyright' },       -- python
  { 'ts_ls' },         -- typescript
  { 'clangd' },        -- c/cpp
  { 'gopls' },         -- golang
  { 'solidity_ls' },   -- solidity
  { 'jdtls'},          -- java
  { 'julials' },       -- julia
  {                    -- lua
    'lua_ls', {
      settings = {
        Lua = {
          diagnostics = { globals = { 'vim' } },
        },
      },
    }
  },
  {                    -- typst
    'tinymist', {
      settings = {
        formatterMode = 'typstyle',
        exportPdf = 'onType',
        semanticTokens = 'disable',
      },
    }
  },
  {
    'matlab_ls', {
      settings = {
        MATLAB = {
          installPath = '/Applications/MATLAB_R2026b.app'
        }
      }
    }
  },
}

for _, lsp in pairs(lsps) do
    local name, config = lsp[1], lsp[2]
    if config then
        vim.lsp.config(name, config)
    end
    vim.lsp.enable(name)
end
