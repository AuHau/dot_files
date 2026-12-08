#!/usr/bin/env bash
# Non-interactive setup of the CLI environment (fish, Oh My Fish, agnoster, vim, direnv, dotfiles)
# in a Debian/Ubuntu based Dev Container. Node.js, Python and Go are expected to come from the
# container image and are left alone. Safe to run repeatedly.
#
#   curl -fsSL https://raw.githubusercontent.com/AuHau/dot_files/trezor/.dots-bin/install-devcontainer.sh | bash
#
# Environment overrides:
#   DOTS_REPO    git URL of the dotfiles repository (default: https over GitHub)
#   DOTS_BRANCH  branch to check out (default: trezor)
#   DOTS_SHELL   set to 0 to keep the current login shell instead of switching to fish
set -euo pipefail

DOTS_REPO="${DOTS_REPO:-https://github.com/AuHau/dot_files.git}"
DOTS_BRANCH="${DOTS_BRANCH:-trezor}"
DOTS_SHELL="${DOTS_SHELL:-1}"
DOTS_DIR="$HOME/.dots"

# macOS-only files that are not checked out in the container: the GPG agent points at
# pinentry-mac, the SSH config uses the Keychain, the rest configures desktop apps.
SPARSE_EXCLUDES=(
    /.gnupg/
    /.ssh/
    /.hyper.js
    /.hyperlayout
    /.config/redshift.conf
)

tell() { printf '\e[34m>> %s\e[39m\n' "$*"; }
warn() { printf '\e[33m!! %s\e[39m\n' "$*" >&2; }

SUDO=""
if [[ $(id -u) -ne 0 ]]; then
    SUDO="sudo"
fi

# .vim_runtime is registered with an SSH URL and .gitconfig turns on submodule.recurse, so every
# call (fetch included) rewrites GitHub SSH URLs to https; the container has no SSH keys.
dots() {
    git -c url."https://github.com/".insteadOf="git@github.com:" \
        --git-dir="$DOTS_DIR" --work-tree="$HOME" "$@"
}

is_excluded() {
    local e
    for e in "${SPARSE_EXCLUDES[@]}"; do
        [[ "/$1" == "$e"* ]] && return 0
    done
    return 1
}

install_packages() {
    tell "Installing system packages"
    $SUDO apt-get update -qq
    $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
        ca-certificates curl git git-lfs fish direnv vim less locales >/dev/null
    $SUDO rm -rf /var/lib/apt/lists/*
}

checkout_dotfiles() {
    if [[ -d "$DOTS_DIR" ]]; then
        tell "Updating dotfiles in $DOTS_DIR"
        dots fetch -q origin "$DOTS_BRANCH"
        dots merge -q --ff-only "origin/$DOTS_BRANCH" || warn "Dotfiles have diverged from origin, left as they are"
    else
        tell "Cloning dotfiles ($DOTS_BRANCH) into $DOTS_DIR"
        git clone -q --bare -b "$DOTS_BRANCH" "$DOTS_REPO" "$DOTS_DIR"
        dots config status.showUntrackedFiles no
        dots config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*'
        dots config core.sparseCheckout true
        {
            echo '/*'
            printf '!%s\n' "${SPARSE_EXCLUDES[@]}"
        } >"$DOTS_DIR/info/sparse-checkout"

        # Files the checkout would overwrite (e.g. the .gitconfig copied in by the IDE) are moved
        # aside rather than lost; excluded paths are left alone, they may be host mounts.
        local backup="$HOME/.dots-backup/$(date +%Y%m%d%H%M%S)"
        local f
        while IFS= read -r f; do
            is_excluded "$f" && continue
            if [[ -e "$HOME/$f" || -L "$HOME/$f" ]]; then
                tell "Backing up existing ~/$f to $backup"
                mkdir -p "$backup/$(dirname "$f")"
                mv "$HOME/$f" "$backup/$f"
            fi
        done < <(dots ls-tree -r --name-only HEAD)
        dots reset -q --hard HEAD
    fi

    dots submodule -q update --init --recursive
}

install_vim_plugins() {
    tell "Installing Vim plugins (Vundle)"
    if [[ ! -d "$HOME/.vim/bundle/Vundle.vim" ]]; then
        git clone -q https://github.com/VundleVim/Vundle.vim.git "$HOME/.vim/bundle/Vundle.vim"
    fi
    # Vundle shells out with $SHELL, which breaks once it is fish.
    # Vim exits non-zero in Ex mode on harmless startup messages, so check the result instead.
    SHELL=/bin/bash vim -E -s -u "$HOME/.vimrc" +PluginInstall +qall </dev/null >/dev/null 2>&1 || true
    [[ -x "$HOME/.vim/bundle/vimpager/vimpager" ]] || warn "Vim plugins missing, run :PluginInstall manually"
}

install_omf() {
    if [[ -d "$HOME/.local/share/omf" ]]; then
        tell "Oh My Fish already installed, syncing packages"
    else
        tell "Installing Oh My Fish"
        local installer
        installer=$(mktemp)
        curl -fsSL https://raw.githubusercontent.com/oh-my-fish/oh-my-fish/master/bin/install -o "$installer"
        # The installer keeps an existing ~/.config/omf (bundle, theme) from the dotfiles.
        fish "$installer" --noninteractive --yes >/dev/null
        rm -f "$installer"
    fi
    # Installs everything listed in ~/.config/omf/bundle and applies the theme.
    fish -c 'omf install' >/dev/null || warn "omf install reported errors"
    fish -c "omf theme $(cat "$HOME/.config/omf/theme")" >/dev/null || true
}

container_overrides() {
    # Container-only fish settings, not part of the dotfiles.
    mkdir -p "$HOME/.config/fish/conf.d"
    cat >"$HOME/.config/fish/conf.d/devcontainer.fish" <<'EOF'
# Written by .dots-bin/install-devcontainer.sh
# agnoster draws powerline glyphs, which need a UTF-8 locale.
set -q LANG; or set -gx LANG C.UTF-8
# The omf nvm package needs NVM_DIR; the Dev Container Node feature keeps nvm here. Loads before omf.fish.
if not set -q NVM_DIR; and test -d /usr/local/share/nvm
    set -gx NVM_DIR /usr/local/share/nvm
end
EOF
}

set_login_shell() {
    [[ "$DOTS_SHELL" == 1 ]] || return 0
    local fish_path
    fish_path=$(command -v fish)
    if [[ "$(getent passwd "$(id -un)" | cut -d: -f7)" != "$fish_path" ]]; then
        tell "Changing login shell to $fish_path"
        $SUDO chsh -s "$fish_path" "$(id -un)"
    fi
}

install_packages
checkout_dotfiles
install_vim_plugins
container_overrides
install_omf
set_login_shell

tell "Done. Open a new terminal to get fish."
