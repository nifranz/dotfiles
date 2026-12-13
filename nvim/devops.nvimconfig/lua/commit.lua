-- lua/commit.lua
-- The commit window (Space g c): a floating window to write a commit message
-- and commit -- to every repo of the folder that has staged changes, so one
-- message covers a feature spread over several repos (staging is how you
-- choose what goes in). Nothing staged anywhere: the current repo's tracked
-- changes (git commit -a; new files stay out).
--
-- Conventional Commits built in: at the start of the first line a menu of
-- the types (feat, fix, ...), after "type(" the scopes your repos used
-- before; a hint at the end of the line says whether it is one. Emoji by
-- shortcode: ":spar" offers the gitmoji list, a complete ":sparkles:" turns
-- into ✨. Lines starting with # are left out, like git's own template.
--
--   Ctrl-S / Cmd+S  commit        q / Esc (normal mode)  cancel, draft kept
--   Tab / Enter     take the highlighted suggestion

local Repos = require('repos')

local M = {}

M.TYPES = {
  { 'feat', 'A new feature' },
  { 'fix', 'A bug fix' },
  { 'docs', 'Documentation only' },
  { 'style', 'Formatting, white space; no code change' },
  { 'refactor', 'Neither a fix nor a feature' },
  { 'perf', 'A performance improvement' },
  { 'test', 'Adding or correcting tests' },
  { 'build', 'Build system or dependencies' },
  { 'ci', 'CI configuration and scripts' },
  { 'chore', 'Other changes that do not touch src or tests' },
  { 'revert', 'Reverts a previous commit' },
}

-- gitmoji (gitmoji.dev): shortcode, emoji, meaning
M.EMOJI = {
  { 'art', '🎨', 'Improve structure / format of the code' },
  { 'zap', '⚡️', 'Improve performance' },
  { 'fire', '🔥', 'Remove code or files' },
  { 'bug', '🐛', 'Fix a bug' },
  { 'ambulance', '🚑️', 'Critical hotfix' },
  { 'sparkles', '✨', 'Introduce new features' },
  { 'memo', '📝', 'Add or update documentation' },
  { 'rocket', '🚀', 'Deploy stuff' },
  { 'lipstick', '💄', 'Add or update the UI and style files' },
  { 'tada', '🎉', 'Begin a project' },
  { 'white_check_mark', '✅', 'Add, update, or pass tests' },
  { 'lock', '🔒️', 'Fix security or privacy issues' },
  { 'closed_lock_with_key', '🔐', 'Add or update secrets' },
  { 'bookmark', '🔖', 'Release / version tags' },
  { 'rotating_light', '🚨', 'Fix compiler / linter warnings' },
  { 'construction', '🚧', 'Work in progress' },
  { 'green_heart', '💚', 'Fix CI build' },
  { 'arrow_down', '⬇️', 'Downgrade dependencies' },
  { 'arrow_up', '⬆️', 'Upgrade dependencies' },
  { 'pushpin', '📌', 'Pin dependencies to specific versions' },
  { 'construction_worker', '👷', 'Add or update CI build system' },
  { 'chart_with_upwards_trend', '📈', 'Add or update analytics or tracking code' },
  { 'recycle', '♻️', 'Refactor code' },
  { 'heavy_plus_sign', '➕', 'Add a dependency' },
  { 'heavy_minus_sign', '➖', 'Remove a dependency' },
  { 'wrench', '🔧', 'Add or update configuration files' },
  { 'hammer', '🔨', 'Add or update development scripts' },
  { 'globe_with_meridians', '🌐', 'Internationalization and localization' },
  { 'pencil2', '✏️', 'Fix typos' },
  { 'poop', '💩', 'Write bad code that needs to be improved' },
  { 'rewind', '⏪️', 'Revert changes' },
  { 'twisted_rightwards_arrows', '🔀', 'Merge branches' },
  { 'package', '📦️', 'Add or update compiled files or packages' },
  { 'alien', '👽️', 'Update code due to external API changes' },
  { 'truck', '🚚', 'Move or rename resources' },
  { 'page_facing_up', '📄', 'Add or update license' },
  { 'boom', '💥', 'Introduce breaking changes' },
  { 'bento', '🍱', 'Add or update assets' },
  { 'wheelchair', '♿️', 'Improve accessibility' },
  { 'bulb', '💡', 'Add or update comments in source code' },
  { 'beers', '🍻', 'Write code drunkenly' },
  { 'speech_balloon', '💬', 'Add or update text and literals' },
  { 'card_file_box', '🗃️', 'Perform database related changes' },
  { 'loud_sound', '🔊', 'Add or update logs' },
  { 'mute', '🔇', 'Remove logs' },
  { 'busts_in_silhouette', '👥', 'Add or update contributor(s)' },
  { 'children_crossing', '🚸', 'Improve user experience / usability' },
  { 'building_construction', '🏗️', 'Make architectural changes' },
  { 'iphone', '📱', 'Work on responsive design' },
  { 'clown_face', '🤡', 'Mock things' },
  { 'egg', '🥚', 'Add or update an easter egg' },
  { 'see_no_evil', '🙈', 'Add or update a .gitignore file' },
  { 'camera_flash', '📸', 'Add or update snapshots' },
  { 'alembic', '⚗️', 'Perform experiments' },
  { 'mag', '🔍️', 'Improve SEO' },
  { 'label', '🏷️', 'Add or update types' },
  { 'seedling', '🌱', 'Add or update seed files' },
  { 'triangular_flag_on_post', '🚩', 'Add, update, or remove feature flags' },
  { 'goal_net', '🥅', 'Catch errors' },
  { 'dizzy', '💫', 'Add or update animations and transitions' },
  { 'wastebasket', '🗑️', 'Deprecate code that needs to be cleaned up' },
  { 'passport_control', '🛂', 'Work on authorization, roles and permissions' },
  { 'adhesive_bandage', '🩹', 'Simple fix for a non-critical issue' },
  { 'monocle_face', '🧐', 'Data exploration / inspection' },
  { 'coffin', '⚰️', 'Remove dead code' },
  { 'test_tube', '🧪', 'Add a failing test' },
  { 'necktie', '👔', 'Add or update business logic' },
  { 'stethoscope', '🩺', 'Add or update healthcheck' },
  { 'bricks', '🧱', 'Infrastructure related changes' },
  { 'technologist', '🧑‍💻', 'Improve developer experience' },
  { 'money_with_wings', '💸', 'Add sponsorships or money related infrastructure' },
  { 'thread', '🧵', 'Multithreading or concurrency' },
  { 'safety_vest', '🦺', 'Validation' },
  { 'airplane', '✈️', 'Improve offline support' },
}
local EMOJI_BY_CODE = {}
for _, e in ipairs(M.EMOJI) do EMOJI_BY_CODE[e[1]] = e[2] end

local NS = vim.api.nvim_create_namespace('neocode-commit')
local draft -- the message of a cancelled / failed commit, offered next time

local function git(path, args, stdin)
  local cmd = { 'git', '-C', path }
  vim.list_extend(cmd, args)
  local r = vim.system(cmd, { text = true, stdin = stdin }):wait()
  return r.code == 0, r.stdout or '', r.stderr or ''
end

local function lines_of(s)
  local t = {}
  for l in s:gmatch('[^\n]+') do t[#t + 1] = l end
  return t
end

---Valid conventional commit subject: type(scope)!: description
function M.is_conventional(subject)
  local t, rest = subject:match('^(%a+)(.*)$')
  if not t then return false end
  local known = false
  for _, x in ipairs(M.TYPES) do if x[1] == t then known = true end end
  if not known then return false end
  rest = (rest:gsub('^%b()', '', 1)) -- the scope is optional
  return rest:match('^!?: %S') ~= nil
end

---What a commit goes to: the repos with staged changes; nothing staged
---anywhere -> `fallback` (the current repo) with its tracked changes (-a).
local function targets(fallback)
  local list = {}
  -- asked fresh (not the background counts): staging a moment ago counts
  for _, r in ipairs(Repos.list()) do
    local ok, out = git(r.path, { 'diff', '--cached', '--name-only' })
    local files = ok and lines_of(out) or {}
    if #files > 0 then list[#list + 1] = { repo = r, files = files } end
  end
  if #list > 0 then return list, false end
  local r = fallback and Repos.find(fallback)
  if not r then return {}, false end
  local ok, out = git(r.path, { 'diff', '--name-only' })
  local files = ok and lines_of(out) or {}
  if #files == 0 then return {}, false end
  return { { repo = r, files = files } }, true
end

---Scopes used before in these repos' history, most used first.
local function scopes(list)
  local count = {}
  for _, t in ipairs(list) do
    local ok, out = git(t.repo.path, { 'log', '-300', '--format=%s' })
    if ok then
      for _, s in ipairs(lines_of(out)) do
        local sc = s:match('^%a+%(([^)]+)%)')
        if sc then count[sc] = (count[sc] or 0) + 1 end
      end
    end
    local name = vim.fs.basename(t.repo.path)
    count[name] = count[name] or 0
  end
  local out = vim.tbl_keys(count)
  table.sort(out, function(a, b)
    if count[a] ~= count[b] then return count[a] > count[b] end
    return a < b
  end)
  return out
end

-- the window's state while it is open
local S

local function comment_block(list, all, errors)
  local c = { '' }
  for _, e in ipairs(errors or {}) do c[#c + 1] = '# ✗ ' .. e end
  if errors and #errors > 0 then c[#c + 1] = '#' end
  if #list == 0 then return c end
  if all then
    c[#c + 1] = ('# Nothing staged: commits all tracked changes in %s (git commit -a);'):format(list[1].repo.name)
    c[#c + 1] = '# new files stay out -- stage them in the review (s) to include them.'
  else
    c[#c + 1] = #list == 1 and '# Commits the staged changes of:'
      or ('# Commits the staged changes of %d repos, same message:'):format(#list)
  end
  for _, t in ipairs(list) do
    c[#c + 1] = ('#   %s  (%s)'):format(t.repo.name, Repos.branch_label(t.repo))
    for i, f in ipairs(t.files) do
      if i > 6 then
        c[#c + 1] = ('#       … %d more'):format(#t.files - 6)
        break
      end
      c[#c + 1] = '#       ' .. f
    end
  end
  c[#c + 1] = '# Lines starting with # are left out.'
  return c
end

local function message_lines()
  local out = {}
  for _, l in ipairs(vim.api.nvim_buf_get_lines(S.buf, 0, -1, false)) do
    if l:sub(1, 1) ~= '#' then out[#out + 1] = l end
  end
  while #out > 0 and vim.trim(out[#out]) == '' do table.remove(out) end
  while #out > 0 and vim.trim(out[1]) == '' do table.remove(out, 1) end
  return out
end

local function title()
  local names = {}
  for _, t in ipairs(S.list) do names[#names + 1] = t.repo.name .. ' ' .. Repos.branch_label(t.repo) end
  return ' Commit · ' .. table.concat(names, ' · ') .. ' '
end

---The hint after the first line: conventional or not, and its length.
local function hint()
  if not (S and vim.api.nvim_buf_is_valid(S.buf)) then return end
  vim.api.nvim_buf_clear_namespace(S.buf, NS, 0, 1)
  local subject = vim.api.nvim_buf_get_lines(S.buf, 0, 1, false)[1] or ''
  if subject == '' then
    vim.api.nvim_buf_set_extmark(S.buf, NS, 0, 0, {
      virt_text = { { 'type(scope): what changed   e.g. feat(infra): add the ingress', 'Comment' } },
      virt_text_pos = 'overlay',
    })
    return
  end
  local ok = M.is_conventional(subject)
  local w = vim.fn.strdisplaywidth(subject)
  local text = ok and '  ✓ conventional' or '  type(scope): description'
  local chunks = { { text, ok and 'DiagnosticOk' or 'DiagnosticWarn' } }
  if w > 72 then chunks[#chunks + 1] = { ('  %d > 72 chars'):format(w), 'DiagnosticWarn' } end
  vim.api.nvim_buf_set_extmark(S.buf, NS, 0, 0, { virt_text = chunks, virt_text_pos = 'eol' })
end

---Suggestions for the text before the cursor: types at the start of line 1,
---scopes after "type(", emoji after ":xx".
local function suggest()
  if vim.fn.pumvisible() == 1 and S.menu_for == vim.fn.getline('.'):sub(1, vim.fn.col('.') - 1) then return end
  local lnum, col = vim.fn.line('.'), vim.fn.col('.')
  local before = vim.fn.getline('.'):sub(1, col - 1)
  if before:sub(1, 1) == '#' then return end
  -- a complete shortcode: the emoji itself
  local code = before:match(':([%w_+-]+):$')
  if code and EMOJI_BY_CODE[code] then
    local start = #before - #code - 2
    vim.api.nvim_buf_set_text(S.buf, lnum - 1, start, lnum - 1, #before, { EMOJI_BY_CODE[code] })
    vim.api.nvim_win_set_cursor(0, { lnum, start + #EMOJI_BY_CODE[code] })
    return
  end
  local items, start = {}, nil
  local partial = before:match(':([%w_+-][%w_+-]+)$')
  if partial then
    start = #before - #partial -- 1-based column of the ':' (replaced by the emoji)
    for _, e in ipairs(M.EMOJI) do
      if e[1]:find(partial, 1, true) then
        items[#items + 1] = { word = e[2], abbr = e[2] .. ' :' .. e[1] .. ':', menu = e[3] }
      end
    end
  elseif lnum == 1 and before:match('^%a*$') then
    start = 1
    for _, t in ipairs(M.TYPES) do
      if vim.startswith(t[1], before) and t[1] ~= before then
        items[#items + 1] = { word = t[1], menu = t[2] }
      end
    end
  elseif lnum == 1 and before:match('^%a+%([%w_./-]*$') then
    local typed = before:match('%(([%w_./-]*)$')
    start = #before - #typed + 1
    S.scopes = S.scopes or scopes(S.list)
    for _, sc in ipairs(S.scopes) do
      if vim.startswith(sc, typed) and sc ~= typed then items[#items + 1] = { word = sc, menu = 'scope' } end
    end
  end
  if #items > 0 then
    S.menu_for = before
    vim.fn.complete(start, items)
  end
end

local function close(keep_draft)
  if not S then return end
  if keep_draft then
    local msg = message_lines()
    draft = #msg > 0 and msg or nil
  end
  local s = S
  S = nil
  if vim.api.nvim_win_is_valid(s.win) then pcall(vim.api.nvim_win_close, s.win, true) end
  if s.prev_win and vim.api.nvim_win_is_valid(s.prev_win) then pcall(vim.api.nvim_set_current_win, s.prev_win) end
  vim.cmd.stopinsert()
end

local function refill()
  local msg = message_lines()
  local body = #msg > 0 and msg or { '' }
  vim.api.nvim_buf_set_lines(S.buf, 0, -1, false,
    vim.list_extend(vim.list_slice(body), comment_block(S.list, S.all, S.errors)))
  pcall(vim.api.nvim_win_set_config, S.win, { title = title(), title_pos = 'left' })
  hint()
end

local function commit()
  local msg = message_lines()
  if #msg == 0 or vim.trim(msg[1]) == '' then
    return vim.notify('Commit: write a message first', vim.log.levels.WARN)
  end
  if #S.list == 0 then return vim.notify('Commit: nothing left to commit', vim.log.levels.WARN) end
  local text = table.concat(msg, '\n') .. '\n'
  local done, failed = {}, {}
  for _, t in ipairs(S.list) do
    local args = { 'commit', '-F', '-' }
    if S.all then table.insert(args, 2, '-a') end
    local ok, out, err = git(t.repo.path, args, text)
    if ok then
      done[#done + 1] = t.repo.name
    else
      -- the first lines of git's (or a hook's) complaint, shown in the window
      local why = lines_of(vim.trim(err ~= '' and err or out))
      failed[#failed + 1] = t.repo.name .. ': ' .. table.concat(vim.list_slice(why, 1, 3), ' / ')
    end
  end
  Repos.refresh()
  if S.on_done then pcall(S.on_done) end
  -- one-line messages: a longer one would stop at a "Press ENTER" prompt
  if #failed == 0 then
    draft = nil
    close(false)
    local subject = vim.fn.strcharpart(msg[1], 0, 60) .. (vim.fn.strchars(msg[1]) > 60 and '…' or '')
    return vim.notify(('Committed to %s: %s'):format(table.concat(done, ', '), subject), vim.log.levels.INFO)
  end
  -- the window stays, the errors in it; what is left to commit is only the
  -- repos that failed (the others have nothing staged any more)
  vim.notify(('Not committed in %s -- see the commit window%s'):format(
    #failed == 1 and failed[1]:match('^[^:]+') or (#failed .. ' repos'),
    #done > 0 and ('; committed to ' .. table.concat(done, ', ')) or ''), vim.log.levels.ERROR)
  S.errors = failed
  local list = targets(S.fallback)
  S.list, S.all = list, S.all and #list > 0
  refill()
end

---Open the commit window. `opts.root`: the current repo (the fallback when
---nothing is staged); `opts.on_done`: run after committing.
function M.open(opts)
  opts = opts or {}
  if S and vim.api.nvim_win_is_valid(S.win) then return vim.api.nvim_set_current_win(S.win) end
  local list, all = targets(opts.root)
  if #list == 0 then return vim.notify('Nothing to commit', vim.log.levels.INFO) end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = 'wipe'
  pcall(vim.api.nvim_buf_set_name, buf, 'neocode://commit')
  local width = math.min(90, vim.o.columns - 8)
  local height = math.min(math.max(14, #list * 4 + 8), vim.o.lines - 6)
  S = { buf = buf, list = list, all = all, fallback = opts.root, on_done = opts.on_done,
    prev_win = vim.api.nvim_get_current_win() }
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.list_extend(vim.list_slice(draft or { '' }), comment_block(list, all)))
  S.win = vim.api.nvim_open_win(buf, true, {
    relative = 'editor', width = width, height = height, style = 'minimal', border = 'rounded',
    row = math.floor((vim.o.lines - height) / 2) - 1, col = math.floor((vim.o.columns - width) / 2),
    title = title(), title_pos = 'left',
    footer = ' Ctrl-S commit · q cancel · Tab take suggestion · :emoji: ', footer_pos = 'right',
  })
  vim.bo[buf].filetype = 'gitcommit'
  vim.wo[S.win].wrap = true
  vim.wo[S.win].cursorline = false
  vim.bo[buf].textwidth = 0 -- no hard wrapping while typing; git keeps the lines as written
  vim.opt_local.completeopt = { 'menuone', 'noinsert' }

  local map = function(modes, lhs, fn, desc) vim.keymap.set(modes, lhs, fn, { buffer = buf, desc = desc }) end
  map({ 'n', 'i' }, '<C-s>', commit, 'Commit')
  map({ 'n', 'i' }, '<D-s>', commit, 'Commit')
  map('n', 'q', function() close(true) end, 'Cancel (draft kept)')
  map('n', '<Esc>', function() close(true) end, 'Cancel (draft kept)')
  local function accept(fallback)
    return function()
      if vim.fn.pumvisible() == 1 and vim.fn.complete_info({ 'selected' }).selected >= 0 then
        return '<C-y>'
      end
      return fallback
    end
  end
  vim.keymap.set('i', '<Tab>', accept('<Tab>'), { buffer = buf, expr = true, desc = 'Take suggestion' })
  vim.keymap.set('i', '<CR>', accept('<CR>'), { buffer = buf, expr = true, desc = 'Take suggestion' })

  vim.api.nvim_create_autocmd({ 'TextChangedI', 'TextChangedP' }, {
    buffer = buf,
    callback = function() pcall(suggest); hint() end,
  })
  vim.api.nvim_create_autocmd({ 'TextChanged', 'InsertLeave' }, { buffer = buf, callback = hint })
  vim.api.nvim_create_autocmd('WinLeave', {
    buffer = buf,
    callback = function() vim.schedule(function() if S and S.buf == buf then close(true) end end) end,
  })
  hint()
  vim.api.nvim_win_set_cursor(S.win, { 1, #(vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] or '') })
  vim.cmd.startinsert({ bang = true })
end

return M
