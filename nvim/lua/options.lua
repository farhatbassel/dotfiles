-- [[ Setting options ]]
-- See `:help vim.opt`
-- NOTE: You can change these options as you wish!
--  For more options, you can see `:help option-list`

-- Make line numbers default
vim.opt.number = true
-- You can also add relative line numbers, for help with jumping.
--  Experiment for yourself to see if you like it!
vim.opt.relativenumber = true

-- Enable mouse mode, can be useful for resizing splits for example!
vim.opt.mouse = 'a'

-- Don't show the mode, since it's already in status line
vim.opt.showmode = false

-- Sync clipboard between OS and Neovim.
--  Remove this option if you want your OS clipboard to remain independent.
--  See `:help 'clipboard'`
-- vim.opt.clipboard = 'unnamedplus'

-- Enable break indent
vim.opt.breakindent = true

-- Save undo history
vim.opt.undofile = true

-- Case-insensitive searching UNLESS \C or capital in search
vim.opt.ignorecase = true
vim.opt.smartcase = true

-- Keep signcolumn on by default
vim.opt.signcolumn = 'yes'

-- Decrease update time
vim.opt.updatetime = 250
vim.opt.timeoutlen = 300

-- Configure how new splits should be opened
vim.opt.splitright = true
vim.opt.splitbelow = true

-- Sets how neovim will display certain whitespace in the editor.
--  See `:help 'list'`
--  and `:help 'listchars'`
vim.opt.list = true
vim.opt.listchars = { tab = '» ', trail = '·', nbsp = '␣' }

-- Preview substitutions live, as you type!
vim.opt.inccommand = 'split'

-- Show which line your cursor is on
vim.opt.cursorline = true

-- Minimal number of screen lines to keep above and below the cursor.
vim.opt.scrolloff = 10

-- Treesitter-based folding, all folds open by default
vim.opt.foldmethod = 'expr'
vim.opt.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
vim.opt.foldlevelstart = 99

vim.diagnostic.config {
  virtual_text = {
    source = 'if_many',
    spacing = 2,
    current_line = false,
  },
  virtual_lines = { current_line = true },
  signs = true,
  underline = true,
  update_in_insert = false,
  severity_sort = true,
  float = {
    border = 'rounded',
    source = true,
  },
}

-- Run eslint --fix first, then the formatter, so the two never race on save
vim.api.nvim_create_autocmd('BufWritePre', {
  group = vim.api.nvim_create_augroup('FixAndFormatOnSave', { clear = true }),
  callback = function(args)
    local ft = vim.bo[args.buf].filetype
    local eslint_fts = { typescript = true, typescriptreact = true, javascript = true, javascriptreact = true }
    local format_fts = { typescript = true, javascript = true, html = true, lua = true, css = true, scss = true }

    if eslint_fts[ft] then
      if vim.fn.exists ':LspEslintFixAll' == 2 then
        vim.cmd 'LspEslintFixAll'
      elseif vim.fn.exists ':EslintFixAll' == 2 then
        vim.cmd 'EslintFixAll'
      end
    end

    if format_fts[ft] then
      require('conform').format { bufnr = args.buf, timeout_ms = 3000, lsp_format = 'fallback' }
    elseif vim.bo[args.buf].buftype == '' and ft ~= 'markdown' then
      -- Everything else just gets trailing whitespace trimmed (markdown uses it for line breaks)
      require('conform').format { bufnr = args.buf, formatters = { 'trim_whitespace' }, lsp_format = 'never' }
    end
  end,
})

vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('SpellMarkdown', { clear = true }),
  pattern = 'markdown',
  callback = function()
    vim.opt_local.spell = true
  end,
})

-- vim: ts=2 sts=2 sw=2 et
