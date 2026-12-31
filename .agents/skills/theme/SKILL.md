---
name: theme
description: Create, update, and debug this dotfiles repo's environment themes across Ghostty, Alacritty, Neovim, Starship, fzf, tmux, Pi, Hermes, Lazygit, and Hunk. Use when the user asks to add a theme, modify theme colors, switch/theme behavior, or investigate theme rendering issues.
---

# Theme Skill

Use this skill for theme work in `~/.dots`: creating new themes, updating existing themes, or debugging theme questions/issues.

## First steps

1. Read the current local reference: `refs/dev-env/themes.md`.
2. Inspect the current implementation files relevant to the request:
   - `themes/theme_switcher.rb`
   - `themes/theme_ssh.rb`
   - `themes/terminal_theme_switcher.rb`
   - `no_stow/.zsh_aliases_public`
   - `no_stow/shell_aliases.sh`
   - `.config/nvim/lua/plugins/theme.lua`
   - `.config/ghostty/config`
   - `.config/alacritty/alacritty.toml`
   - `.config/starship.toml`
   - `.tmux.conf`
   - each active repository's `no_stow/tmux_local.conf`
   - `themes/active/tmux.conf` for Squirrel's local tmux theme
   - Oma's active repository `no_stow/active_theme/tmux.conf` for the SSH-workspace tmux theme
   - `.config/hunk/config.toml` and `themes/active/hunk.toml` when Hunk theming is involved
   - `.pi/agent/settings.json` when Pi theming is involved
   - `~/Library/Application Support/lazygit/config.yml` symlink when Lazygit theming is involved
   - `~/.hermes/config.yaml` and `~/.hermes/skins/env-active.yaml` symlink when Hermes theming is involved
3. Compare `themes/everforest-hard-light/` and `themes/nordfox/` for complete light and dark examples.
4. For upstream colors, use official source files whenever possible. Do not invent colors from screenshots or memory.
5. Check the existing local theme files for intentional palette adjustments. If a theme has local adjusted colors, those adjusted colors are the source of truth for every app integration, including newly added apps.

## Design principles

- No ad-hoc per-app switcher hacks. Prefer stable, app-native pointers into `themes/active/` such as config imports, theme directories, or symlinks.
- The switcher should stay generic: copy the selected theme directory into `themes/active/` and perform only broadly necessary notifications. Do not add app-specific file copying or settings mutation unless there is no app-native integration path and the user explicitly approves it.
- For new app integrations, first ask: "Can this app load or symlink to a file under `themes/active/`?" Use that before modifying the switcher.

## How this environment's themes work

- Theme variants live in `themes/<name>/`.
- `themes/active/` is the active theme, but it is copied files, not symlinks.
- Commit only the source themes. The switcher creates the Git-ignored `themes/active/` directory. On a fresh Squirrel checkout, run `STOW_DIR="$HOME/.dots" ruby "$HOME/.dots/themes/theme_switcher.rb" nordfox` (or `everforest-hard-light`) before Stow and before starting apps.
- The switcher is `themes/theme_switcher.rb <theme>` and depends on `$STOW_DIR` (normally `~/.dots`).
- The normal user-facing environment-theme command is the zsh function `theme <name>` in `no_stow/.zsh_aliases_public`.
- The SSH workspace uses a separate selection through Squirrel's `theme_ssh <name>` function in `no_stow/shell_aliases.sh`. It preflights both machines, selects Oma's tmux theme, then selects Squirrel's Alacritty theme. The ignored links are `~/.omadots/no_stow/active_theme/tmux.conf` on Oma and `~/.dots/no_stow/active_theme/alacritty.toml` on Squirrel.
- Agents should not switch live themes themselves. Ask the user to run `theme <name>` or `theme_ssh <name>` as appropriate.
- `theme <name>` reloads Squirrel's local tmux and uses Ghostty's native AppleScript `reload_config` action when `GHOSTTY_RESOURCES_DIR` is set, including inside tmux where `TERM_PROGRAM` becomes `tmux`. fzf reads `themes/active/fzf.conf` on every launch, so it needs no shell refresh. The command does not change the SSH-workspace theme.
- Lazygit should not get switcher-specific copy/settings logic. Bridge it with a symlink: `~/Library/Application Support/lazygit/config.yml -> ~/.dots/themes/active/lazygit.yml`.
- Hermes Agent should not get switcher-specific copy/settings logic. Hermes calls themes "skins" and reads user skins from `~/.hermes/skins/`, so bridge it with a symlink: `~/.hermes/skins/env-active.yaml -> ~/.dots/themes/active/hermes.yaml`, then set `display.skin: env-active` once in `~/.hermes/config.yaml`.
- Hunk should not get switcher-specific logic. Bridge `~/.config/hunk/config.toml` through the Stow-managed `.config/hunk/config.toml` link to `themes/active/hunk.toml`; Hunk reads that config when it starts.

## App integration map

- `.zshrc` sets `STOW_DIR="$HOME/.dots"`, clears the old `FZF_DEFAULT_OPTS`, and points `FZF_DEFAULT_OPTS_FILE` to `themes/active/fzf.conf`.
- Ghostty: `.config/ghostty/config` loads `~/.dots/themes/active/ghostty` with `config-file`.
- Alacritty: Squirrel's config imports `~/.dots/no_stow/active_theme/alacritty.toml` for the SSH workspace.
- Starship: `.config/starship.toml` uses the terminal's ANSI colors. Starship 1.27 does not support TOML imports.
- tmux: shared `.tmux.conf` loads the active repository's `no_stow/tmux_local.conf` last. Squirrel's machine config loads `themes/active/tmux.conf`; Oma's loads `~/.omadots/no_stow/active_theme/tmux.conf`. `theme` reloads Squirrel's tmux; `theme_ssh` reloads Oma's tmux.
- Neovim: `.config/nvim/lua/plugins/theme.lua` defines theme plugins and an `active-theme` entry that loads `themes/active/nvim.lua` at startup and reapplies it on `FocusGained` only when its modification time changes.
- Pi: work and personal profiles share `.pi/agent/settings.json`, which selects `"theme": "env-active"` without an external `themes` entry. The switcher copies the selected `pi.json` to `~/.pi/{work,personal}/themes/env-active.json`, where Pi's native watcher detects changes.
- Lazygit: `~/Library/Application Support/lazygit/config.yml` is a symlink to `~/.dots/themes/active/lazygit.yml`; Lazygit reads it on launch.
- Hermes Agent: `~/.hermes/skins/env-active.yaml` is a symlink to `~/.dots/themes/active/hermes.yaml`; `~/.hermes/config.yaml` sets `display.skin: env-active`.
- Hunk: `.config/hunk/config.toml` is Stow-managed into `~/.config/hunk/` and points to `~/.dots/themes/active/hunk.toml`; restart Hunk after switching themes.
- tmux is supported through the separate SSH-workspace theme selection. `theme_ssh` requires the selected shared theme to provide both `alacritty.toml` and `tmux.conf`.
- Alacritty selection is deliberately separate from the environment theme. Add `alacritty.toml` to a theme only when that theme should be selectable with `theme_ssh`; do not make `theme <name>` select it automatically.

## Files in a theme directory

A standard modern theme should have a file for each current app integration:

- `alacritty.toml`
- `fzf.conf`
- `ghostty`
- `nvim.lua`
- `tmux.conf`
- `pi.json`
- `lazygit.yml`
- `hermes.yaml`
- `hunk.toml`

## Creating a new theme

1. Pick a slug such as `tokyonight-night`; create `themes/<slug>/`.
2. Find official upstream colors:
   - Prefer official generated files for Ghostty, fzf, Neovim, and tmux.
   - If a tool-specific upstream file does not exist, derive from the canonical upstream palette only.
   - Add comments in converted files naming the exact upstream URL/file.
   - If the local theme already adjusts any upstream palette colors, apply those same adjusted colors to the new app file instead of reverting to raw upstream values.
3. Add the standard modern files listed above, including an `alacritty.toml` colors-only config derived from the same official or locally adjusted palette.
4. For `nvim.lua`, configure and apply the colorscheme, e.g.:

   ```lua
   require('nightfox').setup({})
   vim.cmd('colorscheme nordfox')
   ```

5. If the Neovim colorscheme plugin is not already in `.config/nvim/lua/plugins/theme.lua`, add it as a separate top-level plugin entry. Do not make unrelated theme plugins dependencies of each other.
6. If `.config/nvim/lua/plugins/theme.lua` changed, stop and ask the user to run `nvim` so Lazy can install the plugin and verify the current active theme still works. Continue only after confirmation.
7. Ask the user to run `theme <slug>` and validate runtime behavior.

## Updating an existing theme

1. Identify the source theme directory, e.g. `themes/nordfox/`, and whether it is currently active by comparing files under `themes/active/`.
2. Update the source directory first, not only `themes/active/`. `themes/active/` will be overwritten on the next switch.
3. Preserve and propagate intentional local palette adjustments. Before adding or changing an app file, compare nearby existing files in the same theme directory and reuse adjusted colors consistently across all apps.
4. If the active theme is the one being edited and the app supports hot reload:
   - Pi reloads the active custom theme file automatically.
   - Squirrel Alacritty reloads its imported theme after `theme_ssh <name>` touches its main config.
   - fzf reads the active options file on each launch; already-running fzf instances keep their colors.
   - `theme <name>` reloads Ghostty automatically when run inside Ghostty. Direct file edits still need manual reload (`cmd+ctrl+shift+r`).
   - Neovim reapplies the active theme when it regains focus and the theme file changed.
   - Starship follows the terminal palette.
   - tmux reloads the active theme with `tmux source-file ~/.tmux.conf`.
   - Hunk should be restarted so a new session reads the active `hunk.toml`.
5. If editing a non-active theme, ask the user to switch to it for validation.

## File-specific rules

### `alacritty.toml`

- Contains only `[colors.*]` tables; fonts, windows, shells, and keybindings remain in Squirrel's Alacritty config.
- Prefer an official Alacritty theme. Otherwise convert from the theme's official terminal palette or established local Ghostty palette and name the source in comments.
- Squirrel selects this SSH-workspace theme through `~/.dots/no_stow/active_theme/alacritty.toml`; the environment `theme` command does not select it.

### `fzf.conf`

- Contains plain fzf options, not shell code. fzf reads the file on every launch through `FZF_DEFAULT_OPTS_FILE`.
- Preserve these options unless intentionally changing behavior: `--height 40%`, `--layout=reverse`, `--ansi`.
- Change only the color section for normal theme edits.
- Do not export theme colors through `FZF_DEFAULT_OPTS`; stale shell values override file defaults.

### `ghostty`

- Contains Ghostty color settings only.
- Prefer upstream-generated Ghostty files.
- It is loaded through `.config/ghostty/config`, not stowed directly.

### `nvim.lua`

- Loads/configures the relevant colorscheme plugin and applies the colorscheme.
- Any required plugin must be declared in `.config/nvim/lua/plugins/theme.lua`.
- After plugin list changes, ask the user to open Neovim for Lazy install/verification before proceeding.

### `tmux.conf`

- Contains tmux styling only.
- Squirrel's `no_stow/tmux_local.conf` loads it from `themes/active/tmux.conf` for local Ghostty/tmux work.
- Oma's `no_stow/tmux_local.conf` loads it from `~/.omadots/no_stow/active_theme/tmux.conf` for the SSH workspace.
- Every theme selectable with `theme_ssh` must provide this file.

### `lazygit.yml`

- Lazygit loads `~/Library/Application Support/lazygit/config.yml`, which should be a symlink to `~/.dots/themes/active/lazygit.yml`.
- Use Lazygit's `gui.theme` keys and hex colors.
- Set `gui.authorColors.'*'` if commit author initials should avoid Lazygit's random author colors.
- Do not add special copy/settings mutation to `themes/theme_switcher.rb` for Lazygit.

### `hermes.yaml`

- Hermes Agent calls themes "skins" and loads user skins from `~/.hermes/skins/`.
- Do not add special copy or settings mutation to `themes/theme_switcher.rb` for Hermes.
- Use a stable symlink instead: `~/.hermes/skins/env-active.yaml -> ~/.dots/themes/active/hermes.yaml`.
- `~/.hermes/config.yaml` should set `display.skin: env-active` once.
- The YAML `name` should be `env-active` for this unified active-theme flow.
- Use Hermes' skin YAML shape: `name`, `description`, `colors`, optional `branding`, spinner settings, and `tool_prefix`.

### `hunk.toml`

- Hunk reads `~/.config/hunk/config.toml`, which is bridged to `themes/active/hunk.toml` through `.config/hunk/config.toml`.
- Use Hunk's `theme = "custom"` and `[custom_theme]` TOML format. Inherit from a matching bundled theme, then override colors with the local adjusted palette.
- Keep `themes/theme_switcher.rb` generic. Restart Hunk after switching themes.

### `pi.json`

- Keep `pi.json` as the environment theme source. The switcher copies it to the work and personal profiles' native `themes/env-active.json` files because Pi watches those directories, not arbitrary external resources.
- Theme switches repaint automatically. Themes without `pi.json` leave the last valid Pi theme unchanged.
- The JSON `name` must be `env-active` for this unified active-theme flow.
- Include the Pi schema:

  ```json
  "$schema": "https://raw.githubusercontent.com/earendil-works/pi/main/packages/coding-agent/src/modes/interactive/theme/theme-schema.json"
  ```

- Define reusable colors in `vars` and reference them from `colors`.
- Pi requires all core theme tokens. Use existing `themes/nordfox/pi.json` or `themes/everforest-hard-light/pi.json` as local templates.
- Optional `export` controls `/export` HTML colors.
- Before changing Pi theme semantics or token names, read `themes.md` in the active Pi docs directory. See `.agents/skills/app-help/apps/pi.md` for its location.

## Visual color QA helper

- For visual color comparison tasks, create or overwrite `.agents/skills/theme/colors_qa.py`.
- Treat `colors_qa.py` as a disposable generated helper tailored to the current theme/problem, not a permanent source of truth.
- Hardcode the exact foreground/background/sample text needed for the current investigation; do not over-generalize it into a reusable CLI unless explicitly requested.
- After writing it, copy the run command to the clipboard:

  ```sh
  printf '%s' 'python3 .agents/skills/theme/colors_qa.py' | pbcopy
  ```

- Tell the user the command is in their clipboard and can also be run directly.

## Debugging checklist

- Wrong environment theme active: list `themes/active/` and compare with expected `themes/<name>/`.
- Wrong SSH-workspace theme: verify Squirrel's active Alacritty link and Oma's active tmux link resolve into the same shared theme directory.
- Switch command fails: verify `$STOW_DIR`, the shared theme directory exists, and the required application files are present.
- Active edits disappear: changes were made directly in `themes/active/`; update the source `themes/<name>/` instead.
- fzf unchanged: verify `FZF_DEFAULT_OPTS_FILE` points to `themes/active/fzf.conf` and that `FZF_DEFAULT_OPTS` does not override the theme colors.
- Ghostty unchanged: reload with `cmd+ctrl+shift+r` or restart Ghostty.
- Starship unchanged: check the terminal's ANSI palette and `.config/starship.toml` styles.
- Squirrel tmux unchanged after `theme`: verify `~/.dots/no_stow/tmux_local.conf` and `themes/active/tmux.conf`, then reload `~/.tmux.conf`.
- Oma tmux unchanged after `theme_ssh`: verify `~/.omadots/no_stow/tmux_local.conf` and `~/.omadots/no_stow/active_theme/tmux.conf`, then run `theme_ssh <name>` again from Squirrel.
- Neovim missing colorscheme: check `.config/nvim/lua/plugins/theme.lua`, Lazy install state, and `themes/active/nvim.lua`.
- Pi unchanged: verify `.pi/agent/settings.json` selects `env-active` without an external theme resource and `~/.pi/{work,personal}/themes/env-active.json` matches the selected `pi.json`.
- Lazygit unchanged: verify `~/Library/Application Support/lazygit/config.yml` is a symlink to `~/.dots/themes/active/lazygit.yml`, active `lazygit.yml` exists and is valid YAML, then restart Lazygit.
- Hermes unchanged: verify `~/.hermes/skins/env-active.yaml` is a symlink to `~/.dots/themes/active/hermes.yaml`, `~/.hermes/config.yaml` has `display.skin: env-active`, active `hermes.yaml` exists and is valid YAML, then restart Hermes or run `/skin env-active`.
- Hunk unchanged: verify `~/.config/hunk/config.toml` resolves to `~/.dots/themes/active/hunk.toml`, validate the TOML, and restart Hunk.

## Validation commands

Prefer targeted, read-only checks first:

```bash
ls themes/<name>
ruby -c themes/theme_switcher.rb
ruby -rjson -e 'JSON.parse(File.read(ARGV[0])); puts "ok"' themes/<name>/pi.json
ruby -ryaml -e 'YAML.load_file(ARGV[0]); puts "ok"' themes/<name>/lazygit.yml
ruby -ryaml -e 'YAML.load_file(ARGV[0]); puts "ok"' themes/<name>/hermes.yaml
python3 -c 'import sys, tomllib; tomllib.load(open(sys.argv[1], "rb"))' themes/<name>/hunk.toml
rg -n 'tmux_local.conf|source-file' .tmux.conf
rg -n 'themes/active|active-theme|colorscheme' .config/nvim/lua/plugins/theme.lua themes/<name>/nvim.lua
```

Do not launch Neovim, switch active themes, reload terminal apps, or otherwise mutate the user's live UI session unless the user explicitly asks.

## Maintenance

If the theme mechanism changes, update both:

- `refs/dev-env/themes.md`
- this skill file: `.agents/skills/theme/SKILL.md`
