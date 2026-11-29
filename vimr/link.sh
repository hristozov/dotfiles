#!/usr/bin/env bash
# Load the tracked VimR settings into macOS defaults (see save.sh for the
# other direction). VimR writes its settings back when it quits, so quit it
# first or the import is overwritten.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLIST="$DOTFILES_DIR/vimr/VimR.plist"
DOMAIN=com.qvacua.VimR

if pgrep -xq VimR; then
  echo "VimR is running; quit it and run this again" >&2
  exit 1
fi

defaults import "$DOMAIN" "$PLIST"
echo "Imported $PLIST → $DOMAIN"

# VimR uses ~/.config/nvim (nvim/link.sh) and needs a Nerd Font for icons
if ! ls ~/Library/Fonts /Library/Fonts 2>/dev/null | grep -qi "nerd\|NF"; then
  echo "WARNING: no Nerd Font found: file icons won't show in VimR (brew install --cask font-meslo-lg-nerd-font)" >&2
fi
