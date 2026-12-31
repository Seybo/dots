-- Disable macro recording without swallowing the next key. Bufkill maps qq.
vim.keymap.set('n', 'q', '<Nop>')
vim.keymap.set('n', 'q:', 'q:', { desc = 'Command history' })
vim.keymap.set({ 'n', 'v' }, 'Q', ':qa<cr>', { silent = true })

-- -- [[ Navigation }} -- --
vim.keymap.set('n', 'j', 'gj', { silent = true })
vim.keymap.set('n', 'k', 'gk', { silent = true })

-- -- [[ Search }} -- --
vim.keymap.set('n', '*', '<Cmd>keepjumps normal! mi*`i<cr>', {
  desc = '[ Search ] Dont jump to next search result on * (search word under cursor)',
})

-- -- [[ Copy/Paste ]] -- --
-- makes sense only if not used set clipboard=unnamedplus
vim.keymap.set('v', '<a-y>', '"+y', { desc = '[ Copy/Paste ] Copy to system clipboard' })
vim.keymap.set('v', '<a-d>', '"+d', { desc = '[ Copy/Paste ] Cut to system clipboard' })
vim.keymap.set('v', '<a-p>', '"+p', { desc = '[ Copy/Paste ] Paste from system clipboard' })
vim.keymap.set('n', '<a-y><a-y>', '"+yy', { desc = '[ Copy/Paste ] Copy the line to system clipboard' })
vim.keymap.set('n', '<a-d><a-d>', '"+dd', { desc = '[ Copy/Paste ] Cut the line to system clipboard' })
vim.keymap.set('n', '<a-p>', '"+p', { desc = '[ Copy/Paste ] Paste from system clipboard' })
vim.keymap.set('v', '<a-.>', ":t'><cr>", { desc = '[ Copy/Paste ] Duplicate visual selection' })

-- -- [[ Selection ]] -- --
vim.keymap.set('n', '<c-a><c-a>', 'ggVG<cr>', { desc = '[ Selection ] Select all' })
vim.keymap.set('n', '<esc>', ':noh<cr>', { desc = '[ Selection ] Deselect all' })
-- -- [[ Edit ]] -- --
vim.keymap.set('n', '<a-s>', ':w<cr>', { desc = '[ Edit ] Save file' })
vim.keymap.set('n', '<a-j>', ':m .+1<cr>==', { desc = '[ Edit ] Move line under cursor down' })
vim.keymap.set('n', '<a-k>', ':m .-2<cr>==', { desc = '[ Edit ] Move line under cursor up' })
vim.keymap.set('v', '<a-j>', ":m '>+1<cr>gv=gv", { desc = '[ Edit ] Move lines selection down' })
vim.keymap.set('v', '<a-k>', ":m '<-2<cr>gv=gv", { desc = '[ Edit ] Move lines selection up' })
vim.keymap.set('n', '<a-l>', '>>', { desc = '[ Edit ] Indent line under cursor right' })
vim.keymap.set('n', '<a-h>', '<<', { desc = '[ Edit ] Indent line under cursor left' })
vim.keymap.set('v', '<a-l>', '>gv', { desc = '[ Edit ] Indent lines selection right' })
vim.keymap.set('v', '<a-h>', '<gv', { desc = '[ Edit ] Indent lines selection left' })

-- -- [[ Tabs ]] -- --
vim.keymap.set('n', '<a-t><a-c>', ':tabnew<CR>', { desc = '[ Tabs ] New tab' })
vim.keymap.set('n', '<a-t><a-x>', ':tabclose<CR>', { desc = '[ Tabs ] Close tab' })
vim.keymap.set('n', '<pageup>', ':tabprevious<CR>', { desc = '[ Tabs ] Prev tab' })
vim.keymap.set('n', '<pagedown>', ':tabnext<CR>', { desc = '[ Tabs ] Next tab' })

-- -- [[ Windows ]] -- --
vim.keymap.set('n', 'sp', ':sp<CR>', { silent = true }) -- split horizontal
vim.keymap.set('n', 'sv', ':vsp<CR>', { silent = true }) -- split vertical
vim.keymap.set('n', 'so', ':only<CR>', { silent = true }) -- leave only current window
vim.keymap.set('n', 'sq', ':close<CR>', { silent = true }) -- close window
vim.keymap.set('n', 'sh', '<c-w>h', { silent = true }) -- switch to left
vim.keymap.set('n', 'sl', '<c-w>l', { silent = true }) -- switch to right
vim.keymap.set('n', 'sj', '<c-w>j', { silent = true }) -- switch to down
vim.keymap.set('n', 'sk', '<c-w>k', { silent = true }) -- switch to up
vim.keymap.set('n', 'st', '<c-w><c-w>', { silent = true }) -- switch between recent
vim.keymap.set('n', 'smm', '<c-w>_', { silent = true }) -- maximize current
vim.keymap.set('n', 'smj', '<c-w>j<c-w>_', { silent = true }) -- maximize bottom
vim.keymap.set('n', 'smk', '<c-w>k<c-w>_', { silent = true }) -- maximize up
vim.keymap.set('n', 'sd', '<c-w>=', { silent = true }) -- revert maximize (d - default)
vim.keymap.set('n', 'sr', '<c-w>r', { silent = true }) -- rotate
vim.keymap.set('n', 'sH', '<c-w>H', { silent = true }) -- horizontal => vertical
vim.keymap.set('n', 'sK', '<c-w>K', { silent = true }) -- vertical => horizontal

vim.keymap.set('n', '<S-right>', function() vim.cmd('vertical resize +' .. 5) end, { silent = true })
vim.keymap.set('n', '<S-left>', function() vim.cmd('vertical resize -' .. 5) end, { silent = true })
vim.keymap.set('n', '<S-up>', function() vim.cmd('resize +' .. 3) end, { silent = true })
vim.keymap.set('n', '<S-down>', function() vim.cmd('resize -' .. 3) end, { silent = true })

-- -- [[ Files ]] -- --

vim.keymap.set('n', '<leader>pa', ":let @+ = expand('%:p')<cr>", { desc = '[ Files ] Copy absolute path', silent = true })
vim.keymap.set('n', '<leader>pc', function()
  local location = string.format('%s:%d', vim.fn.expand('%:p'), vim.fn.line('.'))
  vim.fn.setreg('+', location)
  vim.api.nvim_echo({ { 'Copied' } }, false, {})
end, { desc = '[ Files ] Copy absolute path with cursor line', silent = true })
vim.keymap.set('n', '<leader>pr', ":let @+ = expand('%:.')<cr>", { desc = '[ Files ] Copy relative path', silent = true })
vim.keymap.set('v', '<leader>pf', ":let @+ = expand('%:t')<cr>", { desc = '[ Files ] Copy filename', silent = true })
vim.keymap.set('n', '<leader>pd', ":let @+ = fnamemodify(expand('%:p:h'), ':t')<cr>", { desc = '[ Files ] Copy file parent dir', silent = true })

-- -- [[ Theme ]] -- --
vim.keymap.set('n', '<leader>tr', function()
  dofile(vim.env.STOW_DIR .. '/themes/active/nvim.lua')
end, { desc = '[ Theme ] Reload' })

-- -- [[ Misc ]] -- --

vim.keymap.set('n', '<a-n><a-n>', ':set nornu<CR>', { silent = true }) -- absolute line numbers
vim.keymap.set('n', '<a-n><a-r>', ':set rnu<CR>', { silent = true }) -- relative line numbers
vim.keymap.set('n', '<a-r><a-r>', ':%s/', { silent = true }) -- replace text
vim.keymap.set('n', '<a-r><a-w>', ':%s/<C-r><C-w>/', { silent = true }) -- replace word under cursor
-- replace selection
vim.keymap.set('v', '<a-r><a-w>', "\"sy:%s/<C-r>=substitute(@s, '\\n', '', 'g')<cr>/", { silent = true })
vim.keymap.set('n', '<a-f><a-f>', ':b#<CR>', { silent = true }) -- swetch between last two buffers
