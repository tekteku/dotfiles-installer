#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES="$REPO_ROOT/dotfiles"
BACKUP_DIR="$HOME/.dotfiles_backup/$(date +%Y%m%d_%H%M%S)"
DO_BACKUP=false
OS=""

detect_os() {
  if [[ "$OSTYPE" == darwin* ]]; then
    OS="mac"
  elif [[ "$OSTYPE" == linux* ]]; then
    if command -v apk >/dev/null 2>&1; then
      OS="alpine"
    elif command -v apt-get >/dev/null 2>&1; then
      OS="ubuntu"
    else
      echo "Unsupported Linux distro (need apk or apt-get)" >&2
      exit 1
    fi
  else
    echo "Unsupported OS: $OSTYPE" >&2
    exit 1
  fi
}

install_pkgs() {
  local pkgs=("$@")
  case "$OS" in
    mac)
      if ! command -v brew >/dev/null 2>&1; then
        echo "Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || true)"
        eval "$(/usr/local/bin/brew shellenv 2>/dev/null || true)"
      fi
      brew install "${pkgs[@]}"
      ;;
    ubuntu)
      sudo apt-get update -y
      sudo apt-get install -y "${pkgs[@]}"
      ;;
    alpine)
      sudo apk add --no-cache "${pkgs[@]}"
      ;;
  esac
}

backup_if_needed() {
  local target="$1"
  if [[ -e "$target" || -L "$target" ]]; then
    if [[ -L "$target" ]]; then
      rm -f "$target"
    else
      mkdir -p "$BACKUP_DIR"
      mv "$target" "$BACKUP_DIR"/
      DO_BACKUP=true
    fi
  fi
}

link_file() {
  local src="$1" dst="$2"
  backup_if_needed "$dst"
  mkdir -p "$(dirname "$dst")"
  ln -snf "$src" "$dst"
}

install_extras() {
  [[ "$WITH_FZF" == true ]] && install_pkgs fzf
  [[ "$WITH_ZOXIDE" == true ]] && install_pkgs zoxide
  if [[ "$WITH_STARSHIP" == true ]]; then
    install_pkgs starship
    link_file "$DOTFILES/starship.toml" "$HOME/.config/starship.toml"
  fi
}

main() {
  WITH_FZF=false
  WITH_ZOXIDE=false
  WITH_STARSHIP=false

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --fzf) WITH_FZF=true ;;
      --zoxide) WITH_ZOXIDE=true ;;
      --starship) WITH_STARSHIP=true ;;
      --all) WITH_FZF=true; WITH_ZOXIDE=true; WITH_STARSHIP=true ;;
      *) echo "Unknown flag: $1" >&2; exit 1 ;;
    esac
    shift
  done

  detect_os
  install_pkgs git curl

  link_file "$DOTFILES/bashrc" "$HOME/.bashrc"
  link_file "$DOTFILES/gitconfig" "$HOME/.gitconfig"

  if [[ -d "$DOTFILES/config" ]]; then
    find "$DOTFILES/config" -mindepth 1 -maxdepth 1 -type d | while read -r d; do
      name="$(basename "$d")"
      link_file "$d" "$HOME/.config/$name"
    done
  fi

  install_extras

  if $DO_BACKUP; then
    echo "Backed up existing files to: $BACKUP_DIR"
  fi
  echo "Done."
}

main "$@"
