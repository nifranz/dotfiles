-- lua/recent.lua
-- "Recent projects": remembers the directories you work in and lets you hop between them.
--
--   nvim <dir>  opens <dir> as a workspace: it becomes the cwd, the file tree roots
--               there, and the dir is remembered. (A bare directory argument would
--               otherwise just leave an empty buffer behind, since netrw is off.)
--   nvim        with no arguments starts on the home page (init.lua), which lists
--               the recent directories -- 1..5 there open one.
--   :Recent     a picker of the recently used directories, the start dir pinned as
--               a special top entry (also Cmd+R).
--
-- Remembered dirs live in a JSON file at stdpath('state')/recent-dirs.json.
-- The UI uses fzf-lua and the tree window nvim-tree -- both already part of the config.

local M = {}

M.max_entries = 20 -- how many dirs to remember

local function state_file()
  return vim.fn.stdpath('state') .. '/recent-dirs.json'
end

-- absolute, symlink-resolved identity of a dir, so `proj`, `proj/` and `~/proj`
-- all collapse to the same entry
local function canonical(dir)
  return vim.uv.fs_realpath(dir) or vim.fs.normalize(vim.fs.abspath(dir))
end

-- Snapshots taken at config-load time, before nvim processes file arguments:
-- nvim-tree's directory hijack :cd's into a directory argument and rewrites
-- the argument list while startup processes it, so by VimEnter the process cwd
-- and argv() no longer show what `nvim` was actually launched with.
local start_cwd = vim.uv.cwd()
local start_argv = vim.fn.argv()

--- The launch arguments, however argv() looks right now.
local function launch_args()
  if #start_argv > 0 then return start_argv end
  return vim.fn.argv()
end

--- CLI argument -> absolute real path, or nil if it does not exist.
-- Relative args were typed against the launch cwd, so try that first.
local function resolve(a)
  if a == nil or a == '' then return nil end
  if a:sub(1, 1) == '/' then return vim.uv.fs_realpath(a) end
  return vim.uv.fs_realpath(start_cwd .. '/' .. a) or vim.uv.fs_realpath(a)
end

-- remembered dirs, most recent first, minus any that no longer exist
local function read()
  local f = io.open(state_file(), 'r')
  if not f then return {} end
  local ok, list = pcall(vim.json.decode, f:read('*a'))
  f:close()
  if type(list) ~= 'table' then return {} end
  local out = {}
  for _, d in ipairs(list) do
    if type(d) == 'string' and vim.fn.isdirectory(d) == 1 then out[#out + 1] = d end
  end
  return out
end

local function write(list)
  vim.fn.mkdir(vim.fn.fnamemodify(state_file(), ':h'), 'p')
  local f = io.open(state_file(), 'w')
  if f then
    f:write(vim.json.encode(list))
    f:close()
  end
end

--- Remember a dir: move it to the front, drop the oldest beyond max_entries.
function M.add(dir)
  dir = canonical(dir)
  local list = vim.tbl_filter(function(d) return d ~= dir end, read())
  table.insert(list, 1, dir)
  if #list > M.max_entries then list = vim.list_slice(list, 1, M.max_entries) end
  write(list)
end

--- Opening a plain file remembers its project: the nearest ancestor holding .git.
function M.remember_file(file)
  if file == '' or file == '-' then return end
  local abs = resolve(file)
  if not abs then return end
  local root = vim.fs.root(abs, { '.git' })
  if root then M.add(root) end
end

--- Picker items: the current dir first, then the remembered ones.
function M.entries()
  local cwd = canonical(vim.uv.cwd())
  local items = { { path = cwd, current = true } }
  for _, d in ipairs(read()) do
    if d ~= cwd then items[#items + 1] = { path = d } end
  end
  return items
end

--- Make `dir` the active project: chdir to it and root the file tree there.
function M.open(dir)
  M.add(dir)
  if not pcall(vim.fn.chdir, dir) then -- chdir() throws E344 on a bad dir
    return vim.notify('recent: cannot chdir to ' .. dir, vim.log.levels.ERROR)
  end
  local api = require('nvim-tree.api')
  if api.tree.is_visible() then
    api.tree.change_root(dir)
  else
    api.tree.open()
  end
  -- nothing to edit? focus the tree so browsing can start right away
  local buf = vim.api.nvim_get_current_buf()
  if vim.api.nvim_buf_get_name(buf) == '' and not vim.bo[buf].modified then
    api.tree.focus()
  end
end

--- Handles `nvim <dir>`: every directory argument is remembered and the first
-- one becomes the workspace. A directory argument leaves a "phantom" buffer
-- behind (netrw is disabled): hide it if it is on screen, wipe it and the
-- stale argument-list entries -- whether or not the tree hijack already
-- took over the window.
function M.workspace()
  local dirs = {}
  for _, a in ipairs(launch_args()) do
    local d = resolve(a)
    if d and vim.fn.isdirectory(d) == 1 then dirs[#dirs + 1] = d end
  end
  for _, d in ipairs(dirs) do M.add(d) end -- remember them all; open() re-adds the first

  local cur = vim.api.nvim_get_current_buf()
  if vim.fn.isdirectory(vim.api.nvim_buf_get_name(cur)) == 1 then
    vim.cmd.enew() -- phantom is on screen: switch to a fresh empty buffer first
    cur = vim.api.nvim_get_current_buf()
  end
  for _, b in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
    if b.bufnr ~= cur and b.name ~= '' and not vim.bo[b.bufnr].modified
      and vim.fn.bufwinid(b.bufnr) == -1 and vim.fn.isdirectory(b.name) == 1 then
      pcall(vim.api.nvim_buf_delete, b.bufnr, { force = false })
    end
  end
  while vim.fn.argc() > 0 do -- the arglist still points at the wiped buffers
    if not pcall(vim.cmd, 'argdelete') then break end
  end

  if dirs[1] then M.open(dirs[1]) end
end

--- fzf picker over the recent dirs, current dir pinned to the top.
function M.pick()
  local by_line, lines = {}, {}
  for _, it in ipairs(M.entries()) do
    local label = vim.fn.fnamemodify(it.path, ':~')
    if it.current then label = label .. '  (current)' end
    by_line[label] = it.path
    lines[#lines + 1] = label
  end
  require('fzf-lua').fzf_exec(lines, {
    prompt = 'Projects> ',
    actions = {
      ['default'] = function(sel)
        local path = sel[1] and by_line[sel[1]]
        if path then M.open(path) end
      end,
    },
  })
end

--- What startup means, wired to VimEnter in init.lua:
-- bare nvim -> nothing here (the home page is the start screen and lists the
-- recent dirs), dir arg -> workspace, file arg -> remember its project.
function M.on_startup()
  local args = launch_args()
  if #args == 0 then return end
  local dir = resolve(args[1])
  if dir and vim.fn.isdirectory(dir) == 1 then
    M.workspace()
  else
    M.remember_file(args[1])
  end
end

return M
