-- Run with: nvim --headless -u NONE -i NONE -l tests/tab_buffers.lua
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.o.swapfile = false

local options
package.loaded.bufferline = {
  setup = function(config)
    options = config.options
  end,
}
require('plugins.bufferline')[1].config()
require 'core.keymaps'

local function edit(name)
  vim.cmd.edit(name)
  return vim.api.nvim_get_current_buf()
end

local function cycle(key, expected, message)
  vim.api.nvim_feedkeys(vim.keycode(key), 'x', false)
  assert(vim.api.nvim_get_current_buf() == expected, message)
end

local first = edit 'workspace-one-first.txt'
local second = edit 'workspace-one-second.txt'
local background = vim.fn.bufadd 'background-only.txt'
vim.bo[background].buflisted = true
vim.fn.bufload(background)
assert(vim.fn.buflisted(background) == 1, 'test must include a listed background buffer')

cycle('<Tab>', first, 'Tab should wrap to the first open file, ignoring background buffers')
cycle('<S-Tab>', second, 'Shift+Tab should wrap to the last open file, ignoring background buffers')
assert(not options.custom_filter(background), 'Bufferline should also hide background buffers')
assert(options.numbers { id = second } == '2', 'Bufferline numbering should match the cycle order')

local preview = vim.fn.bufadd 'preview-only.txt'
vim.bo[preview].buflisted = true
local float = vim.api.nvim_open_win(preview, true, { relative = 'editor', width = 10, height = 1, row = 0, col = 0 })
vim.api.nvim_win_close(float, true)
assert(not options.custom_filter(preview), 'Opening a floating preview should not add it to the tab')

vim.cmd.tabnew()
local other = edit 'workspace-two.txt'
cycle('<Tab>', other, 'Tab should stay put when the current tab has just one file')
cycle('<S-Tab>', other, 'Shift+Tab should stay put when the current tab has just one file')
assert(not options.custom_filter(first), 'Bufferline should hide files from the other tab')

vim.cmd.tabprevious()
cycle('<Tab>', first, 'Tab should cycle only among files from the current tab')
vim.bo[first].buflisted = false
vim.api.nvim_set_current_buf(second)
cycle('<S-Tab>', second, 'Shift+Tab should skip a file that is no longer listed')
assert(not options.custom_filter(first), 'Bufferline should hide files that are no longer listed')
assert(options.numbers { id = second } == '1', 'Bufferline should renumber the remaining files')

vim.cmd 'tab split'
assert(
  vim.wait(100, function()
    return options.custom_filter(second)
  end),
  'A file opened with :tab split should also belong to the new tab'
)
local focused = vim.api.nvim_get_current_win()
local split_buf = vim.fn.bufadd 'workspace-three-split.txt'
vim.bo[split_buf].buflisted = true
vim.api.nvim_open_win(split_buf, false, { split = 'right' })
assert(vim.api.nvim_get_current_win() == focused, 'test split must not steal focus')
cycle('<Tab>', split_buf, 'Tab should start from the focused file even after an inactive split opens')

local system = vim.system
vim.system = function()
  return {
    wait = function()
      return { code = 0, stdout = '?? explicitly-opened.txt\n' }
    end,
  }
end
require('core.git').open_all_modified()
vim.system = system
local explicit = vim.fn.bufnr 'explicitly-opened.txt'
cycle('<Tab>', explicit, 'Files explicitly opened by Git Open All should be in the current tab')
assert(options.custom_filter(explicit), 'Bufferline should show files explicitly opened by Git Open All')

print 'tab buffer regression tests passed'
