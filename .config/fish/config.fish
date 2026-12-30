# Abbriviations
abbr -a gt 'git tag'
abbr -a gloo 'git log --all --decorate --oneline --graph'
abbr -a gpt 'git push; and git push --tags'

# System-wide settings
set -Ux EDITOR vim
if test -x $HOME/.vim/bundle/vimpager/vimpager
    set -x PAGER '$HOME/.vim/bundle/vimpager/vimpager --no-passthrough'
    set -x pager '$HOME/.vim/bundle/vimpager/vimpager --no-passthrough'
end

#eval (direnv hook fish)
command -q direnv; and direnv hook fish | source

# My GPG key
set -x GPG_ME 0x5DF6C83ACFBD5247

# GPG-Agent
set -x GPG_TTY (tty)
set -x SSH_AUTH_SOCK (gpgconf --list-dirs agent-ssh-socket)
gpgconf --launch gpg-agent

# nvm to alias current version
set -gx NVM_SYMLINK_CURRENT true

# Custom Bins
fish_add_path ~/.bin
fish_add_path ~/.local/bin

# GO (only where g-install manages it; Dev Containers bring their own Go)
if test -d $HOME/.go
    set -gx GOPATH $HOME/go; set -gx GOROOT $HOME/.go; set -gx PATH $GOPATH/bin $PATH; # g-install: do NOT edit, see https://github.com/stefanmaric/g
    alias gv="$GOPATH/bin/g"
end

# Secrets
#source (status dirname)/config.secrets.fish

# Added by OrbStack: command-line tools and integration
# This won't be added again if you remove it.
#source ~/.orbstack/shell/init2.fish 2>/dev/null || :
