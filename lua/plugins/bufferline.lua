return {
  {
    'akinsho/bufferline.nvim',
    dependencies = 'kyazdani42/nvim-web-devicons',
    config = function()
      local status_ok, bufferline = pcall(require, 'bufferline')
      if not status_ok then
        return
      end

      vim.opt.termguicolors = true

      --- Constants for buffer management
      local INITIAL_BUFFER_INDEX = 1 -- Default active index when tab is created
      local MIN_BUFFER_INDEX = 1 -- Minimum valid buffer index (1-based indexing)

      -- Proper buffer-to-tab tracking using autocmds and persistent state

      --- @class TabBufferData
      --- @field buffers integer[] List of buffer numbers in this tab
      --- @field active_index integer Currently active buffer index (1-based)

      --- @class TabScopedBuffersModule
      --- @field tab_buffers table<integer, TabBufferData> Maps tab_id -> tab buffer data
      --- @field version integer Cache version for tracking changes
      local M = {}
      M.tab_buffers = {} -- Maps tab_id -> {buffers = {buf1, buf2, ...}, active_index = 1}
      M.version = 0

      --- Initialize tab buffer tracking for a given tabpage
      --- @param tabpage? integer Optional tabpage number (defaults to current tab)
      function M.init_tab(tabpage)
        tabpage = tabpage or vim.api.nvim_get_current_tabpage()
        if not M.tab_buffers[tabpage] then
          M.tab_buffers[tabpage] = {
            buffers = {},
            active_index = INITIAL_BUFFER_INDEX,
          }
        end
      end

      --- Check if a buffer is a real file buffer (not terminal, special buffer, etc.)
      --- @param bufnr integer Buffer number to check
      --- @return boolean True if buffer is a real file buffer
      function M.is_real_buffer(bufnr)
        if not vim.api.nvim_buf_is_valid(bufnr) or not vim.bo[bufnr].buflisted then
          return false
        end

        local buftype = vim.bo[bufnr].buftype
        local filetype = vim.bo[bufnr].filetype

        -- Exclude terminal, toggleterm, quickfix, help, and other special buffers
        if buftype == 'terminal' or filetype == 'toggleterm' or filetype == 'terminal' then
          return false
        end
        if buftype ~= '' and buftype ~= 'acwrite' then
          return false
        end

        -- Exclude unnamed buffers
        local name = vim.api.nvim_buf_get_name(bufnr)
        if name == '' then
          return false
        end

        return true
      end

      --- Add buffer to current tab if not already present
      --- @param bufnr? integer Buffer number to add (defaults to current buffer)
      --- @param tabpage? integer Tabpage number (defaults to current tab)
      function M.add_buffer_to_tab(bufnr, tabpage)
        tabpage = tabpage or vim.api.nvim_get_current_tabpage()
        bufnr = bufnr or vim.api.nvim_get_current_buf()

        M.init_tab(tabpage)

        if not M.is_real_buffer(bufnr) then
          return
        end

        local tab_data = M.tab_buffers[tabpage]
        local is_current = tabpage == vim.api.nvim_get_current_tabpage() and bufnr == vim.api.nvim_get_current_buf()

        for i, buf in ipairs(tab_data.buffers) do
          if buf == bufnr then
            if is_current then
              tab_data.active_index = i
            end
            return
          end
        end

        table.insert(tab_data.buffers, bufnr)
        M.version = M.version + 1
        if is_current then
          tab_data.active_index = #tab_data.buffers
        end
      end

      --- Get current tab's buffer list (automatically filters invalid buffers)
      --- @param tabpage? integer Tabpage number (defaults to current tab)
      --- @return integer[] List of valid buffer numbers in the tab
      function M.get_tab_buffers(tabpage)
        tabpage = tabpage or vim.api.nvim_get_current_tabpage()
        M.init_tab(tabpage)

        local tab_data = M.tab_buffers[tabpage]
        local valid_buffers = {}
        local active_index = 0

        for i, buf in ipairs(tab_data.buffers) do
          if M.is_real_buffer(buf) then
            table.insert(valid_buffers, buf)
            if i <= tab_data.active_index then
              active_index = #valid_buffers
            end
          end
        end

        if #valid_buffers ~= #tab_data.buffers then
          tab_data.buffers = valid_buffers
          tab_data.active_index = math.max(MIN_BUFFER_INDEX, active_index)
          M.version = M.version + 1
        end

        return tab_data.buffers
      end

      local function cycle_buffer(step)
        local tabpage = vim.api.nvim_get_current_tabpage()
        local buffers = M.get_tab_buffers(tabpage)
        if #buffers <= 1 then
          return
        end

        local current = vim.api.nvim_get_current_buf()
        local index = M.tab_buffers[tabpage].active_index
        for i, buf in ipairs(buffers) do
          if buf == current then
            index = i
            break
          end
        end

        vim.api.nvim_set_current_buf(buffers[(index - 1 + step) % #buffers + 1])
      end

      function M.next_buffer()
        cycle_buffer(1)
      end

      function M.prev_buffer()
        cycle_buffer(-1)
      end

      --- Switch to buffer by index in current tab
      --- @param index integer Buffer index (1-based) within current tab's buffer list
      function M.goto_buffer(index)
        local tabpage = vim.api.nvim_get_current_tabpage()
        local tab_buffers = M.get_tab_buffers(tabpage)

        if index >= MIN_BUFFER_INDEX and index <= #tab_buffers then
          local tab_data = M.tab_buffers[tabpage]
          tab_data.active_index = index
          vim.api.nvim_set_current_buf(tab_buffers[index])
        end
      end

      --- Remove buffer from tab's buffer list
      --- @param bufnr? integer Buffer number to remove (defaults to current buffer)
      --- @param tabpage? integer Tabpage number (defaults to current tab)
      function M.remove_buffer_from_tab(bufnr, tabpage)
        tabpage = tabpage or vim.api.nvim_get_current_tabpage()
        bufnr = bufnr or vim.api.nvim_get_current_buf()

        if not M.tab_buffers[tabpage] then
          return
        end

        local tab_data = M.tab_buffers[tabpage]
        for i, buf in ipairs(tab_data.buffers) do
          if buf == bufnr then
            table.remove(tab_data.buffers, i)
            M.version = M.version + 1
            if tab_data.active_index > i then
              tab_data.active_index = tab_data.active_index - 1
            elseif tab_data.active_index > #tab_data.buffers then
              tab_data.active_index = math.max(MIN_BUFFER_INDEX, #tab_data.buffers)
            end
            break
          end
        end
      end

      --- Close buffer in tab-aware way (switches to next buffer first, creates new if last)
      --- @param bufnr? integer Buffer number to close (defaults to current buffer)
      function M.close_buffer(bufnr)
        bufnr = bufnr or vim.api.nvim_get_current_buf()
        local tabpage = vim.api.nvim_get_current_tabpage()
        local tab_buffers = M.get_tab_buffers(tabpage)

        -- If this is the only buffer in the tab, create a new empty buffer
        if #tab_buffers <= 1 then
          vim.cmd 'enew'
          M.add_buffer_to_tab(vim.api.nvim_get_current_buf(), tabpage)
        else
          -- Switch to next buffer before closing
          M.next_buffer()
        end

        -- Remove from tab tracking and close
        M.remove_buffer_from_tab(bufnr, tabpage)
        vim.api.nvim_buf_delete(bufnr, { force = false })
      end

      local function track_editor_buffer(win)
        local config = vim.api.nvim_win_get_config(win)
        -- Previews and bufload() can fire BufEnter in floating windows.
        if config.relative == '' and not config.external then
          M.add_buffer_to_tab(vim.api.nvim_win_get_buf(win), vim.api.nvim_win_get_tabpage(win))
        end
      end

      --- Setup autocmds for automatic buffer tracking across tab lifecycle
      local function setup_autocmds()
        local augroup = vim.api.nvim_create_augroup('TabScopedBuffers', { clear = true })

        vim.api.nvim_create_autocmd({ 'BufEnter', 'BufWinEnter' }, {
          group = augroup,
          callback = function()
            track_editor_buffer(0)
          end,
        })

        vim.api.nvim_create_autocmd('TabEnter', {
          group = augroup,
          callback = function()
            local win = vim.api.nvim_get_current_win()
            -- :tab split reuses the buffer without BufEnter; :tabnew replaces it after TabEnter.
            vim.schedule(function()
              if vim.api.nvim_win_is_valid(win) then
                track_editor_buffer(win)
              end
            end)
          end,
        })

        -- Clean up when buffers are deleted
        vim.api.nvim_create_autocmd('BufDelete', {
          group = augroup,
          callback = function(ev)
            -- Remove buffer from all tabs
            for tabpage, _ in pairs(M.tab_buffers) do
              M.remove_buffer_from_tab(ev.buf, tabpage)
            end
          end,
        })

        -- Clean up when tabs are closed
        vim.api.nvim_create_autocmd('TabClosed', {
          group = augroup,
          callback = function(ev)
            local tabpage = tonumber(ev.match)
            if tabpage and M.tab_buffers[tabpage] then
              M.tab_buffers[tabpage] = nil
            end
          end,
        })
      end

      -- Initialize and make available globally
      _G.TabScopedBuffers = M

      --- @class BufferlineFilterCache
      --- @field tab integer|nil Last processed tabpage number
      --- @field indices table<integer, integer> Buffer numbers mapped to their tab-local positions
      --- @field version integer Cache version to detect stale data

      --- @type BufferlineFilterCache
      local filter_cache = { tab = nil, indices = {}, version = 0 }

      local function tab_indices()
        local tabpage = vim.api.nvim_get_current_tabpage()
        if filter_cache.tab ~= tabpage or filter_cache.version ~= M.version then
          local indices = {}
          for i, buf in ipairs(M.get_tab_buffers(tabpage)) do
            indices[buf] = i
          end
          filter_cache = { tab = tabpage, indices = indices, version = M.version }
        end
        return filter_cache.indices
      end

      setup_autocmds()
      track_editor_buffer(0)

      bufferline.setup {
        options = {
          numbers = function(opts)
            local index = tab_indices()[opts.id]
            return index and tostring(index) or ''
          end,
          custom_filter = function(buf_number)
            if not tab_indices()[buf_number] then
              return false
            end
            -- Buffer type can change without a buffer being added or deleted.
            if not M.is_real_buffer(buf_number) then
              M.remove_buffer_from_tab(buf_number)
              return false
            end
            return true
          end,
        },
      }
    end,
  },
}
