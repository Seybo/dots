# tmuxinator

## Local sources

- `tmuxinator help`
- `tmuxinator help start`
- `tmuxinator help local`
- `tmuxinator doctor`

## Local configs

- `$STOW_DIR/.config/tmuxinator/base.yml` is public.
- `$STOW_DIR/.private/tmuxinator/` holds project layouts and a relative link to the public base layout.
- `~/.dots/no_stow/shell_aliases.sh` defines `mux`. It delegates to `~/.dots/no_stow/bin/tmux/switch-session`.
- `~/.dots/no_stow/bin/tmux/start-workspace` looks up numbered workspaces in `$STOW_DIR/.private/projects.yml`.

## Official sources

- Upstream repository: `https://github.com/tmuxinator/tmuxinator`
- Upstream documentation: `https://github.com/tmuxinator/tmuxinator#readme`

## Local gotchas

- `tmuxinator list` uses only `TMUXINATOR_CONFIG` when set. Use the private layout directory if installed, otherwise the public base directory. Never save project layouts in the public directory.
