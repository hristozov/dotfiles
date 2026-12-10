#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

NVIM_SRC="$DOTFILES_DIR/nvim"

NVIM_DST="$CONFIG_HOME/nvim"

backup_if_exists() {
  local target="$1"
  if [[ -e "$target" && ! -L "$target" ]]; then
    mv "$target" "${target}.bak"
    echo "Backed up $target → ${target}.bak"
  fi
}

mkdir -p "$CONFIG_HOME"

backup_if_exists "$NVIM_DST"

ln -sfn "$NVIM_SRC" "$NVIM_DST"
echo "Linked $NVIM_DST → $NVIM_SRC"

# Neovim only ships English; fetch the Bulgarian dictionary if missing
SPELL_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site/spell"
BG_SPELL="$SPELL_DIR/bg.utf-8.spl"
if [[ ! -f "$BG_SPELL" ]]; then
  mkdir -p "$SPELL_DIR"
  curl -fsSL -o "$BG_SPELL" https://ftp.nluug.nl/pub/vim/runtime/spell/bg.utf-8.spl
  echo "Downloaded $BG_SPELL"
fi

# External tools the config uses; warn (don't fail) so broken features show up
check_tool() {
  local cmd="$1" why="$2" install="$3"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "WARNING: $cmd not found on PATH: $why won't work ($install)" >&2
  fi
}
check_tool typescript-language-server "TypeScript/JavaScript navigation and completion" "npm install -g typescript typescript-language-server"
check_tool tsserver "TypeScript/JavaScript language analysis" "npm install -g typescript typescript-language-server"
check_tool pyright-langserver "Python navigation, diagnostics and completion" "npm install -g pyright"
check_tool bash-language-server "shell script diagnostics and completion" "brew install bash-language-server"
check_tool vscode-json-language-server "JSON breadcrumbs, folding and \$schema validation" "npm install -g vscode-langservers-extracted"
check_tool shellcheck "shell script diagnostics" "brew install shellcheck"
check_tool mmdc "Mermaid diagrams in markdown (snacks.image)" "npm install -g @mermaid-js/mermaid-cli"
check_tool magick "images in markdown (snacks.image)" "brew install imagemagick"
