#!/usr/bin/env bash
# Copy VimR's current settings into the repo (run after changing them in
# VimR → Settings). VimR keeps them in macOS defaults, which can't be symlinked:
# cfprefsd replaces a symlinked plist with a regular file.
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLIST="$DOTFILES_DIR/vimr/VimR.plist"
DOMAIN=com.qvacua.VimR

defaults export "$DOMAIN" "$PLIST"
plutil -convert xml1 "$PLIST"

# Drop per-machine state that changes on every run (window positions, updater
# bookkeeping) so the file only diffs when a setting changes
for key in "NSWindow Frame 38\.open-quickly-window\.frame" \
           "NSWindow Frame 38\.pref-window\.frame" \
           SUHasLaunchedBefore; do
  plutil -remove "$key" "$PLIST" 2>/dev/null || true
done
for top in $(plutil -convert json -o - "$PLIST" | python3 -c 'import json,sys; print(*[k for k,v in json.load(sys.stdin).items() if isinstance(v, dict) and "main-window" in v])'); do
  plutil -remove "$top.main-window.frame" "$PLIST" 2>/dev/null || true
done

echo "Saved $DOMAIN → $PLIST"
