return {
  {
    'folke/snacks.nvim',
    priority = 1000,
    lazy = false,
    ---@type snacks.Config
    opts = {
      bigfile = { enabled = true },
      debug = { enabled = true },
      dim = { enabled = false },
      explorer = { enabled = true, replace_netrw = false },
      git = { enabled = true },
      gitbrowse = { enabled = true },
      input = { enabled = true },
      notifier = { enabled = true },
      picker = {
        enabled = true,
        sources = {
          explorer = {
            auto_close = true,
            git_status_open = true,
            hidden = true,
            formatters = {
              file = { git_status_hl = false },
            },
            jump = { close = true },
            layout = {
              fullscreen = true,
              preview = true,
              layout = {
                backdrop = false,
                box = 'horizontal',
                border = 'none',
                {
                  box = 'vertical',
                  width = 0.3,
                  {
                    win = 'input',
                    height = 1,
                    border = true,
                    title = '{title} {live} {flags}',
                    title_pos = 'center',
                  },
                  { win = 'list', border = 'none' },
                },
                {
                  win = 'preview',
                  width = 0.7,
                  border = 'left',
                  title = '{preview}',
                  title_pos = 'center',
                },
              },
            },
          },
        },
      },
      quickfile = { enabled = true },
      scroll = {
        enabled = true,
        animate = {
          -- smaller per‐step delay and total time
          duration = { step = 10, total = 125 },
          easing = 'linear',
        },
        animate_repeat = {
          -- as soon as you scroll twice within 100ms, it’ll be even snappier
          delay = 100,
          duration = { step = 3, total = 30 },
          easing = 'linear',
        },
        filter = function(buf) return vim.bo[buf].buftype ~= 'terminal' end,
      },
      zen = { enabled = true },
    },
    config = function(_, opts)
      require('snacks').setup(opts)

      local function set_explorer_highlights()
        vim.api.nvim_set_hl(0, 'SnacksPickerPathHidden', { link = 'Normal' })
      end
      set_explorer_highlights()
      vim.api.nvim_create_autocmd('ColorScheme', {
        group = vim.api.nvim_create_augroup('snacks_explorer_highlights', { clear = true }),
        callback = set_explorer_highlights,
      })

      Snacks.toggle.option('spell'):map('<a-o>s')
      Snacks.toggle.option('wrap'):map('<a-o>w')
    end,
    keys = {
      { 'gbo', function() Snacks.gitbrowse.open() end, desc = '[Snacks] Open in Git browser' },
      {
        '<leader>fe',
        function()
          local file = vim.api.nvim_buf_get_name(0)
          -- Root Explorer at the file's repo instead of Neovim's unrelated cwd.
          local cwd = file ~= '' and (Snacks.git.get_root(file) or vim.fs.dirname(file)) or vim.fn.getcwd()
          Snacks.explorer.open({ cwd = cwd })
        end,
        desc = '[Snacks] File explorer',
      },
      { '<leader>u', function() Snacks.picker.undo() end, desc = '[Snacks] Undo history' },
      { '<leader>n', function() Snacks.notifier.show_history() end, desc = '[Snacks] Show notifications history' },
    },
  },
}
