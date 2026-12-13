return {
  -- Formatter: project-aware (biome → prettier)
  {
    'stevearc/conform.nvim',
    opts = function(_, opts)
      opts.formatters_by_ft = opts.formatters_by_ft or {}
      local detect = require('core.formatting-utils').detect_formatter
      opts.formatters_by_ft.markdown = function(bufnr)
        return detect(bufnr, {
          { files = { 'biome.json', 'biome.jsonc' }, formatters = { 'biome' } },
          {
            files = { '.prettierrc', '.prettierrc.json', '.prettierrc.js', '.prettierrc.yml', 'prettier.config.js', 'prettier.config.cjs' },
            formatters = { 'prettierd', 'prettier', stop_after_first = true },
          },
        }, {
          default = { 'prettierd', 'prettier', stop_after_first = true },
        })
      end
    end,
  },

  {
    'iamcco/markdown-preview.nvim',
    cmd = { 'MarkdownPreviewToggle', 'MarkdownPreview', 'MarkdownPreviewStop' },
    build = 'cd app && corepack yarn install --frozen-lockfile',
    init = function()
      vim.g.mkdp_filetypes = { 'markdown' }
    end,
    ft = { 'markdown' },
  },
  {
    'Kicamon/markdown-table-mode.nvim',
    ft = { 'markdown' },
    config = function()
      require('markdown-table-mode').setup()
    end,
  },
  -- Disabled: snacks.image handles inline markdown images (including Obsidian
  -- wikilinks in _Attachments/) so the two Kitty-graphics renderers don't conflict.
  {
    '3rd/image.nvim',
    enabled = false,
    build = false,
    ft = { 'markdown' },
    opts = {
      backend = 'kitty',
      processor = 'magick_cli',
      -- Prevent hijacking virtual buffers like mini.files previews (minifiles://*.jpg),
      -- which sets modifiable=false and crashes MiniFiles.synchronize() on refresh.
      hijack_file_patterns = {},
      integrations = {
        markdown = {
          enabled = true,
          only_render_image_at_cursor = false,
          only_render_image_at_cursor_mode = 'inline',
          floating_windows = false,
        },
      },
    },
  },
  {
    'MeanderingProgrammer/render-markdown.nvim',
    opts = {
      file_types = { 'markdown', 'Avante' },
    },
    ft = { 'markdown', 'Avante' },
    config = function(_, opts)
      require('render-markdown').setup(opts)
      vim.keymap.set('n', '<leader>mr', function()
        vim.cmd 'RenderMarkdown toggle'
      end, { desc = 'Toggle render-markdown' })
    end,
  },
  {
    'Thiago4532/mdmath.nvim',
    ft = 'markdown',
    build = function()
      require('mdmath.build').build_lazy()
    end,
    config = function()
      require('mdmath').setup {
        filetypes = { 'markdown' },
        preview = { auto = true },
      }
      vim.keymap.set('n', '<leader>mm', '<cmd>MdMathToggle<cr>', { desc = 'Toggle mdmath' })
    end,
  },
  -- {
  --   "OXY2DEV/markview.nvim",
  --   lazy = false,
  -- },
}
