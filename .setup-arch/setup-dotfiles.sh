#!/usr/bin/env bash
set -euo pipefail

REPO_URL="https://github.com/Paippi/dotfiles.git"
SSH_URL="git@github.com:Paippi/dotfiles.git"
GIT_DIR="$HOME/.dotcfg"
BACKUP_DIR="$HOME/.config-backup"
FORCE=0

usage() {
    echo "Usage: $0 [-f|--force]"
    echo "  -f, --force   Replace an existing $GIT_DIR without asking"
}

while [ $# -gt 0 ]; do
    case "$1" in
        -f|--force) FORCE=1 ;;
        -h|--help)  usage; exit 0 ;;
        *)          echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
    shift
done

if ! command -v git >/dev/null 2>&1; then
    echo "Error: git is not installed." >&2
    exit 1
fi

config() {
    command git --git-dir="$GIT_DIR" --work-tree="$HOME" "$@"
}

cd "$HOME"

if [ -d "$GIT_DIR" ]; then
    if [ "$FORCE" -eq 1 ]; then
        answer="y"
    elif [ -t 0 ]; then
        read -r -p "$GIT_DIR already exists. Replace it? [y/N] " answer
    else
        answer="n"
    fi
    case "$answer" in
        [yY]|[yY][eE][sS])
            old="$GIT_DIR.old.$(date +%Y%m%d%H%M%S)"
            mv "$GIT_DIR" "$old"
            echo "Moved existing repo to $old"
            ;;
        *)
            echo "Keeping existing $GIT_DIR, aborting. Use --force to replace it." >&2
            exit 1
            ;;
    esac
fi

git clone --bare "$REPO_URL" "$GIT_DIR"

if config checkout 2>/dev/null; then
    echo "Checked out config."
else
    echo "Backing up pre-existing dot files to $BACKUP_DIR"
    config ls-tree -r --name-only HEAD | while IFS= read -r f; do
        if [ -e "$f" ] || [ -L "$f" ]; then
            mkdir -p "$BACKUP_DIR/$(dirname "$f")"
            mv "$f" "$BACKUP_DIR/$f"
        fi
    done
    config checkout
fi

config config status.showUntrackedFiles no
config config user.name "Samuli Piippo"
config config user.email "28383147+Paippi@users.noreply.github.com"

# For all repos: a plain `git push` on a new branch creates the branch on the
# remote and tracks it, no `--set-upstream origin <branch>` needed.
command git config --global push.autoSetupRemote true

echo "Setting up ssh keys"
if [ -e "$HOME/.ssh/id_ed25519" ]; then
    echo "SSH key already exists, skipping."
else
    mkdir -p "$HOME/.ssh"
    ssh-keygen -t ed25519 -f "$HOME/.ssh/id_ed25519"
fi

echo "Changing remote to ssh"
config remote set-url origin "$SSH_URL"

echo "Done."
