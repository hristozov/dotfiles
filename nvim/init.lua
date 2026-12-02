-- Minimal Neovim config

vim.g.mapleader = " "

local opt = vim.opt

-- UI
opt.number = true
opt.relativenumber = false
opt.signcolumn = "yes"
opt.cursorline = true
opt.termguicolors = true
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

-- Terminal (Ghostty tab) title: name of the file being edited, "+" if
-- modified. Remembers the last file buffer, so focusing the tree, a picker or
-- a help window doesn't replace it.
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
  return name .. (vim.bo[buf].modified and " +" or "") .. " — nvim"
end
opt.title = true
opt.titlestring = "%{v:lua.user_title()}"

-- Editing
opt.expandtab = true
opt.shiftwidth = 4
opt.tabstop = 4
opt.smartindent = true
opt.textwidth = 80
opt.undofile = true
opt.mouse = "a"
opt.clipboard = "unnamedplus"
opt.spelllang = { "en", "bg" } -- used whenever spell is on

-- Completion: built-in autocomplete menu as you type (buffer words; LSP is
-- added per buffer on LspAttach). Ctrl-y accepts, Ctrl-e dismisses.
opt.autocomplete = true
opt.complete = ".^5,w^5,b^5,u^5"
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
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>")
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

vim.api.nvim_create_autocmd("FileType", {
  group = augroup,
  pattern = { "markdown", "text" },
  callback = function()
    vim.opt_local.spell = true
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  group = augroup,
  pattern = "gitcommit",
  callback = function()
    vim.opt_local.spell = true
    vim.opt_local.spelllang = "en"
    vim.opt_local.textwidth = 72
  end,
})

-- File browser: nvim-tree sidebar that follows the current file (netrw can't
-- reveal a file in its tree). Netrw is disabled so it doesn't compete.
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- nvim-web-devicons: per-filetype icons in the tree and fzf-lua (needs a Nerd
-- Font; Ghostty has the symbols built in, VimR needs one set as its font)
vim.pack.add({
  "https://github.com/nvim-tree/nvim-web-devicons",
  "https://github.com/nvim-tree/nvim-tree.lua",
})
-- Remember manual tree resizing across restarts, even if the tree is closed
-- before quitting. Keep 30 columns as the default until a width is saved.
local tree_width_file = vim.fn.stdpath("state") .. "/nvim-tree-width"
local tree_width = 30
local width_ok, saved_width = pcall(vim.fn.readfile, tree_width_file)
if width_ok then
  local width = tonumber(saved_width[1])
  if width and width > 0 and width == math.floor(width) then tree_width = width end
end

local function remember_tree_width()
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].filetype == "NvimTree" then
      tree_width = vim.api.nvim_win_get_width(win)
      return
    end
  end
end

vim.api.nvim_create_autocmd("WinResized", { callback = remember_tree_width })
vim.api.nvim_create_autocmd("VimLeavePre", {
  callback = function()
    remember_tree_width()
    vim.fn.mkdir(vim.fn.fnamemodify(tree_width_file, ":h"), "p")
    vim.fn.writefile({ tostring(tree_width) }, tree_width_file)
  end,
})

require("nvim-tree").setup({
  sync_root_with_cwd = true,
  respect_buf_cwd = true,
  update_focused_file = { enable = true }, -- expand to and select current file
  hijack_directories = { enable = false }, -- `nvim <dir>` is handled below
  view = { width = function() return tree_width end },
  actions = {
    open_file = { resize_window = false },
  },
})
local tree = require("nvim-tree.api").tree
vim.keymap.set("n", "<leader>t", tree.toggle, { desc = "Toggle file tree" })

-- Quit the whole editor from any window, including the tree. Use an exact
-- command-line abbreviation so search text and longer commands are untouched.
-- Neovim still checks unsaved buffers; :q! expands to :qa! without writing
-- files. Ordinary file edits are not recovered after discarding them.
vim.cmd([[cnoreabbrev <expr> q getcmdtype() == ':' && getcmdline() ==# 'q' ? 'qa' : 'q']])
vim.cmd([[cnoreabbrev <expr> quit getcmdtype() == ':' && getcmdline() ==# 'quit' ? 'qall' : 'quit']])

vim.api.nvim_create_user_command("Bdelete", function(args)
  local buffers = {}
  if #args.fargs == 0 then buffers[1] = vim.api.nvim_get_current_buf() end
  for _, name in ipairs(args.fargs) do
    local buf = vim.fn.bufnr(name)
    if buf < 1 then
      vim.notify("No matching buffer: " .. name, vim.log.levels.ERROR)
      return
    end
    buffers[#buffers + 1] = buf
  end
  for _, buf in ipairs(buffers) do
    local ok, err = pcall(Snacks.bufdelete, { buf = buf, force = args.bang })
    if not ok then
      vim.notify(tostring(err), vim.log.levels.ERROR)
      return
    end
  end
end, { bang = true, nargs = "*", complete = "buffer", desc = "Close buffers while keeping splits" })
vim.cmd([[cnoreabbrev <expr> bd getcmdtype() == ':' && getcmdline() ==# 'bd' ? 'Bdelete' : 'bd']])
vim.cmd([[cnoreabbrev <expr> bdelete getcmdtype() == ':' && getcmdline() ==# 'bdelete' ? 'Bdelete' : 'bdelete']])

-- Opening a directory (`nvim <dir>`, `vimr <dir>`, `:e <dir>`): cd into it,
-- replace the directory buffer with an empty one and show the tree rooted
-- there as a sidebar, instead of a directory listing taking over the window
vim.pack.add({
  "https://github.com/folke/snacks.nvim",
  "https://github.com/stevearc/resession.nvim",
})
local workspace = require("workspace")
require("snacks").setup({
  image = { enabled = true },
  input = { enabled = true },
  picker = {
    enabled = true,
    ui_select = false, -- fzf still handles code actions and the other pickers
    sources = {
      buffers = {
        hidden = true, -- Snacks unlists scratchpads when hidden
        sort_lastused = true,
        filter = { filter = function(item) return workspace.includes(item.buf) end },
      },
    },
  },
  scratch = { ft = "markdown", filekey = { branch = false } },
})
workspace.setup()

local function open_dir(dir, dirbuf)
  dir = vim.fn.fnamemodify(dir, ":p")
  workspace.save()
  tree.close()
  vim.cmd.tcd(vim.fn.fnameescape(dir))
  vim.cmd.enew()
  local placeholder = vim.api.nvim_get_current_buf()
  pcall(vim.api.nvim_buf_delete, dirbuf, { force = true })
  workspace.open(dir)
  -- If a restored file took the window, drop the empty placeholder so
  -- :bnext doesn't visit it (the buffer picker already hides it).
  if vim.api.nvim_get_current_buf() ~= placeholder
      and vim.api.nvim_buf_is_valid(placeholder)
      and vim.api.nvim_buf_get_name(placeholder) == ""
      and not vim.bo[placeholder].modified
      and #vim.fn.win_findbuf(placeholder) == 0 then
    pcall(vim.api.nvim_buf_delete, placeholder, {})
  end
  tree.open()
  tree.change_root(dir) -- open() ignores the path if the tree is already open
end

vim.api.nvim_create_autocmd("VimEnter", {
  group = augroup,
  nested = true, -- restored files need BufRead/FileType for syntax and LSP
  callback = function()
    local dir = vim.fn.argv(0)
    if vim.fn.argc() == 0 and not vim.g.gui_vimr and not vim.g.using_stdin then
      workspace.open(vim.fn.getcwd())
      return
    end
    if vim.fn.argc() ~= 1 or vim.fn.isdirectory(dir) == 0 then return end
    vim.cmd("%argdelete")
    open_dir(dir, vim.api.nvim_get_current_buf())
  end,
})

-- After startup (VimR opens `vimr <dir>` this way, not as an argument)
vim.api.nvim_create_autocmd("BufEnter", {
  group = augroup,
  callback = function(args)
    if vim.v.vim_did_enter == 0 then return end
    local dir = vim.api.nvim_buf_get_name(args.buf)
    if dir == "" or vim.fn.isdirectory(dir) == 0 then return end
    vim.schedule(function() open_dir(dir, args.buf) end)
  end,
})

-- Plugins (built-in vim.pack; versions pinned in nvim-pack-lock.json)
vim.pack.add({ "https://github.com/ibhagwan/fzf-lua" })

local fzf = require("fzf-lua")
fzf.setup({})
fzf.register_ui_select() -- use fzf for code actions and other pickers

vim.keymap.set("n", "<leader><leader>", fzf.files, { desc = "Find files" })
vim.keymap.set("n", "<leader>?", fzf.keymaps, { desc = "Search keymaps" })
vim.keymap.set("n", "<leader>/", fzf.live_grep, { desc = "Search in files" })
vim.keymap.set("x", "<leader>/", fzf.grep_visual, { desc = "Search selected text in files" })
vim.keymap.set("n", "<leader>b", function() Snacks.picker.buffers() end, { desc = "Open buffers" })
vim.keymap.set("n", "<leader>n", function() Snacks.scratch() end, { desc = "Open scratchpad (count selects pad)" })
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
-- blocks, lists, checkboxes) in normal mode; the cursor line and insert mode
-- show the raw text. `:RenderMarkdown toggle` switches it off/on.
vim.pack.add({ "https://github.com/MeanderingProgrammer/render-markdown.nvim" })
require("render-markdown").setup({
  -- Default "hide" conceals the closing ``` line, which is where snacks hangs
  -- the Mermaid image, so the diagram disappeared; "thin" draws it as a line
  code = { border = "thin" },
})

-- peek.nvim: live markdown preview (GitHub style, Mermaid) in the default
-- browser; <leader>mp toggles it. Needs deno (nvim/link.sh checks). Its web
-- part must be built after install/update; vim.pack has no build hook, so do
-- it on PackChanged (defined before vim.pack.add so the first install sees it).
vim.api.nvim_create_autocmd("PackChanged", {
  callback = function(ev)
    local d = ev.data
    if d.spec.name == "peek.nvim" and (d.kind == "install" or d.kind == "update") then
      vim.system({ "deno", "task", "--quiet", "build:fast" }, { cwd = d.path }):wait()
    end
  end,
})
vim.pack.add({ "https://github.com/toppair/peek.nvim" })
require("peek").setup({ app = "browser" })
vim.keymap.set("n", "<leader>mp", function()
  local peek = require("peek")
  if peek.is_open() then peek.close() else peek.open() end
end, { desc = "Markdown preview in browser (toggle)" })

-- LSP (built-in client; servers must be on PATH)
vim.lsp.config("rust_analyzer", {
  cmd = { "rust-analyzer" },
  filetypes = { "rust" },
  root_markers = { "Cargo.toml", "rust-project.json", ".git" },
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

vim.api.nvim_create_autocmd("LspAttach", {
  group = augroup,
  callback = function(args)
    local map = function(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { buffer = args.buf, desc = desc })
    end
    map("gd", vim.lsp.buf.definition, "Go to definition")
    map("grr", fzf.lsp_references, "References")
    map("gD", vim.lsp.buf.declaration, "Go to declaration")
    map("<leader>f", function() vim.lsp.buf.format({ async = true }) end, "Format buffer")

    -- Feed LSP items into the autocomplete menu (via omnifunc, "o" source);
    -- enable() adds snippet expansion and auto-imports on accept
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client and client:supports_method("textDocument/completion") then
      vim.lsp.completion.enable(true, client.id, args.buf)
      local cpt = vim.bo[args.buf].complete
      if not vim.tbl_contains(vim.split(cpt, ","), "o") then
        vim.bo[args.buf].complete = "o," .. cpt
      end
    end
    vim.diagnostic.config({ virtual_text = true })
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

-- Briefly highlight yanked text
vim.api.nvim_create_autocmd("TextYankPost", {
  group = augroup,
  callback = function() vim.hl.on_yank() end,
})
