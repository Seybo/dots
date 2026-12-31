# oil.nvim

## Local sources

- Help: `~/.local/share/nvim/lazy/oil.nvim/doc/oil.txt`
- README: `~/.local/share/nvim/lazy/oil.nvim/README.md`

## Local configs

- `~/.dots/.config/nvim/lua/plugins/oil.lua`

## Official sources

- GitHub: `https://github.com/stevearc/oil.nvim`

## Local gotchas

- Passing an explicit directory to `:Oil` opens that directory but loses the current buffer's basename, so Oil cannot place the cursor on that file. Omit the path to get Oil's built-in parent-directory and current-file focus behavior.
