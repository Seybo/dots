# Non-login shells may not have inherited Homebrew from .zprofile.
[[ -n $HOMEBREW_PREFIX ]] || eval "$(/opt/homebrew/bin/brew shellenv zsh)"
typeset -U path PATH fpath FPATH
fpath=("$HOME/.local/share/zsh/site-functions" /opt/homebrew/share/zsh/site-functions $fpath)

# Oh My Zsh and completion
export ZSH="$HOME/.oh-my-zsh"
setopt globdots
HYPHEN_INSENSITIVE=true
DISABLE_LS_COLORS=true
plugins=(asdf git heroku rails vi-mode zsh-autosuggestions)
source "$ZSH/oh-my-zsh.sh"

# Replace compinit's cached Git loader, not Homebrew's files. Zsh handles aliases and stash arguments.
unfunction _git
autoload -Uz +X /usr/share/zsh/$ZSH_VERSION/functions/_git
compdef _git git git-cvsserver git-receive-pack git-upload-archive git-upload-pack git-shell gitk tig

# Workspace and aliases
export MACHINE_NAME=squirrel
export DEV_ROOT="$HOME/dev"
export STOW_DIR="$HOME/.dots"
[[ -f "$STOW_DIR/.private/shell.zsh" ]] && source "$STOW_DIR/.private/shell.zsh"
export TMUXINATOR_CONFIG="$STOW_DIR/.config/tmuxinator"
[[ -d "$STOW_DIR/.private/tmuxinator" ]] && TMUXINATOR_CONFIG="$STOW_DIR/.private/tmuxinator"
export PATH="$STOW_DIR/bin:$PATH"
source "$STOW_DIR/no_stow/shell_aliases.sh"
source "$STOW_DIR/no_stow/.zsh_aliases_public"
source "$STOW_DIR/no_stow/rage_utils.sh"
[[ -f "$STOW_DIR/.private/.env" ]] && source "$STOW_DIR/.private/.env"
[[ -f "$STOW_DIR/.private/.zsh_aliases_private" ]] && source "$STOW_DIR/.private/.zsh_aliases_private"

# Command-line tools
export EDITOR=nvim
export OPENER=open
eval "$(gdircolors -b ~/.dircolors)"
export _ZO_DATA_DIR="$HOME/.zoxide"
eval "$(zoxide init zsh --cmd j)"

# Development tools
export PATH="${ASDF_DATA_DIR:-$HOME/.asdf}/shims:$PATH"
export ANDROID_HOME="$DEV_ROOT/android-sdk"
export PATH="$ANDROID_HOME/platform-tools:$PATH"
export PATH="/opt/homebrew/opt/postgresql@17/bin:$PATH"
export LDFLAGS="-L/opt/homebrew/opt/postgresql@17/lib"
export CPPFLAGS="-I/opt/homebrew/opt/postgresql@17/include"
export PKG_CONFIG_PATH="/opt/homebrew/opt/postgresql@17/lib/pkgconfig"

# Fuzzy search and prompt
unset FZF_DEFAULT_OPTS
export FZF_DEFAULT_OPTS_FILE="$STOW_DIR/themes/active/fzf.conf"
export FZF_DEFAULT_COMMAND='fd --type f --strip-cwd-prefix --hidden --follow --exclude .git --color=always'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
source <(fzf --zsh)
eval "$(starship init zsh)"

# Ctrl-Z resumes the last job on an empty line, or saves the current input and clears the screen.
fancy-ctrl-z() {
  if [[ -z $BUFFER ]]; then
    BUFFER=fg
    zle accept-line
  else
    zle push-input
    zle clear-screen
  fi
}
zle -N fancy-ctrl-z
bindkey '^Z' fancy-ctrl-z
bindkey '^F' fzf-file-widget
bindkey -r '^T'
bindkey -r '^N'
bindkey '^P' forward-char
bindkey '^K' kill-line
# Repeated Esc must not trigger Alacritty's bell notifications.
bindkey -s -M vicmd '^[' ''

# SSH logins attach to base. Local terminals use the workspace launchers.
if [[ -n $SSH_CONNECTION && -z $TMUX ]]; then
  exec tmux new-session -A -s base
fi

# Local tools and Bun
export PATH="$DEV_ROOT/bin:$HOME/.local/bin:$PATH"
export BUN_INSTALL="$HOME/.bun"
[[ -s "$BUN_INSTALL/_bun" ]] && source "$BUN_INSTALL/_bun"
export PATH="$BUN_INSTALL/bin:$PATH"
