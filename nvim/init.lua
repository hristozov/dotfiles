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
-- A lone leader should not move the cursor.
vim.keymap.set({ "n", "x" }, "<Space>", "<Nop>")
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

-- Quit the whole editor from any window, including the tree. Use an exact
-- command-line abbreviation so search text and longer commands are untouched.
-- Neovim still checks unsaved buffers; :q! expands to :qa! without writing
-- files. Ordinary file edits are not recovered after discarding them.
vim.cmd([[cnoreabbrev <expr> q getcmdtype() == ':' && getcmdline() ==# 'q' ? 'qa' : 'q']])
vim.cmd([[cnoreabbrev <expr> quit getcmdtype() == ':' && getcmdline() ==# 'quit' ? 'qall' : 'quit']])

-- Snacks owns directory opening, the explorer, pickers, input and scratchpads.
vim.pack.add({
  "https://github.com/nvim-tree/nvim-web-devicons",
  "https://github.com/folke/snacks.nvim",
  "https://github.com/stevearc/resession.nvim",
})
require("snacks").setup({
  explorer = { enabled = true },
  picker = {
    enabled = true,
    sources = {
      buffers = { filter = { cwd = true } }, -- MRU sorting and Ctrl-x are built in
      explorer = {
        layout = { layout = { width = 30 } },
        win = {
          list = {
            keys = {
              ["<C-]>"] = "tcd",
              ["<2-RightMouse>"] = "tcd",
              ["-"] = "explorer_up",
              ["R"] = "explorer_update",
              ["W"] = "explorer_close_all",
              ["q"] = "close",
            },
          },
        },
        on_show = function(picker)
          local tab = vim.api.nvim_get_current_tabpage()
          if picker:cwd() ~= vim.fn.getcwd(-1, 0) then
            vim.cmd.tcd(vim.fn.fnameescape(picker:cwd()))
          end
          -- Snacks currently broadcasts DirChanged to every explorer. Keep
          -- each sidebar rooted at its own tab's cwd, including after :tcd -.
          picker.list.win:on("DirChanged", function()
            if picker.closed or not vim.api.nvim_tabpage_is_valid(tab) then return end
            local cwd = vim.fn.getcwd(-1, vim.api.nvim_tabpage_get_number(tab))
            if picker:cwd() ~= cwd then
              picker:set_cwd(cwd)
              picker:find()
            end
          end)
        end,
      },
    },
  },
  image = { enabled = true },
  input = { enabled = true },
  scratch = { ft = "markdown", filekey = { branch = false } }, -- per directory
})

-- Resession saves tab workspaces; Snacks handles ordinary directory browsing.
-- Use :Workspace [directory] to open/restore one explicitly. A fresh storage
-- directory leaves old nvim-tree layouts alone.
local resession = require("resession")
resession.setup({
  dir = "workspaces",
  autosave = { enabled = true, notify = false },
  tab_buf_filter = function(tab, buf)
    local dir = vim.fn.getcwd(-1, vim.api.nvim_tabpage_get_number(tab))
    return vim.startswith(vim.api.nvim_buf_get_name(buf), dir:sub(-1) == "/" and dir or dir .. "/")
  end,
})
vim.api.nvim_create_user_command("Workspace", function(args)
  local dir = vim.fs.normalize(vim.fn.fnamemodify(args.args ~= "" and args.args or vim.fn.getcwd(-1, 0), ":p"))
  if vim.fn.isdirectory(dir) == 0 then
    vim.notify("Not a directory: " .. dir, vim.log.levels.ERROR)
    return
  end
  resession.save_all({ notify = false })
  if vim.api.nvim_buf_get_name(0) ~= "" or vim.bo.modified
      or vim.fn.line("$") ~= 1 or vim.fn.getline(1) ~= ""
      or #vim.api.nvim_tabpage_list_wins(0) ~= 1 then
    vim.cmd.tabnew()
  end
  vim.cmd.tcd(vim.fn.fnameescape(dir))
  if not pcall(resession.load, dir, { reset = false }) then
    resession.save_tab(dir, { notify = false })
  end
  Snacks.explorer()
end, { nargs = "?", complete = "dir", desc = "Open a saved directory workspace in a tab", force = true })
vim.keymap.set("n", "<leader>ws", function()
  resession.save_tab(vim.fn.getcwd(-1, 0), { notify = false })
end, { desc = "Save tab workspace" })
vim.keymap.set("n", "<leader>wl", function() resession.load(nil, { reset = false }) end, { desc = "Load workspace" })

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
-- Familiar shortcuts, using Snacks' built-in sources.
local picker = Snacks.picker
vim.keymap.set("n", "<leader>t", function() Snacks.explorer() end, { desc = "Toggle file tree" })
vim.keymap.set("n", "<leader><leader>", picker.files, { desc = "Find files" })
vim.keymap.set("n", "<leader>?", picker.keymaps, { desc = "Search keymaps" })
vim.keymap.set("n", "<leader>/", picker.grep, { desc = "Search in files" })
vim.keymap.set("x", "<leader>/", picker.grep_word, { desc = "Search selected text in files" })
vim.keymap.set("n", "<leader>b", picker.buffers, { desc = "Open buffers in this workspace" })

vim.keymap.set("n", "<leader>n", function() Snacks.scratch() end, { desc = "Toggle scratchpad (count selects pad)" })
vim.keymap.set("n", "<leader>N", function() Snacks.scratch.select() end, { desc = "Saved scratchpads" })

-- Ctrl-` / Ctrl-Shift-`: next / previous buffer. Ghostty sends these as
-- distinct keys because Neovim turns on the kitty keyboard protocol (without
-- it Ctrl-` would arrive as Ctrl-Space). From the tree, switch in the
-- previous window instead of replacing the tree.
local function cycle_buffer(cmd)
  return function()
    if vim.bo.filetype:match("^snacks_picker") then vim.cmd.wincmd("p") end
    vim.cmd(cmd)
  end
end
vim.keymap.set("n", "<C-`>", cycle_buffer("bnext"), { desc = "Next buffer" })
vim.keymap.set("n", "<C-S-`>", cycle_buffer("bprevious"), { desc = "Previous buffer" })
vim.keymap.set("n", "<C-~>", cycle_buffer("bprevious"), { desc = "Previous buffer" })
vim.keymap.set("n", "<leader>r", picker.resume, { desc = "Resume last picker" })
vim.keymap.set("n", "<leader>s", picker.lsp_symbols, { desc = "Symbols in file" })
vim.keymap.set("n", "<leader>S", picker.lsp_workspace_symbols, { desc = "Symbols in workspace" })
vim.keymap.set("n", "<leader>d", picker.diagnostics, { desc = "Diagnostics" })
vim.keymap.set("n", "<leader>gh", picker.git_log_file, { desc = "Current file git history" })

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
vim.diagnostic.config({ virtual_text = true })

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
    map("grr", picker.lsp_references, "References")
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
