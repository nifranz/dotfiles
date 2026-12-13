-- lua/repos.lua
-- The workspace's git repositories: the repo the working folder sits in (if
-- any) and every repo in its subfolders, a few levels down -- a parent folder
-- of several repos is the usual layout. For each: its branch, how far it is
-- ahead / behind its upstream, and how many changes it has. Found again when
-- the working folder changes; the git numbers refresh in the background (on
-- focus, after a write, ...) and a `User NeoCodeRepos` event says when they
-- are new. Read by the file tree (branch next to a repo's folder), the
-- review's Repositories section and the repo picker (init.lua).

local M = {}

M.depth = 4 -- folder levels searched below the working folder
-- folders never searched: dependencies, tool caches, git's own data
local SKIP = {
  ['.git'] = true, node_modules = true, ['.terraform'] = true, ['.terragrunt-cache'] = true,
  ['.venv'] = true, venv = true, vendor = true, ['.cache'] = true, ['.direnv'] = true,
}

M.root = nil -- the (real) working folder the list was made for
M.repos = {} -- { path, name, branch, ahead, behind, changes } sorted by name
local gen = 0

local function real(p) return (p and vim.uv.fs_realpath(p)) or p end

local function fire()
  vim.api.nvim_exec_autocmds('User', { pattern = 'NeoCodeRepos', modeline = false })
end

--- Repo folders (real paths) for `cwd`: its own repo first, then nested ones.
local function discover(cwd)
  local found, seen = {}, {}
  local function add(p)
    p = real(p)
    if p and not seen[p] then seen[p] = true; found[#found + 1] = p end
  end
  local up = vim.fs.root(cwd, '.git')
  if up then add(up) end
  pcall(function() -- an unreadable folder just ends the search there
    for name in vim.fs.dir(cwd, { depth = M.depth, skip = function(d) return not SKIP[vim.fs.basename(d)] end }) do
      if vim.fs.basename(name) == '.git' then
        local dir = vim.fs.dirname(name)
        add(dir == '.' and cwd or vim.fs.joinpath(cwd, dir))
      end
    end
  end)
  return found
end

--- Display name: the path below the working folder ("apps/prod"), or the
--- folder's own name for the repo the working folder is in.
local function name_of(cwd, path)
  if path == cwd or not vim.startswith(path, cwd .. '/') then return vim.fs.basename(path) end
  return path:sub(#cwd + 2)
end

local function status(path, cb)
  local ok = pcall(vim.system, { 'git', '-C', path, 'status', '--porcelain=v2', '--branch' }, { text = true },
    function(r)
      local info = { ahead = 0, behind = 0, changes = 0, branch = nil, failed = r.code ~= 0 }
      local oid
      for line in (r.stdout or ''):gmatch('[^\n]+') do
        local head = line:match('^# branch%.head (.+)$')
        if head and head ~= '(detached)' then info.branch = head end
        oid = oid or line:match('^# branch%.oid (%x+)')
        local a, b = line:match('^# branch%.ab %+(%d+) %-(%d+)$')
        if a then info.ahead, info.behind = tonumber(a), tonumber(b) end
        if line:sub(1, 1) ~= '#' then info.changes = info.changes + 1 end
      end
      if not info.branch and oid then info.branch = oid:sub(1, 7) end -- detached: the commit
      cb(info)
    end)
  if not ok then cb({ ahead = 0, behind = 0, changes = 0, failed = true }) end
end

--- Find the repos again (when the working folder changed, or `rescan`) and
--- refresh every repo's git numbers in the background.
function M.refresh(rescan)
  local cwd = real(vim.fn.getcwd())
  gen = gen + 1
  local my = gen
  if rescan or M.root ~= cwd then
    local old = {}
    for _, r in ipairs(M.repos) do old[r.path] = r end
    local list = {}
    for _, p in ipairs(discover(cwd)) do
      list[#list + 1] = old[p] or { path = p, ahead = 0, behind = 0 }
      list[#list].name = name_of(cwd, p)
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    M.root, M.repos = cwd, list
  end
  local list = M.repos
  if #list == 0 then return fire() end
  local pending = #list
  for _, r in ipairs(list) do
    status(r.path, function(info)
      vim.schedule(function()
        if my ~= gen then return end -- a newer refresh is running
        r.branch, r.ahead, r.behind, r.changes, r.failed = info.branch, info.ahead, info.behind, info.changes, info.failed
        pending = pending - 1
        if pending == 0 then fire() end
      end)
    end)
  end
end

local timer
--- Refresh after `ms` of quiet (default 300): bursts of writes refresh once.
function M.refresh_soon(ms)
  if not timer then timer = vim.uv.new_timer() end
  timer:stop()
  timer:start(ms or 300, 0, vim.schedule_wrap(function() M.refresh() end))
end

--- The repos of the working folder (found now if it changed since).
function M.list()
  if M.root ~= real(vim.fn.getcwd()) then M.refresh() end
  return M.repos
end

--- The repo holding `path` (innermost), or nil.
function M.find(path)
  path = real(path)
  if not path then return nil end
  local best
  for _, r in ipairs(M.list()) do
    if (path == r.path or vim.startswith(path, r.path .. '/')) and (not best or #r.path > #best.path) then
      best = r
    end
  end
  return best
end

--- "main ↑2 ↓1": the branch and how far it is from its upstream.
function M.branch_label(r)
  if not (r and r.branch) then return '' end
  local s = r.branch
  if (r.ahead or 0) > 0 then s = s .. ' ↑' .. r.ahead end
  if (r.behind or 0) > 0 then s = s .. ' ↓' .. r.behind end
  return s
end

--- Keep the list fresh: new working folder, focus back, files written.
function M.setup()
  local group = vim.api.nvim_create_augroup('NeoCodeRepos', { clear = true })
  vim.api.nvim_create_autocmd('DirChanged', { group = group, callback = function() M.refresh() end })
  vim.api.nvim_create_autocmd('FocusGained', { group = group, callback = function() M.refresh_soon(50) end })
  vim.api.nvim_create_autocmd('BufWritePost', { group = group, callback = function() M.refresh_soon() end })
  vim.api.nvim_create_autocmd('VimEnter', {
    group = group,
    callback = function() vim.schedule(function() M.refresh() end) end,
  })
end

return M
