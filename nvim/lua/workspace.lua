local M = {}
local resession = require("resession")

local function normalize(path)
  path = vim.fn.fnamemodify(path, ":p")
  return vim.fs.normalize(vim.uv.fs_realpath(path) or path)
end

local function inside(file, dir)
  return vim.startswith(file, dir == "/" and dir or dir .. "/")
end

function M.scratch_dir(dir)
  return vim.fn.stdpath("data") .. "/scratch/" .. vim.fn.sha256(normalize(dir or vim.fn.getcwd()))
end

function M.includes(buf, dir)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then return false end
  if vim.bo[buf].buftype ~= "" then return false end
  dir = normalize(dir or vim.fn.getcwd())
  local file = vim.api.nvim_buf_get_name(buf)
  if file == "" then return false end
  file = normalize(file)
  return (vim.bo[buf].buflisted and inside(file, dir)) or inside(file, M.scratch_dir(dir))
end

local function scratch_root()
  Snacks.config.scratch.root = M.scratch_dir()
end

function M.open(dir)
  dir = normalize(dir)
  local name = vim.fn.sha256(dir)
  scratch_root()
  if vim.tbl_contains(resession.list(), name) then
    -- Tab sessions reuse an empty tab and leave other workspaces alone.
    resession.load(name, { reset = false })
  else
    resession.save_tab(name, { notify = false })
  end
  vim.t.workspace_directory = dir
end

function M.save()
  if resession.is_loading() then return end
  -- Snacks normally writes on BufHidden. Also cover quitting while the
  -- scratchpad is still visible, including VimR's forced GUI quit.
  local root = vim.fn.stdpath("data") .. "/scratch"
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].modified
        and inside(vim.api.nvim_buf_get_name(buf), root) then
      vim.api.nvim_buf_call(buf, function() vim.cmd("silent write") end)
    end
  end
  resession.save_all({ notify = false })
end

function M.setup()
  resession.setup({
    dir = "workspaces",
    autosave = { enabled = true, notify = false },
    buf_filter = function(buf)
      -- Scratchpads have their own Snacks picker and backing files. Keeping
      -- floating pads out of the session avoids restoring them as editor panes.
      return vim.bo[buf].buftype == "" and vim.bo[buf].buflisted
          and vim.api.nvim_buf_get_name(buf) ~= ""
          and vim.fn.isdirectory(vim.api.nvim_buf_get_name(buf)) == 0
          and not inside(vim.api.nvim_buf_get_name(buf), vim.fn.stdpath("data") .. "/scratch")
    end,
    tab_buf_filter = function(tab, buf)
      return M.includes(buf, vim.fn.getcwd(-1, vim.api.nvim_tabpage_get_number(tab)))
    end,
  })
  local group = vim.api.nvim_create_augroup("user_workspaces", { clear = true })
  vim.api.nvim_create_autocmd({ "TabEnter", "DirChanged" }, { group = group, callback = scratch_root })
  vim.api.nvim_create_autocmd("StdinReadPre", {
    group = group,
    callback = function() vim.g.using_stdin = true end,
  })
  vim.api.nvim_create_autocmd({ "FocusLost", "UILeave", "QuitPre", "VimLeavePre" }, {
    group = group,
    callback = function()
      local ok, err = pcall(M.save)
      if not ok then vim.notify("Could not save workspace: " .. tostring(err), vim.log.levels.ERROR) end
    end,
  })
  scratch_root()
end

return M
