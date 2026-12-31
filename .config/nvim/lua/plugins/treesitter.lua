return {
  {
    'nvim-treesitter/nvim-treesitter',
    branch = 'main',
    main = 'nvim-treesitter',
    lazy = false,
    build = ':TSUpdate',
    init = function()
      vim.api.nvim_create_autocmd('FileType', {
        callback = function(event)
          if vim.b[event.buf].ts_highlight then
            return
          end

          local lang = vim.treesitter.language.get_lang(vim.bo[event.buf].filetype)
          if lang and vim.treesitter.language.add(lang) then
            pcall(vim.treesitter.start, event.buf, lang)
          end
        end,
      })
    end,
    config = function()
      require('nvim-treesitter').setup()
    end,
  },
}
