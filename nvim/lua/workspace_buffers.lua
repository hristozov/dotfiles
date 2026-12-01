local M = {}
local roots = {}
local state_dir = vim.fn.stdpath("state") .. "/workspace-buffers"
local save_pending = false
local exiting = false

local function normalize(dir)
  local absolute = vim.fn.fnamemodify(dir, ":p")
  return vim.fs.normalize(vim.uv.fs_realpath(absolute) or absolute)
end

local function state_file(dir)
  return state_dir .. "/" .. vim.fn.sha256(dir) .. ".json"
end

local function inside(file, dir)
  local prefix = dir == "/" and dir or dir .. "/"
  return file:sub(1, #prefix) == prefix
end

-- Restore the file list and return the preferred buffer to display.
function M.restore(dir)
  dir = normalize(dir)
  if not roots[dir] then
    local workspace = {}
    roots[dir] = workspace
    local ok, lines = pcall(vim.fn.readfile, state_file(dir))
    if not ok then return end
    local decoded, state = pcall(vim.json.decode, table.concat(lines, "\n"))
    if not decoded or type(state) ~= "table" or state.directory ~= dir
        or type(state.files) ~= "table" then return end
    for _, file in ipairs(state.files) do
      if type(file) == "string" and inside(file, dir) and vim.fn.filereadable(file) == 1 then
        local buf = vim.fn.bufadd(file)
        vim.bo[buf].buflisted = true
        if not workspace.active or file == state.active then workspace.active = file end
      end
    end
  end
  local active = roots[dir].active
  if active and vim.fn.filereadable(active) == 1 then
    local buf = vim.fn.bufnr(active)
    if buf > 0 and vim.bo[buf].buflisted then return buf end
  end
end

function M.open(dir)
  local buf = M.restore(dir)
  if buf then vim.api.nvim_set_current_buf(buf) end
end

local function remember_active(buf)
  if vim.bo[buf].buftype ~= "" then return end
  local file = vim.api.nvim_buf_get_name(buf)
  if file == "" or vim.fn.filereadable(file) == 0 then return end
  file = normalize(file)
  for dir, workspace in pairs(roots) do
    if inside(file, dir) then workspace.active = file end
  end
end

local function restore_current_directory()
  local dir = vim.fn.getcwd()
  M.restore(dir)
  -- VimR delivers its supplied paths after startup. Keep its initial window
  -- empty so it uses :edit rather than :tabedit for the requested directory;
  -- open_dir will then restore the visible file in that same tab.
  if not vim.g.gui_vimr and vim.api.nvim_buf_get_name(0) == ""
      and vim.bo.buftype == "" and not vim.bo.modified then
    M.open(dir)
  end
  remember_active(vim.api.nvim_get_current_buf())
end

local function save()
  vim.fn.mkdir(state_dir, "p")
  for dir, workspace in pairs(roots) do
    local files = {}
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.bo[buf].buflisted and vim.bo[buf].buftype == "" then
        local file = vim.api.nvim_buf_get_name(buf)
        if file ~= "" and vim.fn.filereadable(file) == 1 then
          file = normalize(file)
          if inside(file, dir) then files[#files + 1] = file end
        end
      end
    end
    table.sort(files)
    if not vim.tbl_contains(files, workspace.active) then workspace.active = files[1] end
    local target = state_file(dir)
    local temporary = target .. "." .. vim.fn.getpid() .. ".tmp"
    vim.fn.writefile({ vim.json.encode({ directory = dir, files = files, active = workspace.active }) }, temporary)
    local renamed, err = vim.uv.fs_rename(temporary, target)
    if not renamed then
      vim.fn.delete(temporary)
      error(err)
    end
  end
end

local function save_safely()
  if exiting then return end
  local ok, err = pcall(save)
  if not ok then vim.notify("Could not save workspace buffers: " .. tostring(err), vim.log.levels.WARN) end
end

-- Buffer events can fire before buflisted or the buffer name has changed.
-- Save on the next event-loop turn, while the GUI is still running.
local function schedule_save()
  if save_pending or exiting then return end
  save_pending = true
  vim.schedule(function()
    save_pending = false
    if not exiting then save_safely() end
  end)
end

function M.setup()
  exiting = false
  local group = vim.api.nvim_create_augroup("user_workspace_buffers", { clear = true })
  vim.api.nvim_create_autocmd("DirChanged", {
    group = group,
    -- Opening a saved buffer must run BufRead/FileType for syntax and LSP.
    nested = true,
    -- VimR also changes the directory through nvim_set_current_dir (global).
    callback = function()
      restore_current_directory()
      schedule_save()
    end,
  })
  vim.api.nvim_create_autocmd("VimEnter", {
    group = group,
    nested = true,
    callback = function()
      if vim.fn.argc() == 0 then restore_current_directory() end
    end,
  })
  vim.api.nvim_create_autocmd("BufEnter", {
    group = group,
    callback = function(args)
      remember_active(args.buf)
      schedule_save()
    end,
  })
  vim.api.nvim_create_autocmd({ "BufAdd", "BufDelete", "BufFilePost" }, {
    group = group,
    callback = schedule_save,
  })
  vim.api.nvim_create_autocmd({ "FocusLost", "UILeave", "QuitPre" }, {
    group = group,
    callback = save_safely,
  })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function()
      save_safely()
      exiting = true
    end,
  })
  -- Sourcing the config again should also register already-open workspaces.
  if vim.v.vim_did_enter == 1 then
    for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
      M.restore(vim.fn.getcwd(-1, vim.api.nvim_tabpage_get_number(tab)))
    end
    remember_active(vim.api.nvim_get_current_buf())
    schedule_save()
  end
end

return M
