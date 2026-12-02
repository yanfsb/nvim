-- Center the focused editing window with side padding for ultrawide displays.
return {
  {
    'shortcuts/no-neck-pain.nvim',
    version = '*',
    cmd = { 'NoNeckPain' },
    opts = {
      width = 120,
      mappings = { enabled = false },
      autocmds = {
        enableOnVimEnter = false,
        enableOnTabEnter = false,
      },
      buffers = {
        scratchPad = { enabled = false },
      },
    },
    keys = {
      {
        '<leader>uN',
        '<cmd>NoNeckPain<cr>',
        desc = 'Toggle centered editor column',
      },
    },
  },
}
