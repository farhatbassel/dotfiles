-- [[ Basic Keymaps ]]
--  See `:help vim.keymap.set()`

-- Set highlight on search, but clear on pressing <Esc> in normal mode
vim.opt.hlsearch = true
vim.keymap.set('n', '<Esc>', '<cmd>nohlsearch<CR>')

-- Diagnostic keymaps
vim.keymap.set('n', '<leader>e', vim.diagnostic.open_float, { desc = 'Show diagnostic [E]rror messages' })
vim.keymap.set('n', '<leader>q', function()
  local qf_exists = false
  for _, win in pairs(vim.fn.getwininfo()) do
    if win['quickfix'] == 1 then
      qf_exists = true
    end
  end
  if qf_exists == true then
    vim.cmd 'cclose'
    return
  end
  if not vim.tbl_isempty(vim.fn.getqflist()) then
    vim.cmd 'copen'
  end
end, { desc = 'Open diagnostic [Q]uickfix list' })

-- Exit terminal mode in the builtin terminal with a shortcut that is a bit easier
-- for people to discover. Otherwise, you normally need to press <C-\><C-n>, which
-- is not what someone will guess without a bit more experience.
--
-- NOTE: This won't work in all terminal emulators/tmux/etc. Try your own mapping
-- or just use <C-\><C-n> to exit terminal mode
vim.keymap.set('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })

-- TIP: Disable arrow keys in normal mode
-- vim.keymap.set('n', '<left>', '<cmd>echo "Use h to move!!"<CR>')
-- vim.keymap.set('n', '<right>', '<cmd>echo "Use l to move!!"<CR>')
-- vim.keymap.set('n', '<up>', '<cmd>echo "Use k to move!!"<CR>')
-- vim.keymap.set('n', '<down>', '<cmd>echo "Use j to move!!"<CR>')

-- Keybinds to make split navigation easier.
--  Use CTRL+<hjkl> to switch between windows
--
--  See `:help wincmd` for a list of all window commands
vim.keymap.set('n', '<C-h>', '<C-w><C-h>', { desc = 'Move focus to the left window' })
vim.keymap.set('n', '<C-l>', '<C-w><C-l>', { desc = 'Move focus to the right window' })
vim.keymap.set('n', '<C-j>', '<C-w><C-j>', { desc = 'Move focus to the lower window' })
vim.keymap.set('n', '<C-k>', '<C-w><C-k>', { desc = 'Move focus to the upper window' })

vim.keymap.set('n', '-', '<cmd>Oil<CR>', { desc = 'File tree' })

vim.keymap.set('v', 'J', ":m '>+1<CR>gv=gv", { desc = 'Move down' })
vim.keymap.set('v', 'K', ":m '<-2<CR>gv=gv", { desc = 'Move up' })

vim.keymap.set('n', 'J', 'mzJ`z', { desc = 'Bring Up' })
vim.keymap.set('n', '<C-d>', '<C-d>zz')
vim.keymap.set('n', '<C-u>', '<C-u>zz')
vim.keymap.set('n', 'n', 'nzzzv')
vim.keymap.set('n', 'N', 'Nzzzv')

-- greatest remap ever
vim.keymap.set('x', '<leader>p', [["_dP]], { desc = '[P]aste keeping yanked' })

-- next greatest remap ever : asbjornHaland
vim.keymap.set({ 'n', 'v' }, '<leader>y', [["+y]], { desc = '[Y]ank into Clipboard' })
vim.keymap.set('n', '<leader>Y', [["+Y]], { desc = '[Y]ank line to Clipboard' })

vim.keymap.set({ 'n', 'v' }, '<leader>d', [["_d]], { desc = '[D]elete into Clipboard' })

vim.keymap.set('i', '<C-c>', '<Esc>', { desc = '[E]sc' })

vim.keymap.set('n', 'Q', '<nop>')
vim.keymap.set('n', '<leader>f', function()
  require('conform').format { async = true, lsp_format = 'fallback' }
end, { desc = '[F]ormat' })

vim.keymap.set('n', '<C-n>', '<cmd>cnext<CR>zz')
vim.keymap.set('n', '<C-p>', '<cmd>cprev<CR>zz')
vim.keymap.set('n', '<leader>L', function()
  require('custom.checks').lint()
end, { desc = 'Project [L]int -> Trouble' })
vim.keymap.set('n', '<leader>lq', function()
  require('custom.checks').toggle 'lint'
end, { desc = 'Toggle project lint list (Trouble)' })
vim.keymap.set('n', '<leader>M', function()
  require('custom.checks').build()
end, { desc = 'Project build ([M]ake) -> Trouble' })
vim.keymap.set('n', '<leader>lm', function()
  require('custom.checks').toggle 'build'
end, { desc = 'Toggle project build list (Trouble)' })
vim.api.nvim_create_user_command('LintStop', function()
  require('custom.checks').stop 'lint'
end, { desc = 'Stop project lint (kill run + re-lint on save)' })
vim.api.nvim_create_user_command('LintFresh', function()
  require('custom.checks').lint { fresh = true }
end, { desc = 'Project lint ignoring the ESLint cache' })
vim.api.nvim_create_user_command('BuildStop', function()
  require('custom.checks').stop 'build'
end, { desc = 'Stop project build' })
vim.keymap.set('n', '<leader>k', '<cmd>lnext<CR>zz')
vim.keymap.set('n', '<leader>j', '<cmd>lprev<CR>zz')

vim.keymap.set('n', '<leader>ra', [[:%s/\<<C-r><C-w>\>/<C-r><C-w>/gI<Left><Left><Left>]], { desc = '[R]ename [A]ll in file' })
vim.keymap.set('n', '<leader>x', '<cmd>!chmod +x %<CR>', { silent = true, desc = 'Make e[X]ecutable' })

vim.keymap.set('n', '<leader>db', ':DBUI<CR>', { silent = true, desc = 'Open [D]ata[B]ase UI' })

vim.g.ftplugin_sql_omni_key = '<C-J>'

vim.keymap.set('n', '<leader>cr', '<cmd>lsp restart<CR>', { desc = '[C]ode: [R]estart LSP clients' })

vim.keymap.set('n', '<leader>so', function()
  vim.cmd 'so'
end, { desc = '[S]ource current file' })
-- [[ Basic Autocommands ]]
--  See `:help lua-guide-autocommands`

-- Highlight when yanking (copying) text
--  Try it with `yap` in normal mode
--  See `:help vim.highlight.on_yank()`
vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight when yanking (copying) text',
  group = vim.api.nvim_create_augroup('kickstart-highlight-yank', { clear = true }),
  callback = function()
    vim.hl.on_yank()
  end,
})

-- vim: ts=2 sts=2 sw=2 et
