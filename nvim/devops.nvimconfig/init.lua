-- ~/.config/nvim/init.lua
-- Minimal DevOps Neovim config for Neovim 0.12+ (uses the built-in vim.pack).
-- Main shortcuts are Cmd (<D-…>) keys forwarded by Ghostty, no leader key needed.

vim.loader.enable() -- cache compiled Lua modules (faster startup)

---------------------------------------------------------------------------
-- 1. Options
---------------------------------------------------------------------------
vim.g.mapleader = ' '                               -- only used for a few rarely needed git actions
vim.g.loaded_netrw, vim.g.loaded_netrwPlugin = 1, 1 -- nvim-tree replaces netrw

local o = vim.opt
o.number, o.relativenumber = false, true -- relative by default; `ln` or `:Ln` toggles
o.signcolumn = 'yes'
o.cursorline = true
o.mouse = 'a'
o.clipboard = 'unnamedplus'
o.expandtab, o.shiftwidth, o.tabstop = true, 2, 2 -- YAML-friendly default (Python ftplugin sets 4)
o.ignorecase, o.smartcase = true, true
o.splitright, o.splitbelow = true, true
o.undofile = true
o.updatetime = 250
o.scrolloff = 5
o.wrap = false
o.confirm = true
o.list = true -- show tabs and trailing spaces, which break YAML
o.listchars = { tab = '» ', trail = '·', nbsp = '␣' }
o.completeopt = { 'menuone', 'noselect', 'popup' }

-- Flip between absolute line numbers and relative ones (cursor line shows 0,
-- its neighbours 1,2,3, …). Window-local like Vim's own options; the file tree
-- keeps its numbers off. `:Ln`, typing `:ln` and the `ln` key all do the same.
local function toggle_line_numbers()
  if vim.bo.filetype == 'NvimTree' then return end
  vim.wo.relativenumber = not vim.wo.relativenumber
  vim.wo.number = not vim.wo.relativenumber
  vim.notify('Line numbers: ' .. (vim.wo.number and 'absolute' or 'relative'))
end
-- Neovim refuses user-command names that don't start with an uppercase letter
-- (E5113 / E183), so the command itself is `:Ln`; this maps typing `:ln<CR>`
-- onto it. The guard leaves `ln` untouched anywhere else on the command line
-- (e.g. inside a search pattern), so only a bare `:ln` becomes the command.
vim.keymap.set('c', 'ln', function()
  if vim.fn.getcmdline() == ':ln' then return '<C-c>:Ln<CR>' end
  return 'ln'
end, { expr = true, desc = 'Type :ln for the line-number toggle' })
vim.api.nvim_create_user_command('Ln', toggle_line_numbers,
  { desc = 'Toggle absolute/relative line numbers' })

vim.diagnostic.config({ virtual_text = true, severity_sort = true })

---------------------------------------------------------------------------
-- 2. Plugins (11 in total)
---------------------------------------------------------------------------
-- Recompile treesitter parsers whenever nvim-treesitter itself updates.
vim.api.nvim_create_autocmd('PackChanged', {
  callback = function(ev)
    local d = ev.data
    if d.spec.name ~= 'nvim-treesitter' or d.kind == 'delete' then return end
    if not d.active then vim.cmd.packadd('nvim-treesitter') end
    if d.kind == 'install' then
      vim.schedule(function() vim.cmd('TSInstallAll') end)
    else
      vim.cmd('TSUpdate')
    end
  end,
})

local gh = function(repo) return 'https://github.com/' .. repo end
vim.pack.add({
  { src = gh('nvim-treesitter/nvim-treesitter'), version = 'main' }, -- parser installer
  gh('neovim/nvim-lspconfig'),                                       -- ready-made LSP server definitions
  gh('mason-org/mason.nvim'),                                        -- installs LSP servers (no system pollution)
  gh('b0o/SchemaStore.nvim'),                                        -- JSON/YAML schemas (gitlab-ci, argo, compose, …)
  gh('ibhagwan/fzf-lua'),                                            -- Cmd+P, grep, symbols
  gh('nvim-tree/nvim-tree.lua'),                                     -- file tree
  gh('nvim-tree/nvim-web-devicons'),                                 -- icons (Ghostty ships Nerd Font symbols)
  gh('lewis6991/gitsigns.nvim'),                                     -- git gutter + side-by-side diff
  gh('sindrets/diffview.nvim'),                                      -- side-by-side diff review of all changes
  gh('MeanderingProgrammer/render-markdown.nvim'),                   -- markdown preview in the editor
  { src = gh('catppuccin/nvim'),                 name = 'catppuccin' }, -- colorscheme
})

require('catppuccin').setup({ flavour = 'frappe', transparent_background = true })
vim.cmd.colorscheme('catppuccin')

---------------------------------------------------------------------------
-- 3. Filetypes: tell Neovim what a DevOps YAML file actually is
---------------------------------------------------------------------------
local in_chart = function(path) return vim.fs.root(path, 'Chart.yaml') ~= nil end
vim.filetype.add({
  filename = {
    ['.gitlab-ci.yml'] = 'yaml.gitlab',
    ['docker-compose.yml'] = 'yaml.docker-compose',
    ['docker-compose.yaml'] = 'yaml.docker-compose',
    ['compose.yml'] = 'yaml.docker-compose',
    ['compose.yaml'] = 'yaml.docker-compose',
  },
  pattern = {
    ['.*/%.gitlab/ci/.*%.ya?ml'] = 'yaml.gitlab',
    -- Helm: only inside a chart (a folder with Chart.yaml somewhere above)
    ['.*/templates/.*%.ya?ml'] = { function(p) return in_chart(p) and 'helm' or nil end, { priority = 10 } },
    ['.*/templates/.*%.tpl'] = { function(p) return in_chart(p) and 'helm' or nil end, { priority = 10 } },
    ['.*/values.*%.ya?ml'] = { function(p) return in_chart(p) and 'yaml.helm-values' or nil end, { priority = 10 } },
    -- Ansible: common layouts. Anything else: add `# vim: ft=yaml.ansible` to the file.
    ['.*/playbooks?/.*%.ya?ml'] = 'yaml.ansible',
    ['.*/roles/.*/tasks/.*%.ya?ml'] = 'yaml.ansible',
    ['.*/roles/.*/handlers/.*%.ya?ml'] = 'yaml.ansible',
    ['.*/roles/.*/defaults/.*%.ya?ml'] = 'yaml.ansible',
    ['.*/roles/.*/vars/.*%.ya?ml'] = 'yaml.ansible',
    ['.*/roles/.*/meta/.*%.ya?ml'] = 'yaml.ansible',
    ['.*/group_vars/.*'] = 'yaml.ansible',
    ['.*/host_vars/.*'] = 'yaml.ansible',
    ['.*%.ya?ml%.j2'] = 'jinja',
  },
})

---------------------------------------------------------------------------
-- 4. Syntax highlighting (tree-sitter, built into Neovim; plugin only installs parsers)
---------------------------------------------------------------------------
-- Parsers are installed once (on first start, or by running :TSInstallAll after adding one),
-- not checked on every startup.
local parsers = {
  'bash', 'diff', 'dockerfile', 'git_config', 'git_rebase', 'gitcommit', 'gitignore',
  'gotmpl', 'hcl', 'helm', 'ini', 'jinja', 'jinja_inline', 'json', 'lua', 'make',
  'markdown', 'markdown_inline', 'python', 'query', 'regex', 'terraform', 'toml',
  'vim', 'vimdoc', 'xml', 'yaml',
}
vim.api.nvim_create_user_command('TSInstallAll', function()
  require('nvim-treesitter').install(parsers)
end, { desc = 'Install all configured treesitter parsers' })
vim.treesitter.language.register('yaml', { 'yaml.ansible', 'yaml.gitlab', 'yaml.docker-compose', 'yaml.helm-values' })
vim.treesitter.language.register('terraform', { 'terraform-vars' })

vim.api.nvim_create_autocmd('FileType', {
  callback = function(ev)
    if pcall(vim.treesitter.start, ev.buf) then
      vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})

---------------------------------------------------------------------------
-- 5. LSP: validation, completion, hover docs, go-to-definition, formatting
---------------------------------------------------------------------------
-- Mason's bin dir goes on PATH directly; the plugin itself only loads for :Mason / :DevopsInstall.
vim.env.PATH = vim.fn.stdpath('data') .. '/mason/bin:' .. vim.env.PATH
local mason_loaded = false
local function load_mason()
  if not mason_loaded then
    require('mason').setup(); mason_loaded = true
  end
end
vim.api.nvim_create_user_command('Mason', function()
  load_mason(); vim.cmd('Mason')
end, {})

-- server name (nvim-lspconfig) = executable it needs
local servers = {
  yamlls = 'yaml-language-server',
  jsonls = 'vscode-json-language-server',
  taplo = 'taplo',
  basedpyright = 'basedpyright-langserver',
  ruff = 'ruff',
  terraformls = 'terraform-ls',
  tflint = 'tflint',
  helm_ls = 'helm_ls',
  ansiblels = 'ansible-language-server',
  gitlab_ci_ls = 'gitlab-ci-ls',
  dockerls = 'docker-langserver',
  docker_compose_language_service = 'docker-compose-langserver',
  bashls = 'bash-language-server',
  marksman = 'marksman',          -- markdown links/headings
  lua_ls = 'lua-language-server', -- for editing this config
}

vim.api.nvim_create_user_command('DevopsInstall', function()
  load_mason()
  vim.cmd('MasonInstall yaml-language-server json-lsp taplo basedpyright ruff terraform-ls tflint '
    .. 'helm-ls ansible-language-server gitlab-ci-ls dockerfile-language-server '
    .. 'docker-compose-language-service bash-language-server shellcheck marksman lua-language-server')
end, { desc = 'Install all language servers via Mason' })

-- The SchemaStore catalog is big, so it's only loaded when the JSON/YAML server starts.
vim.lsp.config('jsonls', {
  settings = { json = { validate = { enable = true } } },
  before_init = function(_, config)
    config.settings.json.schemas = require('schemastore').json.schemas()
  end,
})
vim.lsp.config('yamlls', {
  settings = { yaml = { keyOrdering = false, schemaStore = { enable = false, url = '' } } },
  before_init = function(_, config)
    config.settings.yaml.schemas = vim.tbl_extend('force', require('schemastore').yaml.schemas(), {
      -- Plain Kubernetes manifests. For CRDs (ArgoCD Application, etc.) put a modeline
      -- at the top of the file, see README.
      kubernetes = { '**/k8s/**/*.yaml', '**/manifests/**/*.yaml', '**/kubernetes/**/*.yaml' },
    })
  end,
})
vim.lsp.config('lua_ls', {
  settings = { Lua = { runtime = { version = 'LuaJIT' }, workspace = { library = { vim.env.VIMRUNTIME } } } },
})

-- Only enable servers that are installed, so missing ones don't spam errors.
for name, bin in pairs(servers) do
  if vim.fn.executable(bin) == 1 then vim.lsp.enable(name) end
end

vim.api.nvim_create_autocmd('LspAttach', {
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    if not client then return end
    if client.name == 'ruff' then client.server_capabilities.hoverProvider = false end -- basedpyright does hover
    if client:supports_method('textDocument/completion') then
      vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
    end
  end,
})

-- Format on save, except YAML/markdown where a formatter rewriting your files is usually unwanted.
vim.g.format_on_save = true
local no_format = {
  yaml = true,
  ['yaml.ansible'] = true,
  ['yaml.gitlab'] = true,
  ['yaml.helm-values'] = true,
  ['yaml.docker-compose'] = true,
  helm = true,
  markdown = true
}
vim.api.nvim_create_autocmd('BufWritePre', {
  callback = function(ev)
    if vim.g.format_on_save and not no_format[vim.bo[ev.buf].filetype]
        and #vim.lsp.get_clients({ bufnr = ev.buf, method = 'textDocument/formatting' }) > 0 then
      vim.lsp.buf.format({ bufnr = ev.buf, timeout_ms = 2000 })
    end
  end,
})
vim.api.nvim_create_user_command('FormatToggle', function()
  vim.g.format_on_save = not vim.g.format_on_save
  vim.notify('Format on save: ' .. tostring(vim.g.format_on_save))
end, {})

---------------------------------------------------------------------------
-- 6. Plugin setup
---------------------------------------------------------------------------
require('gitsigns').setup({})
require('render-markdown').setup({})

-- VS Code-style diff review: :DiffviewOpen puts every change -- modified, staged,
-- untracked, conflicts -- in one tabpage: file list on the left, side-by-side
-- old|new diff on the right. enhanced_diff_hl highlights changed words inside a
-- line, like VS Code. In the view: <Tab>/<S-Tab> next/prev file, g? help, q close.
require('diffview').setup({
  enhanced_diff_hl = true,
  -- pixel-match the nvim-tree sidebar (width 34) so the two left panels read as
  -- one column; deep-merged, so diffview's other file_panel defaults stay
  file_panel = { win_config = { width = 34 } },
  view = {
    -- layouts stay at their defaults (diff2_horizontal = side by side)
    default      = { disable_diagnostics = true, winbar_info = true },
    file_history = { disable_diagnostics = true, winbar_info = true },
  },
  keymaps = {
    -- diffview ships no close key; q is the VS Code habit
    view               = { { 'n', 'q', '<Cmd>DiffviewClose<CR>', { desc = 'Close diff view' } } },
    file_panel         = { { 'n', 'q', '<Cmd>DiffviewClose<CR>', { desc = 'Close diff view' } } },
    file_history_panel = { { 'n', 'q', '<Cmd>DiffviewClose<CR>', { desc = 'Close diff view' } } },
  },
})

-- Workaround for an upstream diffview bug (job.lua Job:line_reader @ 4516612):
-- vim.split() leaves a trailing "" when a chunk ends with "\n" and line_reader
-- emits it as a phantom blank line; its buffered-mode twin process_chunks()
-- strips that element, line_reader doesn't. git log writes a commit header
-- before its diff stats, so :DiffviewFileHistory output arrives in 2+ chunks;
-- the phantom lands mid-commit, shifts subject/stats up by one line, and the
-- commit is silently dropped ("Encountered commit with no file data" in the
-- log) -- usually the newest one, or the only one in a young repo. Replaces
-- the method with the fix process_chunks already has; the guard makes it a
-- no-op if upstream changes the signature. Remove once the fix ships.
do
  local Job = require('diffview.job').Job

  if type(Job) == 'table' and type(Job.line_reader) == 'function' then
    Job.line_reader = function(self, pipe, out, line_listeners)
      local line_buffer

      return function(err, data)
        if err then
          DiffviewGlobal.logger:error('[Job:line_reader()] ' .. err)
        end

        if data then
          local has_eol = data:sub(-1) == '\n'
          local lines = vim.split(data, '\r?\n')

          -- the fix: drop the trailing "" vim.split leaves after a final "\n"
          if has_eol then
            lines[#lines] = nil
          end

          lines[1] = (line_buffer or '') .. lines[1]
          line_buffer = nil

          for i, line in ipairs(lines) do
            if not has_eol and i == #lines then
              line_buffer = line
            else
              out[#out + 1] = line

              if line_listeners then
                for _, listener in ipairs(line_listeners) do
                  listener(nil, line, self)
                end
              end
            end
          end
        else
          if line_buffer then
            out[#out + 1] = line_buffer

            if line_listeners then
              for _, listener in ipairs(line_listeners) do
                listener(nil, line_buffer, self)
              end
            end
          end

          -- inlined try_close(); job.lua keeps its own copy file-local
          if pipe and not pipe:is_closing() then
            pipe:close()
          end
        end
      end
    end
  end
end

-- Diffview UX divergences @ pinned 4516612 (each wrap is guarded and goes
-- inert if upstream reshapes the internals it touches):
--  1. Always show the full file. Diff windows run in real diff mode
--     (foldmethod=diff, foldlevel=0), so nvim natively folds every unchanged
--     region away -- a one-line change hides most of a long file. Turn
--     folding off right after diffview applies its window options; diff
--     highlighting comes from 'diff', not folds, and is untouched. The live
--     worktree pane keeps the user's own fold settings: diffview snapshots
--     them before applying its own, and restores them when the view closes.
--  2. The review is read-only. Stage-0 (INDEX) blobs are created modifiable
--     with a BufWriteCmd that re-stages whatever :w writes -- an accident
--     waiting to happen (the staged file's right pane is exactly such a
--     blob). Force every diffview:// blob buffer back to diffview's own safe
--     defaults the first time it is shown, and drop the staging hook; the
--     view's own buffers (shared null buffer, panels) are left alone. The
--     worktree side of an unstaged file is the live file buffer and stays
--     editable on purpose.
--  3. Staged changes on top. The file panel hardcodes Conflicts, Working,
--     Staged; VS Code's SCM lists Staged above Changes. Swap the two sections
--     at schema level and keep <Tab>/<S-Tab> order in sync by entry kind.
--     The panel's j/k cursor constraint is built from the section components
--     before any layout exists (their lstart is still -1), so its internal
--     sort is a no-op and border crossings would follow the old section
--     order -- hand the constraint the sections in render-tree order instead,
--     which is the display order.
--  4. Red/green changed characters. With inline:char nvim paints changed
--     characters inside a changed line with 'DiffText'; diffview re-points
--     it at DiffviewDiffText on both sides and catppuccin renders that blue
--     (#4c5778). VS Code tints removed characters red and added characters
--     green instead: pin per-side groups to the frappe palette and rewrite
--     each window's DiffText winhl entry once diffview applied its own.
do
  -- Divergence 4's groups. mix_hex blends palette colour a into base b at
  -- weight t; the line-level tints (DiffAdd & co) sit near 0.2, character-
  -- level marks need more presence to read as "this exact text changed".
  local function mix_hex(a, b, t)
    local function part(s, i) return tonumber(s:sub(i, i + 1), 16) end
    local function chan(x, y) return math.floor(x * t + y * (1 - t) + 0.5) end
    return string.format('#%02x%02x%02x',
      chan(part(a, 2), part(b, 2)),
      chan(part(a, 4), part(b, 4)),
      chan(part(a, 6), part(b, 6)))
  end

  local function char_hl_apply()
    local pal = require('catppuccin.palettes').get_palette('frappe')
    vim.api.nvim_set_hl(0, 'DevopsDiffDeleteChar',
      { bg = mix_hex(pal.red, pal.base, 0.45) }) -- side a: removed chars
    vim.api.nvim_set_hl(0, 'DevopsDiffAddChar',
      { bg = mix_hex(pal.green, pal.base, 0.45) }) -- side b: added chars
  end
  char_hl_apply()
  vim.api.nvim_create_autocmd('ColorScheme', { callback = char_hl_apply })

  local ok_win, win_mod = pcall(require, 'diffview.scene.window')
  if ok_win and win_mod.Window and win_mod.Window.apply_file_winopts then
    local orig_afw = win_mod.Window.apply_file_winopts
    win_mod.Window.apply_file_winopts = function(self)
      orig_afw(self)
      if self:is_valid() then
        vim.wo[self.id].foldenable = false
        -- Divergence 4: re-point the DiffText entry per side -- a (old/
        -- index, left) removed characters red, b (new/worktree, right)
        -- added characters green. winhl arrives as the comma-joined string
        -- diffview just set; anything unexpected leaves it untouched.
        local sym = self.file and self.file.symbol
        local grp
        if sym == 'a' then grp = 'DevopsDiffDeleteChar'
        elseif sym == 'b' then grp = 'DevopsDiffAddChar' end
        if grp then
          local wh = vim.wo[self.id].winhl
          if type(wh) == 'string' and wh:find('DiffText:') then
            local parts = vim.split(wh, ',')
            local hit = false
            for i, p in ipairs(parts) do
              if p:match('^%s*DiffText%s*:') then
                parts[i] = 'DiffText:' .. grp
                hit = true
              end
            end
            if hit then vim.wo[self.id].winhl = table.concat(parts, ',') end
          end
        end
      end
    end
  end

  vim.api.nvim_create_autocmd('BufWinEnter', {
    pattern = 'diffview://*',
    callback = function(args)
      local nm = vim.api.nvim_buf_get_name(args.buf)
      -- diffview's own buffers share the scheme: never touch the null buffer
      -- or the panels, only the blob buffers being reviewed
      if nm == 'diffview://null' or nm:find('/panels/') then return end
      local bo = vim.bo[args.buf]
      if bo.buftype == '' then bo.buftype = 'nowrite' end -- stage-0 blobs ship writable
      bo.modifiable = false
      pcall(vim.api.nvim_clear_autocmds, { event = 'BufWriteCmd', buffer = args.buf })
    end,
  })

  local ok_rd, renderer = pcall(require, 'diffview.renderer')
  if ok_rd and renderer.RenderData and renderer.RenderData.create_component then
    local orig_cc = renderer.RenderData.create_component
    renderer.RenderData.create_component = function(self, schema, ...)
      if type(schema) == 'table' then
        local wi, si
        for i, sec in ipairs(schema) do
          if type(sec) == 'table' then
            if sec.name == 'working' then
              wi = i
            elseif sec.name == 'staged' then
              si = i
            end
          end
        end
        if wi and si and wi < si then schema[wi], schema[si] = schema[si], schema[wi] end
      end
      return orig_cc(self, schema, ...)
    end
  end

  local ok_fp, file_panel = pcall(require, 'diffview.scene.views.diff.file_panel')
  if ok_fp and file_panel.FilePanel and file_panel.FilePanel.ordered_file_list then
    local orig_ofl = file_panel.FilePanel.ordered_file_list
    file_panel.FilePanel.ordered_file_list = function(self)
      local list = orig_ofl(self)
      local rank = { conflicting = 1, staged = 2, working = 3 }
      local out = {}
      for _, r in ipairs({ 1, 2, 3, 9 }) do
        for _, f in ipairs(list) do
          if (rank[f.kind] or 9) == r then out[#out + 1] = f end
        end
      end
      return out
    end
  end

  if ok_rd and renderer.create_cursor_constraint then
    local orig_ccc = renderer.create_cursor_constraint
    renderer.create_cursor_constraint = function(components)
      if type(components) == 'table' and #components > 1 then
        local keyed = {}
        for _, comp in ipairs(components) do
          -- section comp (the "files" list) -> its section -> tree root; the
          -- root's child order is the order the sections render in
          local section = comp.parent or comp
          local root = section
          while root.parent do root = root.parent end
          local pos = math.huge
          for i, sib in ipairs(root.components or {}) do
            if sib == section then pos = i break end
          end
          keyed[#keyed + 1] = { pos = pos, seq = #keyed + 1, comp = comp }
        end
        table.sort(keyed, function(a, b)
          if a.pos ~= b.pos then return a.pos < b.pos end
          return a.seq < b.seq
        end)
        local ordered = {}
        for i, e in ipairs(keyed) do ordered[i] = e.comp end
        components = ordered
      end
      return orig_ccc(components)
    end
  end
end

-- VS Code style git badges: nvim-tree's own git glyph icons (★ ✗ …) are gone,
-- replaced by a coloured letter right-aligned at the end of the row --
-- U ntracked, M odified, A dded, R enamed, D eleted, ! conflict -- plus a dot
-- on folders that contain changes (see design_vscode_treefolder_git.png).
-- The badge letter, the file/folder name and the folder dot all share one
-- status colour. Implemented as a custom nvim-tree decorator; the builtin
-- "Git" decorator is left out of renderer.decorators so its glyphs never render.
local GitBadges = require('nvim-tree.api').Decorator:extend()

-- Porcelain XY -> badge letter (X = staged, Y = worktree; `man git-status`).
-- Worktree changes win over staged ones; untracked and conflicts override all.
-- Codes outside this table simply get no badge.
local BADGES = {
  ['??'] = 'U', [' A'] = 'U',
  [' M'] = 'M', ['MM'] = 'M', ['AM'] = 'M', ['CM'] = 'M', [' T'] = 'M', ['M '] = 'M',
  [' C'] = 'M', ['T '] = 'M', ['TM'] = 'M', ['DA'] = 'M',
  ['A '] = 'A', ['C '] = 'A',
  ['R '] = 'R', ['RM'] = 'R', [' R'] = 'R',
  [' D'] = 'D', ['D '] = 'D', ['DD'] = 'D', ['AD'] = 'D', ['MD'] = 'D', ['RD'] = 'D',
  ['UU'] = '!', ['AA'] = '!', ['AU'] = '!', ['UA'] = '!', ['UD'] = '!', ['DU'] = '!',
}
local BADGE_HL = {
  U = 'TreeGitUntracked', M = 'TreeGitModified', A = 'TreeGitAdded',
  R = 'TreeGitRenamed', D = 'TreeGitDeleted', ['!'] = 'TreeGitConflict',
}

-- When a folder holds several kinds of change, its name and dot take the
-- colour of the most urgent one: conflict > deleted > modified > renamed >
-- untracked > added.
local URGENCY = { ['!'] = 1, D = 2, M = 3, R = 4, U = 5, A = 6 }

---@param dir nvim_tree.git.Status.dir aggregation of a folder's contents
---@return string? badge letter of the most urgent change inside
local function dir_badge(dir)
  local best
  local function scan(xys)
    for _, xy in pairs(xys or {}) do
      local ch = BADGES[xy]
      if ch and (not best or URGENCY[ch] < URGENCY[best]) then best = ch end
    end
  end
  scan(dir.direct)
  scan(dir.indirect)
  return best
end

function GitBadges:new()
  -- 'name': colour file/folder text like the badge; the badge itself is
  -- placed by icons() below, so the icon keeps its Nerd Font colour.
  self.enabled, self.highlight_range, self.icon_placement = true, 'name', 'right_align'
end

---@param status nvim_tree.git.Status
---@return string? highlight group for name and badge
local function status_hl(status)
  local badge = BADGES[status.file or '']
  if badge then return BADGE_HL[badge] end
  if status.file == '!!' then return 'TreeGitIgnored' end
  local ch = status.dir and dir_badge(status.dir)
  if ch then return BADGE_HL[ch] end
  return nil
end

---@param node nvim_tree.api.Node
---@return string? highlight group for the file/folder name
function GitBadges:highlight_group(node)
  return node.git_status and status_hl(node.git_status) or nil
end

---@param node nvim_tree.api.Node
---@return nvim_tree.api.highlighted_string[]?
function GitBadges:icons(node)
  local status = node.git_status
  if not status then return nil end
  local badge = BADGES[status.file or '']
  if badge then
    return { { str = badge, hl = { BADGE_HL[badge] } } }
  end
  if status.file == '!!' then -- ignored files stay quiet: dim dot
    return { { str = '·', hl = { 'TreeGitIgnored' } } }
  end
  local ch = status.dir and dir_badge(status.dir) -- folders: dot like their contents
  if ch then
    return { { str = '●', hl = { BADGE_HL[ch] } } }
  end
  return nil
end

require('nvim-tree').setup({
  view = { width = 34, cursorline = true }, -- highlight the whole current row, not just the cursor
  sync_root_with_cwd = true,
  update_focused_file = { enable = true },
  -- builtin decorators, minus "Git" (its glyphs are replaced by GitBadges)
  renderer = {
    group_empty = true,
    decorators = { 'Open', 'Hidden', 'Modified', 'Bookmark', 'Diagnostics', 'Copied', 'Cut', GitBadges },
  },
  git = { enable = true, ignore = false }, -- show git-ignored files too, just dimmed
  filters = { dotfiles = false },
  on_attach = function(bufnr)
    local api = require('nvim-tree.api')
    api.map.on_attach.default(bufnr) -- keep all the default nvim-tree keys
    local function opts(desc)
      return { desc = 'nvim-tree: ' .. desc, buffer = bufnr, noremap = true, silent = true, nowait = true }
    end
    -- VS Code style: l opens/expands, h closes/collapses
    vim.keymap.set('n', 'l', api.node.open.edit, opts('Open'))
    vim.keymap.set('n', 'h', function()
      local node = api.tree.get_node_under_cursor()
      if node and node.type == 'directory' and node.open then
        api.node.navigate.parent_close(node) -- collapse the open folder, cursor stays on it
      else
        api.node.navigate.parent(node)       -- file or closed folder: move up, leave it open
      end
    end, opts('Close'))
  end,
})

-- VS Code style selection in the tree: a full-row background instead of just the cursor.
-- nvim-tree maps its window's CursorLine to NvimTreeCursorLine, so overriding that group
-- affects the sidebar only. It defines the group with `:hi def`, so this definition wins;
-- re-apply after :colorscheme, which clears all highlights.
local frappe = require('catppuccin.palettes').get_palette('frappe')

-- Colours for the git badges above, VS Code style: untracked/added green,
-- modified amber, renamed peach, deleted red, conflicts mauve. Only ignored
-- files stay dim, so they never shout over real changes.
local tree_git_badges = {
  TreeGitUntracked = frappe.green,
  TreeGitAdded = frappe.green,
  TreeGitModified = frappe.yellow,
  TreeGitRenamed = frappe.peach,
  TreeGitDeleted = frappe.red,
  TreeGitConflict = frappe.mauve,
  TreeGitIgnored = frappe.overlay0,
}

local function tree_selection_highlight()
  vim.api.nvim_set_hl(0, 'NvimTreeCursorLine', { bg = frappe.surface1 })
  for group, fg in pairs(tree_git_badges) do
    vim.api.nvim_set_hl(0, group, { fg = fg })
  end
end
tree_selection_highlight()
vim.api.nvim_create_autocmd('ColorScheme', { callback = tree_selection_highlight })

-- Hide the caret in the tree (VS Code shows no cursor in the explorer; the row
-- highlight is the selection). 'guicursor' is global, so it points at a dedicated
-- group whose blend we toggle as focus enters/leaves the tree; elsewhere the group
-- is empty and the cursor keeps the terminal's default color.
--
-- Caveat: the TUI only hides the cursor when the group named in 'guicursor' has
-- blend=100 *and* a real color. hl_get_syn_attr() ignores a group whose sole
-- attribute is blend, so a blend-only group collapses to attr 0 and the terminal
-- is never told to hide the cursor. The in-tree definition therefore also carries
-- a color (the row highlight, so the caret stays invisible even on a terminal that
-- ignores blend). Leaving the tree sets the group to {} -- nvim_set_hl replaces the
-- whole definition, clearing color and blend -- so the default cursor returns.
vim.api.nvim_set_hl(0, 'UICursor', {})
vim.opt.guicursor:append('a:UICursor')
vim.api.nvim_create_autocmd({ 'WinEnter', 'ColorScheme' }, {
  callback = function()
    local is_tree = require('nvim-tree.api').tree.is_tree_buf(vim.api.nvim_get_current_buf())
    if is_tree then
      vim.api.nvim_set_hl(0, 'UICursor',
        { fg = frappe.surface1, bg = frappe.surface1, blend = 100 })
    else
      vim.api.nvim_set_hl(0, 'UICursor', {})
    end
  end,
})

---------------------------------------------------------------------------
-- Diffview view guards: a review is one atomic unit
-- At most one view per repo -- <Space>gd/<Space>gf focus the existing view
-- (or replace it when the other kind is asked for) instead of spawning more
-- tabpages. The view's tabpage is sealed off from buffer navigation: clicking
-- the buffer line, Cmd+1..9 and the file-opening pickers refuse to run there
-- (a switch would replace a diff window's buffer and tear the review apart);
-- Cmd+Shift+E stays put, Cmd+B toggles the view's own file-list panel.
-- Closing any piece of the view -- q,
-- Cmd+W, :q/:close -- closes the whole view, never a half-torn review.
---------------------------------------------------------------------------
local DV_BUSY = 'Diff view is open -- press q to close it first'

local function dv_lib()
  local ok, lib = pcall(require, 'diffview.lib')
  if ok then return lib end
end

---The view hosted by the current tabpage, if any.
local function dv_current()
  local lib = dv_lib()
  return lib and lib.get_current_view()
end

---Kind of a view, from its panel buffer's filetype: 'DiffviewFiles' (working
---diff) or 'DiffviewFileHistory' (history).
local function dv_kind(view)
  local tp = view.tabpage
  if not (tp and vim.api.nvim_tabpage_is_valid(tp)) then return end
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(tp)) do
    local ft = vim.bo[vim.api.nvim_win_get_buf(w)].filetype
    if ft == 'DiffviewFiles' or ft == 'DiffviewFileHistory' then return ft end
  end
end

---Repo toplevel of the current file, or nil outside a repo.
local function dv_repo_root()
  local dir = vim.fn.expand('%:p:h')
  if dir == '' then dir = vim.fn.getcwd() end
  local out = vim.fn.systemlist({ 'git', '-C', dir, 'rev-parse', '--show-toplevel' })
  if vim.v.shell_error == 0 and out[1] and out[1] ~= '' then return out[1] end
end

---Resolve symlinks so two repo paths compare equal no matter which spelling
---git returned (the adapter uses --path-format=absolute; plain rev-parse can
---differ on symlinked paths, e.g. /tmp vs /private/tmp on macOS).
local function dv_real(p)
  if not p or not (vim.uv and vim.uv.fs_realpath) then return p end
  local ok, rp = pcall(vim.uv.fs_realpath, p)
  return (ok and rp) or p
end

---Open a view of `kind`, or focus / replace the one for this repo.
---@param kind string panel filetype identifying the view kind
---@param cmd string diffview command to run when opening fresh
local function dv_open(kind, cmd)
  local lib = dv_lib()
  if not lib then return vim.cmd(cmd) end

  local function close(view)
    view:close()
    lib.dispose_view(view)
  end

  local cur = lib.get_current_view()
  if cur then
    if dv_kind(cur) == kind then return end -- already reviewing this kind
    close(cur)
  else
    local root = dv_real(dv_repo_root())
    for _, v in ipairs(lib.views or {}) do
      local tp = v.tabpage
      local repo = dv_real(v.adapter and v.adapter.ctx and v.adapter.ctx.toplevel)
      if tp and vim.api.nvim_tabpage_is_valid(tp) and root and repo == root then
        if dv_kind(v) == kind then
          return vim.api.nvim_set_current_tabpage(tp) -- focus, don't spawn
        end
        close(v) -- asked for the other kind: replace it
        break
      end
    end
  end
  lib.dispose_stray_views() -- drop views whose tabpage was closed by hand
  vim.cmd(cmd)
end

---Wrap an editing action so it refuses to run inside a view's tabpage.
local function outside_view(fn)
  return function(...)
    if dv_current() then return vim.notify(DV_BUSY, vim.log.levels.INFO) end
    return fn(...)
  end
end

---Close and dispose `view` on the next event-loop tick, so the command that
---triggered this (:q, :bd, ...) finishes first. All-or-nothing: the whole
---tabpage goes, never a half-torn review.
local function dv_close_soon(view)
  local lib = dv_lib()
  local tp = view.tabpage
  vim.schedule(function()
    if not vim.api.nvim_tabpage_is_valid(tp) then
      pcall(lib.dispose_view, view) -- tabpage went away by itself: drop the zombie
      return
    end
    if lib.tabpage_to_view(tp) == view then
      pcall(function() view:close() end)
      pcall(lib.dispose_view, view)
    end
  end)
end

-- :q / :close / :wq ... on any window of a view closes the whole view instead
-- of leaving the remaining panes dangling.
vim.api.nvim_create_autocmd('QuitPre', {
  callback = function()
    local view = dv_current()
    if view then dv_close_soon(view) end
  end,
})

-- Deliberately no :bd/:bwipeout guard: Neovim's buffer-deletion machinery
-- closes the affected windows (and possibly their tabpage) BEFORE BufDelete
-- fires -- by the time the event runs, the view is already torn and no longer
-- matches, so there is nothing left to close cleanly. Deleting the file a view
-- reviews is left to Neovim's default; the view itself still closes wholesale
-- with q / Cmd+W / :q like any other piece of it.

---------------------------------------------------------------------------
-- Diagonal hatch instead of the native diff filler. Where a line exists on
-- only one side of a diff, nvim draws `---------` filler rows; the '-' is
-- hardcoded and 'diffopt's filler flag only toggles them on/off. VS Code
-- shows a muted band there instead, so while a two-window diff pair is on
-- screen the native filler is switched off and the gap drawn as virt_lines:
-- one hatch row (╲) per missing line, keeping both panes' row counts -- and
-- scrollbind alignment -- 1:1.
--
-- 'diffopt' is global, so it is managed around the view and restored
-- whenever the focused view is not a pair (merge tool, the null side of a
-- new file) or no view is alive -- everything else that diffs (:Diffthis,
-- merge tools, another repo's view until it is refocused) keeps native
-- filler:
--  * 'linematch:N' is removed alongside 'filler': nvim's diffopt parser
--    re-enables the filler flag whenever linematch is present ("linematch
--    does not make sense without filler set"), and linematch only refines
--    the diff blocks that are on screen, which would make gap positions
--    depend on scroll position. Plain xdiff hunks are stable -- the same
--    ones git diff shows.
--  * Gap positions come from diff_filler(lnum), the renderer's own filler
--    oracle, scanned in one pass per window while filler is still enabled.
--  * Buffer changes rescan via on_lines attachments (debounced): typed
--    edits, :s/// and gitsigns hunk ops all re-place the hatch; a CursorHold
--    net repairs a diffopt that something else changed back mid-review, and
--    restores the pristine value once the last view is gone.
-- Best-effort throughout: any surprise degrades to the native filler rather
-- than leaving a half-state.
---------------------------------------------------------------------------
do
  local NS = vim.api.nvim_create_namespace('devops-diffview-hatch')
  local GLYPH = '╲' -- diagonal stroke; the band clips at the window edge
  local MAX_LINES = 20000 -- per side; beyond this the scan is not worth it

  -- The band must recede: diffview's DiffviewDiffDeleteDim links to Comment,
  -- bright prose-blue -- too loud for a region saying "nothing lives here".
  -- Pin the hatch to the palette's surface1 gray (the 'whitespace' anchor,
  -- the dimmest placeholder grey) and re-apply after :colorscheme, which
  -- clears custom highlights -- same pattern as the tree selection above.
  local function hatch_hl_apply()
    local pal = require('catppuccin.palettes').get_palette('frappe')
    vim.api.nvim_set_hl(0, 'DevopsDiffHatch', { fg = pal.surface1 })
  end
  hatch_hl_apply()
  vim.api.nvim_create_autocmd('ColorScheme', { callback = hatch_hl_apply })
  local saved_diffopt -- pristine diffopt while hatch mode is active
  local inert = false -- set once anything unexpected happens
  local scan_pending = false
  local attached = {} -- buffers already carrying a rescan attachment
  -- forward decls: attach_rescan's deferred callback and guard_call both
  -- need them before their definitions appear below (a `local function`
  -- later would shadow these, so they are assigned, not re-declared)
  local guard_call
  local hatch_sync

  ---Rescan trigger: an on_lines attachment on the pair's buffers catches
  ---every text change -- typed edits, :s///, gitsigns hunk ops -- where a
  ---TextChanged autocmd only sees user edits (and not at all in some
  ---contexts). Debounced: a burst of edits rescans once, 250 ms after the
  ---last change. The attachment lives as long as the buffer; the callback
  ---is a no-op unless hatch mode is active, and hatch_sync is idempotent.
  local function attach_rescan(buf)
    if attached[buf] or not vim.api.nvim_buf_is_valid(buf) then return end
    local ok = vim.api.nvim_buf_attach(buf, false, {
      on_lines = function()
        if inert or scan_pending then return end
        scan_pending = true
        vim.defer_fn(function()
          scan_pending = false
          guard_call(hatch_sync)
        end, 250)
      end,
    })
    if ok then attached[buf] = true end
  end

  ---Pure token filter for diffopt strings ('linematch' matched by prefix).
  local function diffopt_strip(s, drop_filler, drop_linematch)
    local kept = {}
    for _, f in ipairs(vim.split(s, ',')) do
      local drop = (drop_filler and f == 'filler')
        or (drop_linematch and f:sub(1, 9) == 'linematch')
      if not drop then kept[#kept + 1] = f end
    end
    return table.concat(kept, ',')
  end

  local function diffopt_apply(s)
    if s ~= vim.o.diffopt then vim.o.diffopt = s end
  end

  ---The pair's blob windows: real diff windows, never null buffer or panels.
  local function wins_of(view)
    local out = {}
    local layout = view and view.cur_layout
    for _, w in ipairs((layout and layout.windows) or {}) do
      local ok, entry = pcall(function()
        if not vim.api.nvim_win_is_valid(w.id) then return nil end
        local buf = vim.api.nvim_win_get_buf(w.id)
        local nm = vim.api.nvim_buf_get_name(buf)
        if vim.wo[w.id].diff and nm ~= '' and nm ~= 'diffview://null'
          and not nm:find('/panels/') then
          return { win = w.id, buf = buf }
        end
      end)
      if ok and entry then out[#out + 1] = entry end
    end
    return out
  end

  ---Gap positions per nvim's own filler oracle: diff_filler(L) > 0 means
  ---lines are missing above line L (L = line_count+1 marks an EOF gap).
  ---nil when a side is beyond MAX_LINES or the scan itself fails.
  local function scan_gaps(w)
    local n = vim.api.nvim_buf_line_count(w.buf)
    if n > MAX_LINES then return nil end
    local ok, gaps = pcall(vim.api.nvim_win_call, w.win, function()
      local out = {}
      for lnum = 1, n + 1 do
        local f = vim.fn.diff_filler(lnum)
        if type(f) == 'number' and f > 0 then
          out[#out + 1] = { at = lnum, n = f }
        end
      end
      return out
    end)
    return ok and gaps or nil
  end

  ---One hatch row per missing line, above the line the gap sits at.
  local function place_hatch(w, gaps)
    local n = vim.api.nvim_buf_line_count(w.buf)
    local width = vim.api.nvim_win_get_width(w.win) + 2
    local band = string.rep(GLYPH, width)
    local hl
    for _, cand in ipairs({ 'DevopsDiffHatch', 'DiffviewDiffDeleteDim', 'DiffDelete', 'Comment' }) do
      if vim.fn.hlexists(cand) == 1 then hl = cand break end
    end
    for _, g in ipairs(gaps) do
      local anchor, above = g.at - 1, true
      if anchor > n - 1 then anchor, above = math.max(n - 1, 0), false end
      if anchor < 0 then anchor, above = 0, true end
      local rows = {}
      for _ = 1, g.n do rows[#rows + 1] = { { band, hl } } end
      pcall(vim.api.nvim_buf_set_extmark, w.buf, NS, anchor, 0, {
        virt_lines = rows,
        virt_lines_above = above,
      })
    end
  end

  ---Drop hatch mode: pristine diffopt back, hatch marks cleared everywhere.
  local function hatch_restore()
    if saved_diffopt then
      diffopt_apply(saved_diffopt)
      saved_diffopt = nil
    end
    for b in pairs(attached) do
      if not vim.api.nvim_buf_is_valid(b) then attached[b] = nil end
    end
    local lib = dv_lib()
    for _, v in ipairs((lib and lib.views) or {}) do
      for _, w in ipairs((v.cur_layout and v.cur_layout.windows) or {}) do
        local ok = pcall(function()
          if vim.api.nvim_win_is_valid(w.id) then
            vim.api.nvim_buf_clear_namespace(
              vim.api.nvim_win_get_buf(w.id), NS, 0, -1)
          end
        end)
        if not ok then break end
      end
    end
  end

  ---Sync hatch mode with the focused view: a pair gets the hatch, anything
  ---else gets the native filler. Idempotent; runs on every layout event.
  hatch_sync = function()
    local view = dv_current()
    local wins = view and wins_of(view) or {}
    if #wins ~= 2 or vim.fn.exists('*diff_filler') == 0 then
      hatch_restore()
      return
    end
    if not saved_diffopt then saved_diffopt = vim.o.diffopt end

    -- oracle phase: stable raw-xdiff blocks (linematch out) with filler on,
    -- so diff_filler() reports the gaps the renderer itself would fill
    diffopt_apply(diffopt_strip(vim.o.diffopt, false, true))
    if not vim.o.diffopt:match '(^|,)filler(,|$)' then
      local s = vim.o.diffopt
      diffopt_apply(s == '' and 'filler' or s .. ',filler')
    end
    local gaps = {}
    for _, w in ipairs(wins) do
      local g = scan_gaps(w)
      if not g then hatch_restore() return end -- all-or-nothing: stay native
      gaps[#gaps + 1] = g
    end

    -- draw the hatch, then switch the native filler off; diffopt_changed()
    -- recomputes and re-renders, extmarks are untouched by diffopt
    for i, w in ipairs(wins) do
      pcall(vim.api.nvim_buf_clear_namespace, w.buf, NS, 0, -1)
      place_hatch(w, gaps[i])
      attach_rescan(w.buf)
    end
    diffopt_apply(diffopt_strip(vim.o.diffopt, true, false))
  end

  ---Idle net: repair a diffopt changed behind our back; a non-pair focused
  ---view needs the native filler; once the last view is gone, restore.
  ---Cheap when steady: one string compare per CursorHold.
  local function hatch_check()
    local view = dv_current()
    local wins = view and wins_of(view) or {}
    if #wins == 2 and vim.fn.exists('*diff_filler') == 1 then
      if not saved_diffopt
        or vim.o.diffopt ~= diffopt_strip(saved_diffopt, true, true) then
        hatch_sync()
      end
    elseif view then
      hatch_restore()
    else
      local lib = dv_lib()
      local alive = 0
      for _, v in ipairs((lib and lib.views) or {}) do
        if v.tabpage and vim.api.nvim_tabpage_is_valid(v.tabpage) then
          alive = alive + 1
        end
      end
      if alive == 0 then hatch_restore() end
    end
  end

  guard_call = function(fn)
    local ok = pcall(fn)
    if not ok then
      inert = true -- unexpected: stay native for the rest of the session
      pcall(hatch_restore)
    end
  end

  for _, pat in ipairs({ 'DiffviewViewPostLayout', 'DiffviewDiffBufWinEnter' }) do
    vim.api.nvim_create_autocmd('User', {
      pattern = pat,
      callback = function() if not inert then guard_call(hatch_sync) end end,
    })
  end
  vim.api.nvim_create_autocmd('User', {
    pattern = 'DiffviewViewEnter',
    callback = function() if not inert then guard_call(hatch_check) end end,
  })
  vim.api.nvim_create_autocmd('User', {
    pattern = 'DiffviewViewClosed',
    callback = function()
      if not inert then
        vim.schedule(function() guard_call(hatch_check) end)
      end
    end,
  })

  -- in-view edits change the gaps: the on_lines attachments placed by
  -- hatch_sync debounce the rescan (see attach_rescan above)

  vim.api.nvim_create_autocmd('CursorHold', {
    callback = function() if not inert then guard_call(hatch_check) end end,
  })
end

---------------------------------------------------------------------------
-- Scroll sync for the side-by-side pair (neovim#18883). Native scrollbind
-- propagation is delta-based off the FOCUSED window (do_check_scrollbind):
-- a wheel scroll restores curwin to the focused window before its exit
-- cleanup, so movement on the UNFOCUSED pane -- vertical or horizontal --
-- is invisible to it and the panes drift apart mid-review. WinScrolled is
-- state-based instead (every window's topline AND leftcol against a
-- snapshot) and fires after the scrolled command, so the handler re-syncs
-- from the scrolled window. Vertical drift rides diffview's own net-zero
-- <c-e><c-y> primitive (layout.lua sync_scroll): the win_call curwin switch
-- makes check_scrollbind's 'j' branch run diff_set_topline, the one
-- cross-buffer topline mapping that keeps hunks aligned (the two panes are
-- different buffers). Horizontal drift is moved with native zl/zh on the
-- partner by exactly the drift: set_leftcol keeps its cursor on-screen, so
-- the normal_cmd loop's validate_cursor never stomps leftcol back (a raw
-- winrestview leaves the cursor off-screen, gets stomped to the cursor, and
-- check_scrollbind then drags the scrolled pane back to the stale value).
-- The handler also defuses two native traps:
-- check_scrollbind copies the scrolled window's leftcol onto the partner
-- on ANY vertical move (scrollopt has 'h'), which is what zeroed the
-- horizontal position -- keeping both leftcols in sync here makes that
-- copy a no-op; and the trick leaves the unfocused pane in the statics'
-- old_curwin, so the NEXT wheel's exit cleanup would re-anchor it to the
-- focused topline and swallow the notch -- toggling 'scrollbind' on the
-- focused window re-baselines the statics (did_set_scrollbind runs
-- do_check_scrollbind(false), a pure snapshot). Acts only on exactly-two-
-- window pairs that actually drifted; the synced landing zone is a no-op,
-- so the events a sync provokes cannot ping-pong. Every step pcall-guarded.
---------------------------------------------------------------------------
do
  local busy = false
  local PRIMITIVE =
    vim.api.nvim_replace_termcodes('<c-e><c-y>', true, true, true)

  ---The two file windows of the pair the scrolled window belongs to, else
  ---nil. Same shape as the hatch block's wins_of: real diff windows, never
  ---the null buffer or panels; exactly two means a diff2 layout.
  local function pair_of(scrolled)
    local lib = dv_lib()
    if not lib then return nil end
    for _, view in ipairs(lib.views or {}) do
      local pair, hit = {}, false
      for _, w in ipairs((view.cur_layout and view.cur_layout.windows) or {}) do
        local ok, id = pcall(function()
          if not vim.api.nvim_win_is_valid(w.id) then return nil end
          local buf = vim.api.nvim_win_get_buf(w.id)
          local nm = vim.api.nvim_buf_get_name(buf)
          if vim.wo[w.id].diff and nm ~= '' and nm ~= 'diffview://null'
            and not nm:find('/panels/') then
            return w.id
          end
        end)
        if ok and id then
          if id == scrolled then hit = true end
          pair[#pair + 1] = id
        end
      end
      if hit and #pair == 2 then return pair[1], pair[2] end
    end
  end

  local function view(win)
    local ok, v = pcall(vim.api.nvim_win_call, win, vim.fn.winsaveview)
    if not ok or not v then return nil, nil end
    return v.topline, v.leftcol
  end

  vim.api.nvim_create_autocmd('WinScrolled', {
    desc = 'keep a two-window diff pair scroll-aligned when either pane scrolls',
    callback = function(args)
      if busy then return end
      local win = tonumber(args.match)
      if not win then return end
      local a, b = pair_of(win)
      if not a then return end
      local ta, la = view(a)
      local tb, lb = view(b)
      if not ta or not tb or not la or not lb then return end
      if ta == tb and la == lb then return end
      busy = true
      pcall(function()
        if ta ~= tb then
          -- Vertical drift: diffview's net-zero trick. The win_call curwin
          -- switch makes check_scrollbind's 'j' branch map the topline
          -- through the diff onto the partner (cross-buffer safe); the
          -- focused pane is already synced natively, so this only runs for
          -- unfocused scrolls.
          vim.api.nvim_win_call(win, function()
            vim.cmd('norm! ' .. PRIMITIVE)
          end)
        end
        if la ~= lb then
          -- Horizontal drift: move the partner by exactly the drift with
          -- native zl/zh -- set_leftcol-based (normal.c nv_z), so the
          -- partner's cursor stays on-screen and no validate_cursor stomp
          -- can pull leftcol back; the command's exit cleanup copies the
          -- new leftcol onto the scrolled pane as well (set_leftcol, a
          -- no-op when already aligned). Re-read the partner first: the
          -- vertical trick above may have moved it already (check_scrollbind
          -- copies the mover's leftcol onto the partner on ANY vertical
          -- move, scrollopt has 'h').
          local src = (win == a) and la or lb
          local dst = (win == a) and b or a
          local _, dst_l = view(dst)
          local d = src - (dst_l or ((dst == a) and la or lb))
          if d > 0 then
            vim.api.nvim_win_call(dst, function()
              vim.cmd('norm! ' .. d .. 'zl')
            end)
          elseif d < 0 then
            vim.api.nvim_win_call(dst, function()
              vim.cmd('norm! ' .. (-d) .. 'zh')
            end)
          end
        end
        -- Re-baseline the scrollbind statics onto the focused window: the
        -- trick leaves the unfocused pane in old_curwin, and the next
        -- wheel's exit cleanup would then hit the 'j' branch and re-anchor
        -- that pane to the focused topline, swallowing the notch. Toggling
        -- 'scrollbind' runs did_set_scrollbind's do_check_scrollbind(false)
        -- -- a pure snapshot, no movement.
        local focus = vim.api.nvim_get_current_win()
        if vim.api.nvim_win_is_valid(focus) and vim.wo[focus].scrollbind then
          vim.api.nvim_win_call(focus, function()
            vim.wo[focus].scrollbind = false
            vim.wo[focus].scrollbind = true
          end)
        end
      end)
      busy = false
    end,
  })
end

---------------------------------------------------------------------------
-- 7. Buffer line: numbered buffers at the top, matching Cmd+1..9
---------------------------------------------------------------------------
local function listed_bufs()
  return vim.tbl_map(function(b) return b.bufnr end, vim.fn.getbufinfo({ buflisted = 1 }))
end

function _G.BufTabline()
  local s, cur = '', vim.api.nvim_get_current_buf()
  for i, b in ipairs(listed_bufs()) do
    local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(b), ':t')
    if name == '' then name = '[No Name]' end
    local mod = vim.bo[b].modified and ' ●' or ''
    s = s .. (b == cur and '%#TabLineSel#' or '%#TabLine#')
        .. '%' .. b .. '@v:lua.BufTablineClick@ ' .. (i <= 9 and (i .. ' ') or '') .. name .. mod .. ' %X'
  end
  return s .. '%#TabLineFill#'
end

function _G.BufTablineClick(bufnr)
  if dv_current() then return vim.notify(DV_BUSY, vim.log.levels.INFO) end
  vim.cmd.buffer(bufnr)
end

vim.o.showtabline = 2
vim.o.tabline = '%!v:lua.BufTabline()'

-- First normal editing window (not the file tree or a floating window).
local function main_win()
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local b = vim.api.nvim_win_get_buf(w)
    if vim.bo[b].buftype == '' and vim.api.nvim_win_get_config(w).relative == '' then return w end
  end
end

local function goto_buf(i)
  if dv_current() then return vim.notify(DV_BUSY, vim.log.levels.INFO) end
  local b = listed_bufs()[i]
  if not b then return end
  if vim.fn.mode() == 'i' then vim.cmd.stopinsert() end
  local w = main_win()
  if w then vim.api.nvim_set_current_win(w) end
  vim.cmd.buffer(b)
end

local function close_buf()
  -- inside a view, closing means closing the whole view: it's one atomic unit
  if dv_current() then return vim.cmd.DiffviewClose() end
  local b = vim.api.nvim_get_current_buf()
  if vim.bo[b].modified then return vim.notify('Unsaved changes, :w first (or :bd!)', vim.log.levels.WARN) end
  if #listed_bufs() > 1 then vim.cmd.bprevious() else vim.cmd.enew() end
  pcall(vim.cmd.bdelete, b)
end

---------------------------------------------------------------------------
-- 8. Sidebar (Cmd+B): file tree
---------------------------------------------------------------------------
-- Cmd+B: always move focus to the sidebar, opening it if needed; it only closes
-- when the focus is already on it (so you never lose the tree by accident).
-- Inside a diff view the same rule toggles the view's own file-list panel.
local function sidebar_toggle()
  local view = dv_current()
  if view then
    local panel = view.panel
    if panel and type(panel.is_focused) == 'function' then
      if panel:is_focused() then
        return panel:close() -- focused: hide the panel
      end
      return panel:focus() -- hidden: show it; visible elsewhere: just focus it
    end
    return vim.notify('Diff view file panel is not available', vim.log.levels.INFO)
  end
  local api = require('nvim-tree.api')
  if api.tree.is_visible() and api.tree.is_tree_buf(vim.api.nvim_get_current_buf()) then
    api.tree.close()
  else
    api.tree.open() -- opens if closed, otherwise just moves focus there (current file revealed)
  end
end

-- Quitting the last real window also closes the tree, so :q exits Neovim.
vim.api.nvim_create_autocmd('QuitPre', {
  callback = function()
    local cur = vim.api.nvim_get_current_win()
    for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      local ft = vim.bo[vim.api.nvim_win_get_buf(w)].filetype
      if w ~= cur and ft ~= 'NvimTree' and vim.api.nvim_win_get_config(w).relative == '' then return end
    end
    pcall(require('nvim-tree.api').tree.close)
  end,
})

---------------------------------------------------------------------------
-- 8b. Git overview (Cmd+Shift+G): pick a repo under the start folder, then
--     browse its changed files with a diff preview. Read-only.
---------------------------------------------------------------------------
local git_readonly = { ['right'] = false, ['left'] = false, ['ctrl-x'] = false } -- no stage/unstage/reset

local function git_overview()
  local fzf, root = require('fzf-lua'), vim.fn.getcwd()
  fzf.fzf_exec(
    [[find . -maxdepth 4 \( -name node_modules -o -name .terraform -o -name .venv \) -prune -o -name .git -print -prune | sort]],
    {
      prompt = 'Repo> ',
      cwd = root,
      fn_transform = function(line) -- "./infra/.git" -> "infra"
        local dir = line:gsub('^%./', ''):gsub('/?%.git$', '')
        return dir == '' and '.' or dir
      end,
      actions = {
        ['default'] = function(sel)
          if not sel[1] then return end
          fzf.git_status({ cwd = vim.fs.joinpath(root, sel[1]), actions = git_readonly })
        end,
      },
    }
  )
end

---------------------------------------------------------------------------
-- 8c. Recent projects: `nvim <dir>` opens the dir as a workspace (it becomes
--     the cwd, the tree roots there, the dir is remembered); a bare `nvim`
--     shows a picker of recent dirs with the start dir pinned on top.
--     Logic lives in lua/recent.lua.
---------------------------------------------------------------------------
local recent = require('recent')

vim.api.nvim_create_autocmd('VimEnter', {
  callback = function() recent.on_startup() end,
})

vim.api.nvim_create_user_command('Recent', function() recent.pick() end,
  { desc = 'Open a recent project dir' })

---------------------------------------------------------------------------
-- 9. Keymaps (VS Code style)
---------------------------------------------------------------------------
local map = vim.keymap.set
-- fzf-lua loads on first use instead of at startup.
local fzf = setmetatable({}, { __index = function(_, fn) return function() require('fzf-lua')[fn]() end end })
-- Shifted Cmd keys can arrive as <D-S-x> or <D-X> depending on the terminal; map both.
local function dmap(mode, key, rhs, desc)
  map(mode, '<D-' .. key .. '>', rhs, { desc = desc })
  if key:match('^S%-%a$') then map(mode, '<D-' .. key:sub(3):upper() .. '>', rhs, { desc = desc }) end
end

for i = 1, 9 do dmap({ 'n', 'i' }, tostring(i), function() goto_buf(i) end, 'Go to buffer ' .. i) end
dmap({ 'n', 'i', 'v' }, 's', '<Cmd>write<CR>', 'Save')
dmap('n', 'w', close_buf, 'Close buffer')
dmap('n', 'b', sidebar_toggle, 'Toggle sidebar')
-- outside_view(...) refuses inside a diff view (see "Diffview view guards"):
-- every picker that can land you in another file would tear the review apart.
dmap('n', 'S-e', outside_view(function() require('nvim-tree.api').tree.open({ find_file = true }) end), 'Focus file tree')
dmap('n', 'S-g', outside_view(git_overview), 'Git overview (pick repo)')
dmap('n', 'p', outside_view(fzf.files), 'Find file')
dmap('n', 'r', outside_view(recent.pick), 'Recent projects')
dmap('n', 'S-p', outside_view(fzf.commands), 'Command palette')
dmap('n', 'S-f', outside_view(fzf.live_grep), 'Search in files')
dmap('n', 'S-o', outside_view(fzf.lsp_document_symbols), 'Go to symbol in file')
dmap('n', 't', outside_view(fzf.lsp_live_workspace_symbols), 'Go to symbol in workspace')
dmap('n', 'S-m', outside_view(fzf.diagnostics_workspace), 'Problems')
dmap('n', 'e', outside_view(fzf.buffers), 'Open buffers')
dmap('n', '.', vim.lsp.buf.code_action, 'Code action')
dmap('n', 'S-v', '<Cmd>RenderMarkdown toggle<CR>', 'Toggle markdown preview')
map('n', '<D-/>', 'gcc', { remap = true, desc = 'Toggle comment' })
map('v', '<D-/>', 'gc', { remap = true, desc = 'Toggle comment' })
map('n', '<F2>', vim.lsp.buf.rename, { desc = 'Rename symbol' })
map('n', '<F12>', outside_view(vim.lsp.buf.definition), { desc = 'Go to definition' })
map('n', '<Esc>', '<Cmd>nohlsearch<CR>')
map('n', 'ln', toggle_line_numbers, { desc = 'Toggle line numbers' })

-- Git hunks (rarely needed, so on the leader key)
map('n', ']h', '<Cmd>Gitsigns nav_hunk next<CR>', { desc = 'Next git hunk' })
map('n', '[h', '<Cmd>Gitsigns nav_hunk prev<CR>', { desc = 'Previous git hunk' })
map('n', '<leader>hp', '<Cmd>Gitsigns preview_hunk<CR>', { desc = 'Preview hunk' })
map('n', '<leader>hs', '<Cmd>Gitsigns stage_hunk<CR>', { desc = 'Stage hunk' })
map('n', '<leader>hr', '<Cmd>Gitsigns reset_hunk<CR>', { desc = 'Reset hunk' })
map('n', '<leader>hd', '<Cmd>Gitsigns diffthis HEAD<CR>', { desc = 'Diff file against HEAD' })
-- Diffview: review everything that changed side by side, or the commit history
-- of the file under the cursor. One view per repo: gd/gf focus the existing one
-- and replace it when the other kind is asked for, instead of spawning more.
map('n', '<leader>gd', function() dv_open('DiffviewFiles', 'DiffviewOpen') end,
  { desc = 'Diff all changes (side by side)' })
map('n', '<leader>gf', function() dv_open('DiffviewFileHistory', 'DiffviewFileHistory %') end,
  { desc = 'History of current file' })
