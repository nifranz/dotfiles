-- lua/gitpanel.lua
-- A small "Source Control" panel: lists changed files of every git repo under
-- the folder Neovim was started in (plus the repo you're inside, if any).
--
--   <CR>  open file with a side-by-side diff against HEAD
--   o     open file only
--   s     stage file        u  unstage file
--   r     refresh           q  close panel

local M = {}
local ns = vim.api.nvim_create_namespace('gitpanel')
local state = { buf = nil, win = nil, items = {} }

local SKIP = { ['node_modules'] = true, ['.git'] = true, ['.terraform'] = true, ['.venv'] = true, ['venv'] = true }

local function git(args, cwd)
  local cmd = vim.list_extend({ 'git', '-C', cwd }, args)
  local r = vim.system(cmd, { text = true }):wait()
  return r.code == 0 and r.stdout or nil
end

function M.find_repos(root)
  root = vim.fs.normalize(root or vim.fn.getcwd())
  local repos, seen = {}, {}
  local function add(p)
    p = vim.fs.normalize(p)
    if not seen[p] then seen[p] = true; table.insert(repos, p) end
  end
  local top = git({ 'rev-parse', '--show-toplevel' }, root)
  if top then add(vim.trim(top)) end
  for name in vim.fs.dir(root, { depth = 4, skip = function(d) return not SKIP[vim.fs.basename(d)] end }) do
    if vim.fs.basename(name) == '.git' then
      local parent = vim.fs.dirname(name)
      add(parent == '.' and root or vim.fs.joinpath(root, parent))
    end
  end
  table.sort(repos)
  return repos
end

local function status(repo)
  local out = git({ 'status', '--porcelain=v1', '-z', '--untracked-files=all' }, repo)
  local files = {}
  if not out then return files end
  local parts = vim.split(out, '\0', { plain = true, trimempty = true })
  local i = 1
  while i <= #parts do
    local xy, path = parts[i]:sub(1, 2), parts[i]:sub(4)
    table.insert(files, { xy = xy, path = path })
    if xy:find('[RC]') then i = i + 1 end -- renames/copies carry the old path as next entry
    i = i + 1
  end
  return files
end

local function hl_for(xy)
  if xy == '??' or xy:find('A') then return 'Added' end
  if xy:find('D') then return 'Removed' end
  return 'Changed'
end

function M.render()
  local buf = state.buf
  if not (buf and vim.api.nvim_buf_is_valid(buf)) then return end
  local root = vim.fs.normalize(vim.fn.getcwd())
  local lines, hls, items = {}, {}, {}
  for _, repo in ipairs(M.find_repos(root)) do
    local branch = vim.trim(git({ 'branch', '--show-current' }, repo) or '')
    local files = status(repo)
    local name = repo == root and vim.fs.basename(repo) or (vim.fs.relpath(root, repo) or repo)
    local suffix = #files == 0 and '  ✓' or ('  ' .. #files)
    table.insert(lines, name .. (branch ~= '' and ('  ' .. branch) or '') .. suffix)
    items[#lines] = { repo = repo }
    table.insert(hls, { #lines, 'Directory' })
    for _, f in ipairs(files) do
      table.insert(lines, '  ' .. f.xy .. ' ' .. f.path)
      items[#lines] = { repo = repo, path = f.path, xy = f.xy }
      table.insert(hls, { #lines, hl_for(f.xy) })
    end
  end
  if #lines == 0 then lines = { 'No git repos under', root } end

  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, h in ipairs(hls) do
    vim.api.nvim_buf_set_extmark(buf, ns, h[1] - 1, 0, { end_col = #lines[h[1]], hl_group = h[2] })
  end
  state.items = items
end

-- First normal editing window (not the tree, the panel, a diff pane or a float).
function M.main_win()
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local b = vim.api.nvim_win_get_buf(w)
    if vim.bo[b].buftype == '' and vim.bo[b].filetype ~= 'NvimTree'
      and vim.api.nvim_win_get_config(w).relative == '' then
      return w
    end
  end
end

local function close_diffs()
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(w)):match('^gitsigns://') then
      pcall(vim.api.nvim_win_close, w, true)
    end
  end
  vim.cmd('diffoff!')
end

local function current_item()
  return state.items[vim.api.nvim_win_get_cursor(0)[1]]
end

local function open_item(with_diff)
  local it = current_item()
  if not (it and it.path) then return end
  if it.xy:find('D') then return vim.notify('File was deleted', vim.log.levels.INFO) end
  close_diffs()
  local w = M.main_win()
  if w then
    vim.api.nvim_set_current_win(w)
  else
    vim.cmd('botright vnew')
    vim.bo.bufhidden = 'wipe'
  end
  vim.cmd.edit(vim.fn.fnameescape(vim.fs.joinpath(it.repo, it.path)))
  if not with_diff or it.xy == '??' or it.xy:find('A') then return end
  -- gitsigns attaches asynchronously; wait for it, then open the diff.
  local buf, tries = vim.api.nvim_get_current_buf(), 0
  local function try()
    tries = tries + 1
    if vim.b[buf].gitsigns_status_dict then
      require('gitsigns').diffthis('HEAD')
    elseif tries < 40 then
      vim.defer_fn(try, 50)
    end
  end
  try()
end

local function git_file(args)
  local it = current_item()
  if not (it and it.path) then return end
  git(vim.list_extend(args, { '--', it.path }), it.repo)
  M.render()
end

local function setup_buf()
  local buf = vim.api.nvim_create_buf(false, true) -- unlisted scratch buffer
  vim.bo[buf].filetype = 'gitpanel'
  vim.bo[buf].bufhidden = 'hide'
  local o = { buffer = buf, nowait = true }
  vim.keymap.set('n', '<CR>', function() open_item(true) end, o)
  vim.keymap.set('n', 'o', function() open_item(false) end, o)
  vim.keymap.set('n', 's', function() git_file({ 'add' }) end, o)
  vim.keymap.set('n', 'u', function() git_file({ 'restore', '--staged' }) end, o)
  vim.keymap.set('n', 'r', M.render, o)
  vim.keymap.set('n', 'q', M.close, o)
  return buf
end

function M.is_open()
  return state.win ~= nil and vim.api.nvim_win_is_valid(state.win)
end

function M.attach(win)
  if M.is_open() and state.win ~= win then pcall(vim.api.nvim_win_close, state.win, true) end
  if not (state.buf and vim.api.nvim_buf_is_valid(state.buf)) then state.buf = setup_buf() end
  vim.api.nvim_win_set_buf(win, state.buf)
  state.win = win
  local wo = vim.wo[win]
  wo.number, wo.relativenumber, wo.signcolumn = false, false, 'no'
  wo.cursorline, wo.wrap, wo.winfixwidth, wo.list = true, false, true, false
  wo.statusline = ' Changes'
  M.render()
end

function M.focus()
  if M.is_open() then vim.api.nvim_set_current_win(state.win) end
end

function M.close()
  if M.is_open() then pcall(vim.api.nvim_win_close, state.win, true) end
  state.win = nil
end

-- Keep the panel fresh.
vim.api.nvim_create_autocmd({ 'BufWritePost', 'FocusGained', 'ShellCmdPost' }, {
  callback = function() if M.is_open() then M.render() end end,
})

return M
