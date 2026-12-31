if [ "$(uname -s)" = "Darwin" ]; then
  alias ll='ls -al -G'
else
  alias ll='ls -al --color=auto'
fi

alias lg='lazygit'
alias v='nvim'
alias vim='nvim'

theme_ssh() {
  ruby "$HOME/.dots/themes/theme_ssh.rb" "$@"
}

alias tksv='tmux kill-server'
mux() {
  "$HOME/.dots/no_stow/bin/tmux/switch-session" mux "$@"
}

alias gca='git commit -n --amend'
alias gitc='git commit -n -v -m'
alias gstt='git stash save temp'
alias gc-='git checkout -'
alias gro='git rebase --onto'
alias gitct='gitc "temp"'

lf() {
  local dir ans
  dir="$(command lf -print-last-dir "$@")" || return
  [ -n "$dir" ] || return
  [ "$dir" = "$PWD" ] && return

  printf 'cd to %s? [y/N] ' "$dir"
  read -r ans
  case "$ans" in
    y|Y) cd "$dir" ;;
  esac
}
