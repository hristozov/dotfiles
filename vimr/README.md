# VimR

[VimR](https://github.com/qvacua/vimr) is a macOS GUI for Neovim. It reads the
same config as terminal Neovim (`~/.config/nvim`, linked by `nvim/link.sh`).

## Font

`VimR.plist` sets the editor font to **MesloLGL Nerd Font** (PostScript name
`MesloLGLNF-Regular`), 13 pt. Install it first:

    brew install --cask font-meslo-lg-nerd-font

Without a Nerd Font the file icons in Snacks' explorer and pickers show as blank
boxes: unlike Ghostty, VimR doesn't fall back to built-in symbols.

## Settings

Double-space period substitution is disabled for VimR so Neovim receives
both spaces in the `<leader><leader>` file-picker shortcut.

VimR keeps its settings in macOS defaults (`com.qvacua.VimR`), which can't be
symlinked, so they are copied in both directions:

- `./save.sh`: VimR → `VimR.plist`. Run after changing VimR → Settings, then
  commit. Window positions and updater state are left out.
- `./link.sh`: `VimR.plist` → VimR. Quit VimR first; it writes its settings
  back on quit and would overwrite the import.
