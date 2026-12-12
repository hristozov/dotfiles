-- Minimal Neovim config

vim.g.mapleader = " "

local opt = vim.opt

-- UI
opt.number = true
opt.signcolumn = "yes"
opt.cursorline = true
opt.list = true
opt.listchars = { tab = ">-", trail = "·", nbsp = "␣" }
opt.scrolloff = 5

-- Follow macOS appearance in both terminal Neovim and VimR. These built-in
-- schemes set 'background' themselves, so select them from the OS setting.
local theme_group = vim.api.nvim_create_augroup("user_system_theme", { clear = true })
if _G.user_theme_timer then
  vim.fn.timer_stop(_G.user_theme_timer)
  _G.user_theme_timer = nil
end
local function set_system_theme(dark)
  local theme = dark and "evening" or "morning"
  if vim.g.colors_name ~= theme then vim.cmd.colorscheme(theme) end
end
if vim.uv.os_uname().sysname == "Darwin" then
  local checking_theme = false
  local function sync_system_theme()
    if checking_theme then return end
    checking_theme = true
    vim.system({ "/usr/bin/defaults", "read", "-g", "AppleInterfaceStyle" }, {
      text = true,
      timeout = 2000,
    }, vim.schedule_wrap(function(result)
      checking_theme = false
      -- An absent AppleInterfaceStyle key (exit 1) means light appearance.
      if result.code == 0 then
        set_system_theme(vim.trim(result.stdout or "") == "Dark")
      elseif result.code == 1 then
        set_system_theme(false)
      end
    end))
  end
  sync_system_theme()
  vim.api.nvim_create_autocmd("FocusGained", {
    group = theme_group,
    callback = sync_system_theme,
  })
  _G.user_theme_timer = vim.fn.timer_start(5000, sync_system_theme, { ["repeat"] = -1 })
else
  set_system_theme(vim.o.background == "dark")
  vim.api.nvim_create_autocmd("OptionSet", {
    group = theme_group,
    pattern = "background",
    callback = function() set_system_theme(vim.v.option_new == "dark") end,
  })
end

-- Window (Ghostty tab) title: "[project] file", the project being the working
-- directory; "+" if modified. Remembers the last file buffer, so focusing the
-- tree, a picker or a help window doesn't replace it.
local title_buf
vim.api.nvim_create_autocmd("BufEnter", {
  callback = function(args)
    if vim.bo[args.buf].buftype == "" then title_buf = args.buf end
  end,
})
function _G.user_title()
  local buf = title_buf
  if not (buf and vim.api.nvim_buf_is_valid(buf)) then buf = vim.api.nvim_get_current_buf() end
  local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":t")
  if name == "" then name = "[No Name]" end
  local project = vim.fn.fnamemodify(vim.fn.getcwd(-1, -1), ":t")
  return "[" .. project .. "] " .. name .. (vim.bo[buf].modified and " +" or "") .. " — nvim"
end
opt.title = true
opt.titlestring = "%{v:lua.user_title()}"

-- Editing
opt.expandtab = true
opt.shiftwidth = 4
opt.tabstop = 4
opt.smartindent = true
opt.textwidth = 80
-- Comments: Enter continues the comment (r), and gq keeps list items ("- ",
-- "* ", "+ ", "1.") on their own lines, wrapping under the item text (n).
-- Filetype plugins add to or override these, e.g. markdown and gitcommit.
opt.formatoptions:append("rn")
opt.formatlistpat = [[^\s*\(\d\+[\]:.)}]\|[-*+]\)\s\+]]
-- Project-local config: run .nvim.lua from the working directory and its
-- parents, once approved with :trust. Kept out of git by ~/.gitignore.
-- GUIs (VimR) run Neovim with --embed and pass on no keys until VimEnter, so
-- the startup prompt for an untrusted file hung there; they get the
-- prompt-free variant at the end of this file instead.
local embedded = vim.list_contains(vim.v.argv, "--embed")
opt.exrc = not embedded
opt.undofile = true
opt.mouse = "a"
opt.clipboard = "unnamedplus"
-- Spell check is off by default (except git commits); <leader>z toggles it for
-- the current window.
-- Then ]s/[s jump between misspellings, z= suggests, zg adds a word.
opt.spelllang = { "en", "bg" } -- used whenever spell is on
vim.keymap.set("n", "<leader>z", function()
  vim.opt_local.spell = not vim.opt_local.spell:get()
  vim.notify("spell " .. (vim.opt_local.spell:get() and "on" or "off"))
end, { desc = "Toggle spell check" })

-- Completion: the menu opens only where the language server asks for it (after
-- `foo.`, `foo::`, ...; see LspAttach) or on Ctrl-Space. Ctrl-n completes words
-- from open buffers. Ctrl-y accepts, Ctrl-e dismisses.
opt.completeopt = { "menuone", "noselect", "popup", "fuzzy" }

-- Tab/S-Tab: move through the menu when open, else jump in an active snippet
vim.keymap.set({ "i", "s" }, "<Tab>", function()
  if vim.fn.pumvisible() == 1 then return "<C-n>" end
  if vim.snippet.active({ direction = 1 }) then return "<Cmd>lua vim.snippet.jump(1)<CR>" end
  return "<Tab>"
end, { expr = true, desc = "Next completion / snippet field" })
vim.keymap.set({ "i", "s" }, "<S-Tab>", function()
  if vim.fn.pumvisible() == 1 then return "<C-p>" end
  if vim.snippet.active({ direction = -1 }) then return "<Cmd>lua vim.snippet.jump(-1)<CR>" end
  return "<S-Tab>"
end, { expr = true, desc = "Previous completion / snippet field" })

-- Search
opt.ignorecase = true
opt.smartcase = true

-- Splits
opt.splitright = true
opt.splitbelow = true

-- Keymaps
-- A lone leader should not move the cursor.
vim.keymap.set({ "n", "x" }, "<Space>", "<Nop>")
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>")
vim.keymap.set("n", "<D-LeftMouse>", "<LeftMouse>gx", { remap = true, desc = "Open link" }) -- Cmd-click
vim.keymap.set("n", "<leader>ev", "<cmd>edit $MYVIMRC<CR>", { desc = "Edit config" })
vim.keymap.set("n", "<leader>sv", "<cmd>source $MYVIMRC<CR>", { desc = "Reload config" })

-- Filetype tweaks
local augroup = vim.api.nvim_create_augroup("user", { clear = true })

vim.api.nvim_create_autocmd("FileType", {
  group = augroup,
  pattern = { "ruby", "lua", "javascript", "typescript", "json", "yaml" },
  callback = function()
    vim.opt_local.shiftwidth = 2
    vim.opt_local.tabstop = 2
  end,
})

-- Commit messages are the one place spell check starts on (English only);
-- <leader>z still turns it off
vim.api.nvim_create_autocmd("FileType", {
  group = augroup,
  pattern = "gitcommit",
  callback = function()
    vim.opt_local.spell = true
    vim.opt_local.spelllang = "en"
    vim.opt_local.textwidth = 72
  end,
})

-- Plugins, configured through their own options:
-- nvim-tree (file tree), fzf-lua (pickers), auto-session (reopen a
-- directory's files), snacks.nvim (markdown images, vim.ui.input, scratchpads).
vim.pack.add({
  "https://github.com/nvim-tree/nvim-web-devicons",
  "https://github.com/nvim-tree/nvim-tree.lua",
  "https://github.com/ibhagwan/fzf-lua",
  "https://github.com/rmagatti/auto-session",
  "https://github.com/folke/snacks.nvim",
})

-- nvim-tree replaces netrw. One project per Neovim (VimR window, see `vr` in
-- zsh/aliases.zsh): the directory it was started in is the project.
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
-- The tree opens at the width it was last resized to, in any session. Read only
-- at startup, so resizing it in one window doesn't change the other open ones.
local tree_width_file = vim.fn.stdpath("state") .. "/tree-width"
local ok, saved = pcall(vim.fn.readfile, tree_width_file)
local tree_width = ok and tonumber(saved[1]) or 50
require("nvim-tree").setup({
  sync_root_with_cwd = true, -- re-root on :cd
  update_focused_file = { enable = true }, -- expand to and select current file
  view = { width = function() return tree_width end },
  actions = { change_dir = { enable = false } }, -- re-rooting the tree keeps the project
})
local tree = require("nvim-tree.api").tree
vim.keymap.set("n", "<leader>t", tree.toggle, { desc = "Toggle file tree" })
local columns = vim.o.columns
vim.api.nvim_create_autocmd("WinResized", {
  group = augroup,
  callback = function()
    -- Resizing all of Neovim can squeeze the tree; don't save that
    if columns ~= vim.o.columns then
      columns = vim.o.columns
      return
    end
    local win = tree.winid()
    local width = win and vim.api.nvim_win_get_width(win)
    -- Full width: the tree is the only window left, not resized
    if not width or width == tree_width or width == vim.o.columns then return end
    tree_width = width
    vim.fn.writefile({ tostring(width) }, tree_width_file)
  end,
})

-- auto-session: `nvim` in a directory reopens its files and splits from last
-- time; saved on exit. :AutoSession for the rest.
-- `nvim <dir>` is treated as `cd <dir> && nvim`: auto-session only creates a
-- session for the directory Neovim runs in.
if vim.fn.argc() == 1 and vim.fn.isdirectory(vim.fn.argv(0)) == 1 then
  vim.cmd.cd(vim.fn.fnameescape(vim.fn.argv(0)))
  vim.cmd("%argdelete | silent 0file") -- leave an empty buffer, not the directory
end
vim.o.sessionoptions = "blank,buffers,curdir,folds,help,tabpages,winpos,terminal,localoptions"
-- An untrusted .nvim.lua (see 'exrc' above) prompts at startup; its "(v)iew"
-- opens the file in a split, which the session restore then closed, so the
-- following :trust approved a restored file instead. Reopen it after restoring.
local exrc_viewed
local function find_exrc_view()
  exrc_viewed = nil
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local name = vim.api.nvim_buf_get_name(buf)
    if vim.list_contains({ ".nvim.lua", ".nvimrc", ".exrc" }, vim.fs.basename(name)) then exrc_viewed = name end
  end
end
require("auto-session").setup({
  pre_restore_cmds = { find_exrc_view },
  post_restore_cmds = {
    -- The tree isn't saved (auto-session closes non-file windows); reopen it
    function() tree.toggle({ focus = false }) end,
    function()
      if exrc_viewed then vim.cmd.sview(vim.fn.fnameescape(exrc_viewed)) end
    end,
  },
  no_restore_cmds = { function() if vim.fn.argc() == 0 then tree.open() end end },
})

require("snacks").setup({
  -- Images need a terminal with the kitty graphics protocol (Ghostty). GUIs
  -- like VimR run Neovim with --embed and can't show them, but VimR started
  -- from Ghostty inherits TERM_PROGRAM=ghostty, so snacks tried anyway and
  -- left empty image windows over Mermaid blocks.
  image = { enabled = not embedded },
  input = { enabled = true },
  scratch = { ft = "markdown", filekey = { branch = false } }, -- per directory
})
-- Snacks writes a pad when it's hidden; also when quitting with one open
-- (VimR's forced quit doesn't stop for unsaved buffers)
vim.api.nvim_create_autocmd({ "QuitPre", "UILeave" }, {
  group = augroup,
  callback = function()
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.bo[buf].modified and vim.startswith(vim.api.nvim_buf_get_name(buf), vim.fn.stdpath("data") .. "/scratch/") then
        vim.api.nvim_buf_call(buf, function() vim.cmd("silent! write") end)
      end
    end
  end,
})

local fzf = require("fzf-lua")
fzf.setup({
  -- Deep monorepo paths were cut off before the file name. Keep the plain path
  -- (folder dimmed, file name highlighted) so a pasted full path still
  -- matches, and let fzf cut long lines from the left so the file name at
  -- the end stays visible. path.filename_first fixed the cut-off too, but it
  -- reorders the line ("lib.rs  a/b/src"), so "a/b/src/lib.rs" found nothing.
  -- winopts.path_shorten didn't help: fzf truncates long lines before it runs.
  defaults = { formatter = "path.dirname_first" },
  fzf_opts = { ["--keep-right"] = true },
  -- The default window (80% wide, preview on the right taking 60% of it) left
  -- the list a third of the screen, too narrow for those folders. Use almost
  -- the whole screen and put the preview below, so the list gets full width.
  winopts = {
    width = 0.95,
    height = 0.9,
    preview = { layout = "vertical", vertical = "down:50%" },
  },
  -- Take fzf's colours from the colour scheme; otherwise fzf uses its own dark
  -- palette and the current line is a dark bar even in the light theme.
  fzf_colors = true,
  buffers = { cwd_only = true },
})
-- The folder part links to Comment, which in "morning" is pure blue: hard to
-- read on its grey. Use a darker slate blue there (6.5:1 on the background).
local function fzf_dir_color()
  if vim.g.colors_name == "morning" then
    vim.api.nvim_set_hl(0, "FzfLuaDirPart", { fg = "#2f4f7f" })
  end
end
fzf_dir_color()
vim.api.nvim_create_autocmd("ColorScheme", { group = augroup, callback = fzf_dir_color })
fzf.register_ui_select() -- code actions and other vim.ui.select lists

vim.keymap.set("n", "<leader><leader>", fzf.files, { desc = "Find files" })
vim.keymap.set("n", "<leader>?", fzf.keymaps, { desc = "Search keymaps" })
vim.keymap.set("n", "<leader>/", fzf.live_grep, { desc = "Search in files" })
-- In the tree, <leader><leader> and <leader>/ work only in the folder under
-- the cursor (a file's folder when on a file). For a search that's the same as
-- typing "text -- dir/**".
local function in_tree_folder(picker)
  return function()
    local node = require("nvim-tree.api").tree.get_node_under_cursor()
    if not node or not node.absolute_path then return picker() end
    local dir = node.type == "directory" and node.absolute_path or vim.fs.dirname(node.absolute_path)
    picker({ cwd = dir })
  end
end
vim.api.nvim_create_autocmd("FileType", {
  group = augroup,
  pattern = "NvimTree",
  callback = function(ev)
    vim.keymap.set("n", "<leader><leader>", in_tree_folder(fzf.files), { buffer = ev.buf, desc = "Find files in this folder" })
    vim.keymap.set("n", "<leader>/", in_tree_folder(fzf.live_grep), { buffer = ev.buf, desc = "Search in this folder" })
  end,
})
vim.keymap.set("x", "<leader>/", fzf.grep_visual, { desc = "Search selected text in files" })
vim.keymap.set("n", "<leader>b", fzf.buffers, { desc = "Open buffers in this directory" })
vim.keymap.set("n", "<leader>o", function() fzf.history({ cwd_only = true }) end, { desc = "Recent files in this directory" })

vim.keymap.set("n", "<leader>n", function() Snacks.scratch() end, { desc = "Toggle scratchpad (count selects pad)" })
vim.keymap.set("n", "<leader>N", function() Snacks.scratch.select() end, { desc = "Saved scratchpads" })

-- Ctrl-` / Ctrl-Shift-`: next / previous buffer. Ghostty sends these as
-- distinct keys because Neovim turns on the kitty keyboard protocol (without
-- it Ctrl-` would arrive as Ctrl-Space). From the tree, switch in the
-- previous window instead of replacing the tree.
local function cycle_buffer(cmd)
  return function()
    if vim.bo.filetype == "NvimTree" then vim.cmd.wincmd("p") end
    vim.cmd(cmd)
  end
end
vim.keymap.set("n", "<C-`>", cycle_buffer("bnext"), { desc = "Next buffer" })
vim.keymap.set("n", "<C-S-`>", cycle_buffer("bprevious"), { desc = "Previous buffer" })
vim.keymap.set("n", "<C-~>", cycle_buffer("bprevious"), { desc = "Previous buffer" })
vim.keymap.set("n", "<leader>r", fzf.resume, { desc = "Resume last picker" })
vim.keymap.set("n", "<leader>s", fzf.lsp_document_symbols, { desc = "Symbols in file" })
vim.keymap.set("n", "<leader>S", fzf.lsp_live_workspace_symbols, { desc = "Symbols in workspace" })
vim.keymap.set("n", "<leader>d", fzf.diagnostics_workspace, { desc = "Diagnostics" })
vim.keymap.set("n", "<leader>gh", fzf.git_bcommits, { desc = "Current file git history" })

-- conform.nvim: <leader>f formats with the tools below (prettier from the
-- project), or with the language server when the tool is missing and for other
-- languages (Rust)
vim.pack.add({ "https://github.com/stevearc/conform.nvim" })
require("conform").setup({
  formatters_by_ft = {
    javascript = { "prettier" },
    javascriptreact = { "prettier" },
    typescript = { "prettier" },
    typescriptreact = { "prettier" },
    java = { "google-java-format" },
    bzl = { "buildifier" }, -- BUILD, MODULE.bazel, *.bzl
    python = { "ruff_format" },
    markdown = { "prettier" },
  },
  default_format_opts = { lsp_format = "fallback" },
})
vim.keymap.set("n", "<leader>f", function() require("conform").format({ async = true }) end, { desc = "Format buffer" })

-- gitsigns.nvim: added/changed/deleted lines in the sign column, compared with
-- the index (so staged lines lose their sign). Maps are buffer-local, only in
-- files inside a git repo. The README's <leader>t… toggles are left out: they
-- would make <leader>t (file tree) wait for a second key.
vim.pack.add({ "https://github.com/lewis6991/gitsigns.nvim" })
local gitsigns = require("gitsigns")
gitsigns.setup({
  on_attach = function(buf)
    local map = function(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc })
    end
    -- ]c/[c keep their built-in meaning in diff mode
    map("n", "]c", function()
      if vim.wo.diff then vim.cmd.normal({ "]c", bang = true }) else gitsigns.nav_hunk("next") end
    end, "Next git hunk")
    map("n", "[c", function()
      if vim.wo.diff then vim.cmd.normal({ "[c", bang = true }) else gitsigns.nav_hunk("prev") end
    end, "Previous git hunk")
    map("n", "<leader>hs", gitsigns.stage_hunk, "Stage hunk (again: unstage)")
    map("n", "<leader>hr", gitsigns.reset_hunk, "Reset hunk")
    map("v", "<leader>hs", function() gitsigns.stage_hunk({ vim.fn.line("."), vim.fn.line("v") }) end, "Stage lines")
    map("v", "<leader>hr", function() gitsigns.reset_hunk({ vim.fn.line("."), vim.fn.line("v") }) end, "Reset lines")
    map("n", "<leader>hp", gitsigns.preview_hunk_inline, "Preview hunk")
    map("n", "<leader>gb", function() gitsigns.blame_line({ full = true }) end, "Blame line")
    map("n", "<leader>hd", gitsigns.diffthis, "Diff against index")
    map("n", "<leader>hq", function() gitsigns.setqflist("all") end, "All hunks → quickfix")
    map({ "o", "x" }, "ih", gitsigns.select_hunk, "Hunk text object")
  end,
})

-- render-markdown.nvim: styles markdown in the buffer (headings, tables, code
-- blocks, lists, checkboxes) in normal mode, including the cursor line, so
-- lines don't flip to raw text while scrolling; insert mode shows the raw
-- text. <leader>mr (`:RenderMarkdown toggle`) switches between styled and raw
-- text in all markdown buffers.
vim.pack.add({ "https://github.com/MeanderingProgrammer/render-markdown.nvim" })
require("render-markdown").setup({
  -- Keep the cursor line rendered: no anti-conceal for the plugin's own marks,
  -- and keep Neovim's conceal (**, link syntax) in normal/command mode too
  anti_conceal = { enabled = false },
  win_options = { concealcursor = { rendered = "nc" } },
  -- Default "hide" conceals the closing ``` line, which is where snacks hangs
  -- the Mermaid image, so the diagram disappeared; "thin" draws it as a line
  code = { border = "thin" },
})
vim.keymap.set("n", "<leader>mr", "<Cmd>RenderMarkdown toggle<CR>", { desc = "Markdown: styled/raw text" })

-- Markdown links: their syntax stays hidden in normal mode (above), so on a
-- long line the cursor crawls through invisible URLs to reach a link. In
-- markdown, gx opens the line's only link, or asks which one when there are
-- several (the link under the cursor first, so Enter opens it); a line with
-- no links falls back to the default gx. <leader>ml lists every link in the file.
local link_query
local function markdown_links(buf, first, last)
  local links = {}
  local ok, parser = pcall(vim.treesitter.get_parser, buf, "markdown")
  if not ok or not parser then return links end
  parser:parse(true) -- also parses the inline (markdown_inline) trees
  link_query = link_query or vim.treesitter.query.parse("markdown_inline", [[
    (inline_link (link_text)? @text (link_destination) @url)
    (uri_autolink) @url
  ]])
  parser:for_each_tree(function(tree, ltree)
    if ltree:lang() ~= "markdown_inline" then return end
    for _, match in link_query:iter_matches(tree:root(), buf, first, last + 1) do
      local url, text, link
      for id, nodes in pairs(match) do
        local node = nodes[#nodes]
        if link_query.captures[id] == "url" then
          url = vim.treesitter.get_node_text(node, buf):gsub("^<(.*)>$", "%1")
          link = node:type() == "link_destination" and node:parent() or node
        else
          text = vim.treesitter.get_node_text(node, buf)
        end
      end
      local sr, sc, er, ec = link:range()
      if sr <= last and er >= first then
        table.insert(links, { url = url, text = text or url, sr = sr, sc = sc, er = er, ec = ec })
      end
    end
  end)
  table.sort(links, function(a, b) return a.sr < b.sr or (a.sr == b.sr and a.sc < b.sc) end)
  return links
end

local function open_url(url)
  local _, err = vim.ui.open(url)
  if err then vim.notify(err, vim.log.levels.ERROR) end
end

local function pick_link(links, prompt)
  vim.ui.select(links, {
    prompt = prompt,
    format_item = function(l) return l.text == l.url and l.url or (l.text .. "  " .. l.url) end,
  }, function(l) if l then open_url(l.url) end end)
end

local default_gx = vim.fn.maparg("gx", "n", false, true).callback -- Neovim's own gx
vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function(ev)
    vim.keymap.set("n", "gx", function()
      local row, col = unpack(vim.api.nvim_win_get_cursor(0))
      row = row - 1
      local links = markdown_links(ev.buf, row, row)
      for i, l in ipairs(links) do
        local after_start = l.sr < row or (l.sr == row and l.sc <= col)
        local before_end = l.er > row or (l.er == row and col < l.ec)
        if after_start and before_end then
          table.insert(links, 1, table.remove(links, i))
          break
        end
      end
      if #links == 1 then return open_url(links[1].url) end
      if #links > 1 then return pick_link(links, "Open link") end
      if default_gx then default_gx() end -- bare URL or file path
    end, { buffer = ev.buf, desc = "Open link (asks if several on the line)" })
    vim.keymap.set("n", "<leader>ml", function()
      local links = markdown_links(ev.buf, 0, vim.api.nvim_buf_line_count(ev.buf) - 1)
      if #links == 0 then return vim.notify("No links in this file") end
      pick_link(links, "Links")
    end, { buffer = ev.buf, desc = "Pick a link in this file and open it" })
  end,
})

-- live-preview.nvim: live markdown preview (GitHub style, Mermaid, KaTeX) in
-- the default browser. No external runtime: a small HTTP/WebSocket server
-- runs inside nvim (127.0.0.1:5500) and pushes the buffer on every change;
-- the browser renders it with the plugin's bundled markdown-it. Scroll
-- follows the cursor. <leader>mp on the previewed file closes the preview;
-- on any other file it moves the preview there (`start` closes the old
-- server first). The plugin doesn't track the file, so remember it here.
vim.pack.add({ "https://github.com/brianhuster/live-preview.nvim" })
local preview_file
vim.keymap.set("n", "<leader>mp", function()
  local file = vim.api.nvim_buf_get_name(0)
  if require("livepreview").is_running() and file == preview_file then
    vim.cmd("LivePreview close")
    preview_file = nil
  else
    vim.cmd("LivePreview start")
    preview_file = file
  end
end, { desc = "Markdown preview in browser (toggle, or switch to this file)" })

-- mini.map: minimap of the buffer on the right, colouring search matches, git
-- changes, and diagnostic errors and warnings. It floats over the editor's
-- right edge and would cover long lines, so it shows only while scrolling and
-- closes a second after scrolling stops. <leader>mm pins it open for the
-- current buffer until you switch to another file. Drawn with braille dots: the default
-- sextants aren't in VimR's font (Meslo), and VimR doesn't fall back to other
-- fonts.
vim.pack.add({ "https://github.com/nvim-mini/mini.map" })
local minimap = require("mini.map")
minimap.setup({
  symbols = { encode = minimap.gen_encode_symbols.dot("4x2") },
  integrations = {
    minimap.gen_integration.builtin_search(),
    minimap.gen_integration.gitsigns(),
    minimap.gen_integration.diagnostic({ error = "DiagnosticFloatingError", warn = "DiagnosticFloatingWarn" }),
  },
})
local minimap_timer = vim.uv.new_timer()
local minimap_pinned -- buffer the minimap is pinned to, if any
vim.api.nvim_create_autocmd("WinScrolled", {
  group = augroup,
  callback = function()
    minimap.open()
    if minimap_pinned ~= vim.api.nvim_get_current_buf() then
      minimap_timer:start(1000, 0, vim.schedule_wrap(minimap.close)) -- restarts if running
    end
  end,
})
-- Unpin on entering another file; plugin windows (nvim-tree, the map) don't count.
vim.api.nvim_create_autocmd("BufEnter", {
  group = augroup,
  callback = function(ev)
    if minimap_pinned and ev.buf ~= minimap_pinned and vim.bo[ev.buf].buftype == "" then
      minimap_pinned = nil
      minimap.close()
    end
  end,
})
-- The map is per tab and close() acts on the current one, so don't leave it behind.
vim.api.nvim_create_autocmd("TabLeave", { group = augroup, callback = function() minimap.close() end })
vim.keymap.set("n", "<leader>mm", function()
  if minimap_pinned then
    minimap_pinned = nil
    minimap.close()
  else
    minimap_pinned = vim.api.nvim_get_current_buf()
    minimap_timer:stop()
    minimap.open()
  end
end, { desc = "Pin minimap (toggle)" })

-- dropbar.nvim: breadcrumbs in the winbar (file path, then the function/class/key
-- nesting at the cursor), from the LSP's document symbols, or Tree-sitter where a
-- parser exists. Click a part to list its siblings; <leader>; does the same by key.
vim.pack.add({ "https://github.com/Bekaboo/dropbar.nvim" })
vim.keymap.set("n", "<leader>;", function() require("dropbar.api").pick() end, { desc = "Breadcrumbs: pick" })

-- LSP (built-in client; servers must be on PATH)
vim.diagnostic.config({ virtual_text = true })

vim.lsp.config("rust_analyzer", {
  cmd = { "rust-analyzer" },
  filetypes = { "rust" },
  -- Cargo.lock, not Cargo.toml: only the workspace root has one, so all member
  -- crates share one server instead of each starting its own (1+ GB apiece).
  root_markers = { { "Cargo.lock", "rust-project.json" }, ".git" },
  settings = {
    ["rust-analyzer"] = {
      check = { command = "clippy" },
    },
  },
})
vim.lsp.enable("rust_analyzer")

-- npm install -g typescript typescript-language-server
vim.lsp.config("ts_ls", {
  cmd = { "typescript-language-server", "--stdio" },
  filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact" },
  root_markers = { "tsconfig.json", "jsconfig.json", "package.json", ".git" },
})
vim.lsp.enable("ts_ls")

-- npm install -g pyright
vim.lsp.config("pyright", {
  cmd = { "pyright-langserver", "--stdio" },
  filetypes = { "python" },
  root_markers = { "pyrightconfig.json", "pyproject.toml", "setup.py", "setup.cfg", "requirements.txt", ".git" },
  -- Create settings before the client starts so before_init updates the table
  -- Neovim sends to the server.
  settings = { python = {} },
  before_init = function(_, config)
    if not config.root_dir then return end
    -- Prefer a project environment without requiring shell activation.
    for _, name in ipairs({ ".venv", "venv" }) do
      local python = vim.fs.joinpath(config.root_dir, name, "bin", "python")
      if vim.fn.executable(python) == 1 then
        config.settings = config.settings or {}
        config.settings.python = config.settings.python or {}
        config.settings.python.pythonPath = python
        return
      end
    end
  end,
})
vim.lsp.enable("pyright")

-- Runs shellcheck on sh/bash (shellcheck doesn't support zsh)
vim.lsp.config("bashls", {
  cmd = { "bash-language-server", "start" },
  filetypes = { "sh", "bash" },
  root_markers = { ".git" },
})
vim.lsp.enable("bashls")

-- JSON (npm i -g vscode-langservers-extracted): key paths in the dropbar
-- breadcrumbs, folding, and validation where the file declares a "$schema".
vim.lsp.config("jsonls", {
  cmd = { "vscode-json-language-server", "--stdio" },
  filetypes = { "json", "jsonc" },
  root_markers = { ".git" },
})
vim.lsp.enable("jsonls")

vim.api.nvim_create_autocmd("LspAttach", {
  group = augroup,
  callback = function(args)
    local map = function(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { buffer = args.buf, desc = desc })
    end
    map("gd", vim.lsp.buf.definition, "Go to definition")
    map("grr", fzf.lsp_references, "References")
    map("gD", vim.lsp.buf.declaration, "Go to declaration")

    -- Open the menu on the server's trigger characters; enable() also adds
    -- snippet expansion and auto-imports on accept
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client and client:supports_method("textDocument/completion") then
      vim.lsp.completion.enable(true, client.id, args.buf, { autotrigger = true })
      vim.keymap.set("i", "<C-Space>", vim.lsp.completion.get, { buffer = args.buf, desc = "Open completion menu" })
    end
  end,
})

-- Folding in every file: Java uses syntax folds for nested brace blocks;
-- other files use indent, or the language server's folding
-- ranges (functions, classes, imports, comments) once one that supports them
-- attaches. Starts fully open; za/zc/zo/zM/zR to fold.
opt.foldmethod = "indent"
opt.foldlevel = 99

local function configure_folds(buf)
  local java = vim.bo[buf].filetype == "java"
  if not java and #vim.lsp.get_clients({ bufnr = buf, method = "textDocument/foldingRange" }) == 0 then return end
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    if java then
      vim.wo[win][0].foldmethod = "syntax"
    else
      vim.wo[win][0].foldmethod = "expr"
      vim.wo[win][0].foldexpr = "v:lua.vim.lsp.foldexpr()"
      vim.wo[win][0].foldtext = "v:lua.vim.lsp.foldtext()"
    end
  end
end
vim.api.nvim_create_autocmd({ "FileType", "LspAttach", "BufWinEnter" }, {
  group = augroup,
  callback = function(args) configure_folds(args.buf) end,
})

-- While text is selected in charwise Visual mode (double-click, viw, v + moves),
-- highlight its other occurrences in the window, like Sublime/VS Code. Literal,
-- case-sensitive; single-line selections of 2+ characters only.
vim.api.nvim_set_hl(0, "SelectionMatch", { link = "Search", default = true })
local function clear_selection_matches()
  if vim.w.selection_match then
    pcall(vim.fn.matchdelete, vim.w.selection_match)
    vim.w.selection_match = nil
  end
end
local function highlight_selection_matches()
  clear_selection_matches()
  if vim.fn.mode() ~= "v" then return end
  local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = "v" })
  local text = lines[1]
  if #lines ~= 1 or #text < 2 or not text:find("%S") then return end
  vim.w.selection_match = vim.fn.matchadd("SelectionMatch", "\\C\\V" .. vim.fn.escape(text, "\\"), -1)
end
vim.api.nvim_create_autocmd({ "ModeChanged", "CursorMoved", "WinEnter" }, {
  group = augroup,
  callback = highlight_selection_matches,
})
-- Ctrl-w in Visual mode keeps the selection going in the next window.
vim.api.nvim_create_autocmd("WinLeave", { group = augroup, callback = clear_selection_matches })

-- Briefly highlight yanked text
vim.api.nvim_create_autocmd("TextYankPost", {
  group = augroup,
  callback = function() vim.hl.on_yank() end,
})

-- 'exrc' in GUIs (see opt.exrc): load trusted project files like Neovim does,
-- right after init.lua. Untrusted ones open in a split once the GUI is ready
-- (and the session restored), so :trust can approve them; denied ones are skipped.
if embedded then
  local trust = {}
  local ok, lines = pcall(io.lines, vim.fn.stdpath("state") .. "/trust")
  for line in ok and lines or function() end do
    local hash, file = line:match("^(%S+) (.+)$")
    if hash then trust[file] = hash end
  end
  local untrusted = {}
  for _, file in ipairs(vim.fs.find({ ".nvim.lua", ".nvimrc", ".exrc" }, { type = "file", upward = true, limit = math.huge })) do
    local path = vim.uv.fs_realpath(file)
    local f = path and io.open(path, "rb")
    local contents = f and f:read("*a")
    if f then f:close() end
    if contents and trust[path] == vim.fn.sha256(contents) then
      if vim.endswith(path, ".lua") then
        assert(loadstring(contents, "@" .. path))()
      else
        vim.api.nvim_exec2(contents, {})
      end
    elseif contents and trust[path] ~= "!" then
      table.insert(untrusted, path)
    end
  end
  if #untrusted > 0 then
    vim.api.nvim_create_autocmd("VimEnter", {
      group = augroup,
      once = true,
      callback = vim.schedule_wrap(function()
        for _, path in ipairs(untrusted) do vim.cmd.sview(vim.fn.fnameescape(path)) end
        vim.notify("Untrusted project config: review it, then :trust (takes effect on restart); :trust ++deny stops asking", vim.log.levels.WARN)
      end),
    })
  end
end
