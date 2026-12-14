-- ~/.config/nvim/init.lua
-- NeoCode: a minimal DevOps Neovim config for Neovim 0.12+ (uses the built-in
-- vim.pack).
-- Main shortcuts are Cmd (<D-…>) keys forwarded by Ghostty; Space opens a menu
-- of the rest (section 10).

vim.loader.enable() -- cache compiled Lua modules (faster startup)
local INIT_START = vim.uv.hrtime() -- the home page shows how long startup took

---------------------------------------------------------------------------
-- 1. Options
---------------------------------------------------------------------------
vim.g.mapleader = ' '                               -- Space: the leader menu (section 10)
vim.g.loaded_netrw, vim.g.loaded_netrwPlugin = 1, 1 -- nvim-tree replaces netrw

-- Settings: a few on/off choices, remembered across restarts in
-- stdpath('state')/devops-settings.json. Change them in the settings menu
-- (<Space>, or :Settings, defined with the keymaps) or with the toggles that
-- own them (:FormatToggle, <Space>ln). Unknown or broken files fall back to
-- the defaults.
local Settings = {
  defaults = {
    format_on_save = true,       -- LSP formatting on :w (YAML/markdown never)
    relative_numbers = true,     -- relative line numbers (else absolute)
    statusline_percent = false,  -- percentage through the file in the status line
    diff_list_flat = false,      -- diff view's file list: flat (path after the name) or folders
    tree_repo_branches = true,   -- file tree: branch next to every repo's folder
    repos_show_clean = true,     -- review's Repositories: list repos without changes (muted)
  },
  labels = {
    format_on_save = 'Format on save',
    relative_numbers = 'Relative line numbers',
    statusline_percent = 'Status line: percentage through file',
    diff_list_flat = 'Diff file list: flat, path after the name',
    tree_repo_branches = 'File tree: branch next to repo folders',
    repos_show_clean = 'Review: list repos without changes',
  },
  order = { 'format_on_save', 'relative_numbers', 'statusline_percent', 'diff_list_flat',
    'tree_repo_branches', 'repos_show_clean' },
  values = {},
}
do
  local path = vim.fn.stdpath('state') .. '/devops-settings.json'
  local ok, data = pcall(function() return vim.json.decode(table.concat(vim.fn.readfile(path), '\n')) end)
  for k, v in pairs(Settings.defaults) do
    Settings.values[k] = (ok and type(data) == 'table' and type(data[k]) == type(v)) and data[k] or v
  end
  function Settings.get(k) return Settings.values[k] end
  function Settings.set(k, v)
    Settings.values[k] = v
    vim.fn.mkdir(vim.fn.fnamemodify(path, ':h'), 'p')
    pcall(vim.fn.writefile, { vim.json.encode(Settings.values) }, path)
    for _, fn in ipairs(Settings.on_change[k] or {}) do pcall(fn, v) end
  end
  ---Run fn(value) whenever setting k changes.
  Settings.on_change = {}
  function Settings.watch(k, fn)
    Settings.on_change[k] = Settings.on_change[k] or {}
    table.insert(Settings.on_change[k], fn)
  end
end

local o = vim.opt
local rel = Settings.get('relative_numbers')
o.number, o.relativenumber = not rel, rel -- <Space>ln or :Ln toggles, the choice is remembered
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
o.fillchars:append({ diff = '╲' }) -- diff filler rows as a diagonal hatch, not dashes
o.completeopt = { 'menuone', 'noselect', 'popup' }

-- Flip between absolute line numbers and relative ones (cursor line shows 0,
-- its neighbours 1,2,3, …) everywhere at once: every window in every tab that
-- shows numbers, plus the global default for windows opened later. Windows
-- with numbers off (file tree, panels, terminals, floats) stay off. `:Ln` and
-- `<Space>ln` do the same (user commands must start uppercase, and `:ln` is
-- Vim's own :lnoremap).
local function apply_line_numbers(relative)
  vim.go.relativenumber, vim.go.number = relative, not relative
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    if vim.wo[w].number or vim.wo[w].relativenumber then
      vim.api.nvim_set_option_value('relativenumber', relative, { scope = 'local', win = w })
      vim.api.nvim_set_option_value('number', not relative, { scope = 'local', win = w })
    end
  end
end
Settings.watch('relative_numbers', apply_line_numbers)

local function toggle_line_numbers()
  local relative = not vim.go.relativenumber
  Settings.set('relative_numbers', relative) -- applies it (watch above) and remembers it
  vim.notify('Line numbers: ' .. (relative and 'relative' or 'absolute'))
end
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
  gh('echasnovski/mini.icons'),                                      -- file icons (Nerd Font glyphs, Catppuccin colours)
  gh('lewis6991/gitsigns.nvim'),                                     -- git gutter + side-by-side diff
  gh('sindrets/diffview.nvim'),                                      -- side-by-side diff review of all changes
  gh('MeanderingProgrammer/render-markdown.nvim'),                   -- markdown preview in the editor
  { src = gh('catppuccin/nvim'),                 name = 'catppuccin' }, -- colorscheme
})

-- File icons: mini.icons instead of nvim-web-devicons, for the VS Code
-- Catppuccin icon theme's look -- a terminal can't draw its SVG icons, but
-- mini.icons colours its Nerd Font glyphs from a small set of groups that
-- catppuccin paints in its palette (the 'mini' integration below), instead of
-- devicons' per-language rainbow. It stands in for nvim-web-devicons, so
-- nvim-tree, diffview and fzf-lua pick it up unchanged; this must run before
-- any of them loads. The additions fill gaps for files this setup meets often.
require('mini.icons').setup({
  extension = {
    tfstate = { glyph = '󱁢', hl = 'MiniIconsGrey' },   -- Terraform state
    log     = { glyph = '󰌱', hl = 'MiniIconsGrey' },
    pub     = { glyph = '󰌆', hl = 'MiniIconsYellow' }, -- public keys
    key     = { glyph = '󰌆', hl = 'MiniIconsRed' },    -- private keys
  },
  file = {
    ['Chart.lock']     = { glyph = '󰌾', hl = 'MiniIconsGrey' },
    ['.helmignore']    = { glyph = '󰊢', hl = 'MiniIconsGrey' },
    ['Caddyfile']      = { glyph = '󰒓', hl = 'MiniIconsGreen' },
    ['ghostty.config'] = { glyph = '󰒓', hl = 'MiniIconsGrey' },
  },
})
MiniIcons.mock_nvim_web_devicons()

require('catppuccin').setup({
  flavour = 'frappe',
  transparent_background = true,
  integrations = { mini = { enabled = true } }, -- MiniIcons* groups in the palette
})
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
-- Mason's bin dir goes on PATH directly; the plugin itself only loads for :Mason / :NeoCodeInstall.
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

local function install_servers()
  load_mason()
  vim.cmd('MasonInstall yaml-language-server json-lsp taplo basedpyright ruff terraform-ls tflint '
    .. 'helm-ls ansible-language-server gitlab-ci-ls dockerfile-language-server '
    .. 'docker-compose-language-service bash-language-server shellcheck marksman lua-language-server')
end
vim.api.nvim_create_user_command('NeoCodeInstall', install_servers, { desc = 'Install all language servers via Mason' })
-- the name before NeoCode, kept so old notes and habits still work
vim.api.nvim_create_user_command('DevopsInstall', install_servers, { desc = 'Same as :NeoCodeInstall' })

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
vim.g.format_on_save = Settings.get('format_on_save')
Settings.watch('format_on_save', function(v) vim.g.format_on_save = v end)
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
  Settings.set('format_on_save', not vim.g.format_on_save) -- remembered across restarts
  vim.notify('Format on save: ' .. tostring(vim.g.format_on_save))
end, {})

---------------------------------------------------------------------------
-- 6. Plugin setup
---------------------------------------------------------------------------
require('gitsigns').setup({})
require('render-markdown').setup({})

-- The workspace's repos (lua/repos.lua): the folder's own repo and every repo
-- in its subfolders, with branch and change counts, refreshed in the
-- background. Used by the review (Repositories section, Space g r), the file
-- tree (branch labels), the status line and the home page.
local Repos = require('repos')
Repos.setup()

-- VS Code-style diff review: :DiffviewOpen puts every change -- modified, staged,
-- untracked, conflicts -- in one tabpage: file list on the left, side-by-side
-- old|new diff on the right. enhanced_diff_hl highlights changed words inside a
-- line, like VS Code. In the diff panes <Tab>/<S-Tab> jump to the next/previous
-- change in the file; in the file panel they open the next/previous file. g? help,
-- q close.

---Diff panes: <Tab>/<S-Tab> jump between the changes of the current file
---(native ]c / [c, count-aware) and centre the one landed on. At the last
---(first) change the cursor stays; the file panel's <Tab> moves on.
local function dv_hunk_jump(key)
  return function()
    local before = vim.api.nvim_win_get_cursor(0)
    pcall(vim.cmd, 'normal! ' .. vim.v.count1 .. key)
    if vim.api.nvim_win_get_cursor(0)[1] ~= before[1] then vim.cmd('normal! zz') end
  end
end

---Panel keymaps: q closes the view; the open keys focus the opened diff.
---<Space>b in the review: the same rule as the file tree (section 8) --
---focus the file list, hide it only while it has focus. diffview's own
---<leader>b toggles it from anywhere.
local function dv_sidebar_key()
  return { 'n', '<leader>b', function() _G.DevopsSidebarToggle() end, { desc = 'Focus / hide the file list' } }
end

---]r / [r: the next / previous repo with changes (its review).
local function dv_repo_step_keys()
  return {
    { 'n', ']r', function() _G.NeoCodeRepoStep(1) end, { desc = 'Next repo with changes' } },
    { 'n', '[r', function() _G.NeoCodeRepoStep(-1) end, { desc = 'Previous repo with changes' } },
  }
end

local function dv_panel_keys()
  local focus = require('diffview.actions').focus_entry
  local keys = { { 'n', 'q', function() _G.NeoCodeCloseReview() end, { desc = 'Close the review' } }, dv_sidebar_key() }
  -- on a row of the Repositories section: switch to that repo's review
  local function open()
    if _G.NeoCodeRepoRowOpen and _G.NeoCodeRepoRowOpen() then return end
    focus()
  end
  for _, lhs in ipairs({ '<cr>', 'o', 'l' }) do -- diffview's own spellings
    keys[#keys + 1] = { 'n', lhs, open, { desc = 'Open the diff and focus it' } }
  end
  -- the mouse, like the file tree: a single click expands / collapses a
  -- folder or shows a change in passing (italic tab, focus stays in the
  -- list); a double click goes into its diff and keeps the tab
  local select = require('diffview.actions').select_entry
  local function item_is_dir()
    local lib = require('diffview.lib')
    local v = lib.get_current_view()
    local ok, item = pcall(function() return v.panel:get_item_at_cursor() end)
    return ok and item ~= nil and item.path == nil and item.collapsed ~= nil
  end
  keys[#keys + 1] = { 'n', '<LeftRelease>', function()
    local m = vim.fn.getmousepos()
    if m.winid ~= vim.api.nvim_get_current_win() or m.line ~= vim.fn.line('.') then return end
    if _G.NeoCodeRepoRowOpen and _G.NeoCodeRepoRowOpen() then return end
    select()
  end, { desc = 'Click: show in passing / expand' } }
  keys[#keys + 1] = { 'n', '<2-LeftMouse>', function()
    if item_is_dir() then return end -- the first click already toggled it
    open()
  end, { desc = 'Double-click: open the diff and focus it' } }
  vim.list_extend(keys, dv_repo_step_keys())
  return keys
end

-- The review's file lists are lists, not text: Vim's editing keys (insert,
-- change, delete, put, undo, visual mode, ...) do nothing there instead of
-- failing with "E21: Cannot make changes" or opening insert mode. diffview's
-- own keys win: a key it maps (s stage, X discard, o open, i list style, ...)
-- keeps its action, and its longer keys (dX) still work after a no-op prefix.
do
  local EDIT_KEYS = {
    'i', 'I', 'a', 'A', 'o', 'O', 's', 'S', 'c', 'C', 'x', 'X', 'd', 'D', 'p', 'P',
    'r', 'R', 'u', 'U', 'J', '~', '.', '<', '>', '=', 'v', 'V', 'Q', '&',
    '<C-v>', '<C-r>', '<C-a>', '<C-x>', '<Del>', '<Insert>',
    'gu', 'gU', 'g~', 'gJ', 'gp', 'gP', 'gi', 'gI', 'gv', 'gQ', 'g&',
    -- whole commands next to diffview's dX: resolved at once, no key wait
    'dd', 'dw', 'cc', 'cw', '>>', '<<',
  }
  vim.api.nvim_create_autocmd('FileType', {
    pattern = { 'DiffviewFiles', 'DiffviewFileHistory' },
    callback = function(args)
      -- after diffview has mapped its keys for this buffer
      vim.schedule(function()
        if not vim.api.nvim_buf_is_valid(args.buf) then return end
        vim.api.nvim_buf_call(args.buf, function()
          for _, k in ipairs(EDIT_KEYS) do
            local m = vim.fn.maparg(k, 'n', false, true)
            if m.buffer ~= 1 then
              vim.keymap.set('n', k, '<Nop>', { buffer = args.buf, desc = 'Nothing (a list, not text)' })
            end
          end
        end)
      end)
    end,
  })
end

-- Diffview loads on first use, not at startup (about 5 ms saved): dv_load()
-- runs its setup and the patches below once, from <Space>gd/gf, the Diff tab
-- and the :Diffview* commands (defined here so a typed command loads it too).
local dv_loaded = false
local dv_patch_job, dv_patch_ui -- filled in below, applied by dv_load()

local function dv_load()
  if dv_loaded then return end
  dv_loaded = true
  require('diffview').setup({
  enhanced_diff_hl = true,
  -- pixel-match the nvim-tree sidebar (width 34) so the two left panels read as
  -- one column; deep-merged, so diffview's other file_panel defaults stay
  file_panel = {
    win_config = { width = 34 },
    -- folders, or a flat list with the path after the name (a setting)
    listing_style = Settings.get('diff_list_flat') and 'list' or 'tree',
  },
  view = {
    -- layouts stay at their defaults (diff2_horizontal = side by side)
    -- no winbar labels ("INDEX - …"): the first row of every window is the
    -- empty spacer under the top bar (section 7); the review's tab says
    -- what is compared (name / name (staged) / name @commit)
    default      = { disable_diagnostics = true, winbar_info = false },
    file_history = { disable_diagnostics = true, winbar_info = false },
  },
  keymaps = {
    -- diffview ships no close key; q is the VS Code habit
    -- '<tab>' / '<s-tab>' spelled exactly like diffview's defaults: its merge
    -- keys on the lhs string, so a different spelling would map both
    view               = {
      { 'n', 'q', function() _G.NeoCodeCloseReview() end, { desc = 'Close the review' } },
      { 'n', '<tab>', dv_hunk_jump(']c'), { desc = 'Next change in this file' } },
      { 'n', '<s-tab>', dv_hunk_jump('[c'), { desc = 'Previous change in this file' } },
      dv_sidebar_key(),
      unpack(dv_repo_step_keys()),
    },
    -- opening a file from a panel moves focus to its diff (focus_entry);
    -- folders still just fold/unfold. <tab>/<s-tab> keep focus in the panel.
    file_panel         = dv_panel_keys(),
    file_history_panel = dv_panel_keys(),
  },
  })
  dv_patch_job()
  dv_patch_ui()
end

-- the "Diff file list: flat" setting, live: new views read it from the
-- config, open ones switch like diffview's own listing-style toggle
Settings.watch('diff_list_flat', function(flat)
  if not dv_loaded then return end
  local style = flat and 'list' or 'tree'
  pcall(function() require('diffview.config').get_config().file_panel.listing_style = style end)
  for _, v in ipairs(require('diffview.lib').views or {}) do
    local p = v.panel
    if p and p.listing_style and p.update_components then
      pcall(function()
        p.listing_style = style
        p:update_components()
        p:render()
        p:redraw()
      end)
    end
  end
end)

-- diffview's own plugin file would define these commands at startup; ours
-- load diffview first. Same behaviour otherwise (see plugin/diffview.lua).
vim.g.diffview_nvim_loaded = 1
do
  local function dv() dv_load(); return require('diffview') end
  local function args(ctx) return require('diffview.arg_parser').scan(ctx.args).args end
  local function complete(...) return dv().completion(...) end
  local cmd = vim.api.nvim_create_user_command
  cmd('DiffviewOpen', function(ctx) dv().open(args(ctx)) end, { nargs = '*', complete = complete })
  cmd('DiffviewFileHistory', function(ctx)
    dv().file_history(ctx.range > 0 and { ctx.line1, ctx.line2 } or nil, args(ctx))
  end, { nargs = '*', complete = complete, range = true })
  cmd('DiffviewClose', function() dv().close() end, { nargs = 0, bang = true })
  cmd('DiffviewFocusFiles', function() dv().emit('focus_files') end, { nargs = 0, bang = true })
  cmd('DiffviewToggleFiles', function() dv().emit('toggle_files') end, { nargs = 0, bang = true })
  cmd('DiffviewRefresh', function() dv().emit('refresh_files') end, { nargs = 0, bang = true })
  cmd('DiffviewLog', function()
    dv_load()
    vim.cmd(('sp %s | norm! G'):format(vim.fn.fnameescape(DiffviewGlobal.logger.outfile)))
  end, { nargs = 0, bang = true })
end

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
dv_patch_job = function()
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
--  5. Muted hatch for missing lines. Where a line exists on one side only,
--     nvim draws filler rows; 'fillchars' diff:╲ makes them a diagonal
--     hatch (VS Code's gap band) and DiffDelete is pointed at a dim grey.
--  6. Line-true cursor in the other pane: upstream copies the worktree
--     pane's line number onto the index pane (see the sync_scroll wrap).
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
    -- Divergence 5: filler rows recede -- the dimmest placeholder grey, no bg
    vim.api.nvim_set_hl(0, 'DevopsDiffHatch', { fg = pal.surface1 })
  end
  char_hl_apply()
  vim.api.nvim_create_autocmd('ColorScheme', { callback = char_hl_apply })

  -- Divergence 7: the file list's rows, VS Code style. diffview starts each
  -- row with the status letter (M, A, D, ?, …) plus a fixed indent; here the
  -- letter -- after the +added -removed counts -- sits at the right edge and
  -- the row is indented exactly like nvim-tree's (2 per level: a folder's
  -- arrow at 2*depth, a file's icon at 2*depth + 2), so both side panels
  -- line up, leaving the rest of the width to the file name. In the
  -- flat list (setting "Diff file list: flat") the folder path follows the
  -- name, muted. Too long: the path is cut first (from its start), then the
  -- name. diffview's renderer is one module the panel requires on each
  -- render; this replaces it whole (same sections, headers and colours).
  local function dv_make_renderer(config, hl, utils)
    local pl = utils.path
    local W = vim.fn.strdisplaywidth

    local function cut_end(s, n)
      if W(s) <= n then return s end
      if n <= 1 then return n == 1 and '…' or '' end
      local out = ''
      for i = 0, vim.fn.strchars(s) - 1 do
        local c = vim.fn.strcharpart(s, i, 1)
        if W(out .. c) > n - 1 then break end
        out = out .. c
      end
      return out .. '…'
    end
    local function cut_start(s, n)
      if W(s) <= n then return s end
      if n <= 1 then return n == 1 and '…' or '' end
      local out = ''
      for i = vim.fn.strchars(s) - 1, 0, -1 do
        local c = vim.fn.strcharpart(s, i, 1)
        if W(c .. out) > n - 1 then break end
        out = c .. out
      end
      return '…' .. out
    end

    ---One row: `lead` pieces, name, optional muted path on the left; `right`
    ---pieces at the right edge of `width`.
    local function row(comp, width, lead, name, name_hl, path, right)
      local lw, rw = 0, 0
      for _, p in ipairs(lead) do lw = lw + W(p[1]) end
      for _, p in ipairs(right) do rw = rw + W(p[1]) end
      local room = math.max(width - lw - rw - 1, 1) -- 1: a gap before the right part
      local tail = (path and path ~= '') and path or nil
      if W(name) > room then
        name, tail = cut_end(name, room), nil
      elseif tail and W(name) + 1 + W(tail) > room then
        local left = room - W(name) - 1
        tail = left >= 3 and cut_start(tail, left) or nil
      end
      for _, p in ipairs(lead) do comp:add_text(p[1], p[2]) end
      comp:add_text(name, name_hl)
      local used = lw + W(name)
      if tail then
        comp:add_text(' ' .. tail, 'DiffviewFilePanelPath')
        used = used + 1 + W(tail)
      end
      comp:add_text((' '):rep(math.max(width - used - rw, 1)))
      for _, p in ipairs(right) do comp:add_text(p[1], p[2]) end
      comp:ln()
    end

    -- lines in a file on disk (git has no numbers for untracked files),
    -- cached by size and mtime; nil for binaries and very large files
    local line_cache = {}
    local function file_lines(path)
      local st = path and vim.uv.fs_stat(path)
      if not (st and st.type == 'file') or st.size > 8 * 1024 * 1024 then return nil end
      local key = path .. ':' .. st.size .. ':' .. st.mtime.sec .. '.' .. st.mtime.nsec
      if line_cache[path] and line_cache[path].key == key then return line_cache[path].n end
      local fd = io.open(path, 'rb')
      if not fd then return nil end
      local data = fd:read('*a') or ''
      fd:close()
      local n
      if not data:find('\0', 1, true) then
        n = select(2, data:gsub('\n', ''))
        if #data > 0 and data:sub(-1) ~= '\n' then n = n + 1 end
      end
      line_cache[path] = { key = key, n = n }
      return n
    end

    -- git's "?" (untracked) reads as U, like the file tree and VS Code
    local function shown_status(s) return s == '?' and 'U' or s end

    local function render_file(comp, width, show_path, depth)
      local file = comp.context
      local right = {}
      -- a new file: its length as added lines; a deleted one: as removed
      local whole
      if file.status == 'A' or file.status == '?' then
        local n = file.stats and file.stats.additions or (file.status == '?' and file_lines(file.absolute_path))
        if n then whole = { '+' .. n, 'DiffviewFilePanelInsertions' } end
      elseif file.status == 'D' and file.stats and file.stats.deletions then
        whole = { '-' .. tostring(file.stats.deletions), 'DiffviewFilePanelDeletions' }
      end
      if whole then
        right[#right + 1] = whole
        right[#right + 1] = { ' ' }
      elseif file.stats then
        if file.stats.additions then
          right[#right + 1] = { '+' .. file.stats.additions, 'DiffviewFilePanelInsertions' }
          right[#right + 1] = { ' ' }
          right[#right + 1] = { '-' .. tostring(file.stats.deletions), 'DiffviewFilePanelDeletions' }
          right[#right + 1] = { ' ' }
        elseif file.stats.conflicts then
          local has = file.stats.conflicts > 0
          right[#right + 1] = { tostring(has and file.stats.conflicts or config.get_config().signs.done),
            has and 'DiffviewFilePanelConflicts' or 'DiffviewFilePanelInsertions' }
          right[#right + 1] = { ' ' }
        end
      end
      if file.kind == 'conflicting' and not (file.stats and file.stats.conflicts) then
        right[#right + 1] = { '! ', 'DiffviewFilePanelConflicts' }
      end
      right[#right + 1] = { shown_status(file.status), hl.get_git_hl(file.status) }
      local icon, icon_hl = hl.get_file_icon(file.basename, file.extension)
      -- nvim-tree's layout: a file's icon 2 past its depth's arrow column,
      -- in line with the icons of folders at the same level
      local lead = { { (' '):rep(depth and depth * 2 + 2 or 0) } }
      if icon and icon ~= '' then lead[#lead + 1] = { icon, icon_hl } end
      row(comp, width, lead, file.basename,
        file.active and 'DiffviewFilePanelSelected' or 'DiffviewFilePanelFileName',
        show_path and file.parent_path or nil, right)
    end

    local function dir_status(ctx, tree_options)
      local fs = tree_options.folder_statuses
      if fs == 'always' or (fs == 'only_folded' and ctx.collapsed) then return shown_status(ctx.status) end
      return ' '
    end

    local function render_tree(comp, width, depth)
      local conf = config.get_config()
      if comp.name == 'file' then return render_file(comp, width, false, depth) end
      if comp.name ~= 'directory' then return end
      local dir, items, ctx = comp.components[1], comp.components[2], comp.context
      local lead = {
        { (' '):rep(depth * 2) },
        { (ctx.collapsed and conf.signs.fold_closed or conf.signs.fold_open) .. ' ', 'DiffviewNonText' },
      }
      if conf.use_icons then
        lead[#lead + 1] = { (ctx.collapsed and conf.icons.folder_closed or conf.icons.folder_open) .. ' ',
          'DiffviewFolderSign' }
      end
      row(dir, width, lead, ctx.name, 'DiffviewFolderName', nil,
        { { dir_status(ctx, conf.file_panel.tree_options), hl.get_git_hl(ctx.status) } })
      if not ctx.collapsed then
        for _, item in ipairs(items.components) do render_tree(item, width, depth + 1) end
      end
    end

    local function render_files(style, comp, width)
      for _, c in ipairs(comp.components) do
        if style == 'list' then render_file(c, width, true) else render_tree(c, width, 0) end
      end
    end

    return function(panel)
      if not panel.render_data then return end
      panel.render_data:clear()
      local conf = config.get_config()
      local width = panel:infer_width()
      if panel.winid and vim.api.nvim_win_is_valid(panel.winid) then
        local info = vim.fn.getwininfo(panel.winid)[1]
        width = info.width - info.textoff
      end
      width = math.max(width - 1, 10) -- 1: never touch the window edge

      local comp = panel.components.path.comp
      comp:add_line(pl:truncate(pl:vim_fnamemodify(panel.adapter.ctx.toplevel, ':~'), width - 6),
        'DiffviewFilePanelRootPath')
      local help = conf.show_help_hints and panel.help_mapping
      if help then
        comp:add_text('Help: ', 'DiffviewFilePanelPath')
        comp:add_line(panel.help_mapping, 'DiffviewFilePanelCounter')
        comp:add_line()
      end

      -- Repositories, when the workspace has more than one: this review's
      -- repo marked ›, the others to switch to (Enter, ]r / [r). Branch muted
      -- after the name, the number of changes at the edge; repos without
      -- changes muted (or left out: setting "Review: list repos without
      -- changes"). Their buffer lines go to panel.neocode_repo_rows.
      panel.neocode_repo_rows = {}
      local repos = Repos.list()
      if #repos > 1 then
        local here = vim.uv.fs_realpath(panel.adapter.ctx.toplevel) or panel.adapter.ctx.toplevel
        local ln = 1 + (help and 2 or 0) -- lines so far: root path (+ help, blank)
        comp:add_line('Repositories', 'DiffviewFilePanelTitle')
        ln = ln + 1
        for _, r in ipairs(repos) do
          local cur, n = r.path == here, r.changes
          if cur or n == nil or n > 0 or Settings.get('repos_show_clean') then
            local clean = n == 0
            row(comp, width, { { cur and '› ' or '  ', 'DiffviewFilePanelSelected' } }, r.name,
              cur and 'DiffviewFilePanelSelected' or clean and 'DiffviewFilePanelPath' or 'DiffviewFilePanelFileName',
              Repos.branch_label(r),
              { { n == nil and '·' or clean and '–' or tostring(n), clean and 'DiffviewFilePanelPath' or 'DiffviewFilePanelCounter' } })
            ln = ln + 1
            panel.neocode_repo_rows[ln] = r.path
          end
        end
        comp:add_line()
      end

      local function section(name, title, files)
        local c = panel.components[name]
        c.title.comp:add_text(title .. ' ', 'DiffviewFilePanelTitle')
        c.title.comp:add_text('(' .. #files .. ')', 'DiffviewFilePanelCounter')
        c.title.comp:ln()
        render_files(panel.listing_style, c.files.comp, width)
        c.margin.comp:add_line()
      end
      if #panel.files.conflicting > 0 then section('conflicting', 'Conflicts', panel.files.conflicting) end
      local others = #panel.files.conflicting > 0 or #panel.files.staged > 0
      if #panel.files.working > 0 or not others then section('working', 'Changes', panel.files.working) end
      if #panel.files.staged > 0 then section('staged', 'Staged changes', panel.files.staged) end

      if panel.rev_pretty_name or (panel.path_args and #panel.path_args > 0) then
        local extra = utils.vec_join({ panel.rev_pretty_name }, panel.path_args or {})
        panel.components.info.title.comp:add_line('Showing changes for:', 'DiffviewFilePanelTitle')
        comp = panel.components.info.entries.comp
        for _, arg in ipairs(extra) do
          local rel = pl:relative(arg, panel.adapter.ctx.toplevel)
          comp:add_line(pl:truncate(rel == '' and '.' or rel, width - 5), 'DiffviewFilePanelPath')
        end
      end
    end
  end

  -- everything below touches diffview's modules: applied by dv_load()
  dv_patch_ui = function()
  do
    local ok_c, c = pcall(require, 'diffview.config')
    local ok_h, h = pcall(require, 'diffview.hl')
    local ok_u, u = pcall(require, 'diffview.utils')
    if ok_c and ok_h and ok_u and u.path then
      package.loaded['diffview.scene.views.diff.render'] = dv_make_renderer(c, h, u)
    end
  end
  -- the rows are laid out for the panel's width: draw them again when it
  -- changes (dragging the divider, :vertical resize, a terminal resize), so
  -- names get more / less room and the counts + letter stay at the edge
  vim.api.nvim_create_autocmd({ 'WinResized', 'VimResized' }, {
    callback = function(args)
      local resized = {}
      for _, w in ipairs(args.event == 'WinResized' and (vim.v.event.windows or {}) or {}) do
        resized[w] = true
      end
      local ok_lib, lib = pcall(require, 'diffview.lib')
      for _, v in ipairs(ok_lib and lib.views or {}) do
        local p = v.panel
        if p and p.winid and vim.api.nvim_win_is_valid(p.winid)
          and (args.event == 'VimResized' or resized[p.winid]) then
          pcall(function() p:render(); p:redraw() end)
        end
      end
    end,
  })
  -- new repo numbers (branch, changes): the Repositories rows follow
  Settings.watch('repos_show_clean', function() vim.api.nvim_exec_autocmds('User', { pattern = 'NeoCodeRepos' }) end)
  vim.api.nvim_create_autocmd('User', {
    pattern = 'NeoCodeRepos',
    callback = function()
      local ok_lib, lib = pcall(require, 'diffview.lib')
      for _, v in ipairs(ok_lib and lib.views or {}) do
        local p = v.panel
        if v.files and v.files.working and p and p.winid and vim.api.nvim_win_is_valid(p.winid) then
          pcall(function() p:render(); p:redraw() end)
        end
      end
    end,
  })
  local ok_win, win_mod = pcall(require, 'diffview.scene.window')
  if ok_win and win_mod.Window and win_mod.Window.apply_file_winopts then
    local orig_afw = win_mod.Window.apply_file_winopts
    win_mod.Window.apply_file_winopts = function(self)
      orig_afw(self)
      if self:is_valid() then
        vim.wo[self.id].foldenable = false
        -- Scroll sync (see the WinScrolled block below): let the cursor sit
        -- past the end of a line, so landing on a short or empty line while
        -- scrolled right keeps the horizontal position. Window-local only;
        -- vim.wo would set the global value too.
        vim.api.nvim_set_option_value('virtualedit', 'all',
          { scope = 'local', win = self.id })
        -- Scroll sync: diff panes run with 'scrolloff' 0, or scrolling past
        -- a tall added/deleted block keeps throwing the view back into it
        -- (see no_scrolloff in the WinScrolled block).
        vim.api.nvim_set_option_value('scrolloff', 0, { scope = 'local', win = self.id })
        -- Divergence 4: re-point the DiffText entry per side -- a (old/
        -- index, left) removed characters red, b (new/worktree, right)
        -- added characters green. winhl arrives as the comma-joined string
        -- diffview just set; anything unexpected leaves it untouched.
        -- Divergence 5: the filler rows ('fillchars' diff:╲, set with the
        -- options at the top) are drawn with DiffDelete; point it at the
        -- muted hatch group on both sides.
        local sym = self.file and self.file.symbol
        local remap = {}
        if sym == 'a' then remap.DiffText = 'DevopsDiffDeleteChar'
        elseif sym == 'b' then remap.DiffText = 'DevopsDiffAddChar' end
        if sym == 'a' or sym == 'b' then remap.DiffDelete = 'DevopsDiffHatch' end
        local wh = vim.wo[self.id].winhl
        if next(remap) and type(wh) == 'string' then
          local parts = wh == '' and {} or vim.split(wh, ',')
          for i, p in ipairs(parts) do
            local from = p:match('^%s*(%w+)%s*:')
            if remap[from] then
              parts[i] = from .. ':' .. remap[from]
              remap[from] = nil
            end
          end
          if remap.DiffDelete then parts[#parts + 1] = 'DiffDelete:DevopsDiffHatch' end
          vim.wo[self.id].winhl = table.concat(parts, ',')
        end
      end
    end
  end

  -- Divergence 6: Layout:sync_scroll (layout.lua @ 4516612) reads the main
  -- (worktree) pane's cursor and then sets that raw line NUMBER on whichever
  -- pane has the most lines -- a different buffer when the index side is
  -- longer, so its cursor lands off by the net lines added/removed above.
  -- Redo it as a real motion in the main pane afterwards: cursorbind maps
  -- the line through the diff onto the other side.
  local ok_lay, lay_mod = pcall(require, 'diffview.scene.layout')
  if ok_lay and lay_mod.Layout and lay_mod.Layout.sync_scroll then
    local orig_sync = lay_mod.Layout.sync_scroll
    lay_mod.Layout.sync_scroll = function(self, ...)
      local main = self:get_main_win()
      local ok_c, cur = pcall(vim.api.nvim_win_get_cursor, main and main.id or -1)
      orig_sync(self, ...)
      if ok_c and vim.api.nvim_win_is_valid(main.id) then
        pcall(vim.api.nvim_win_call, main.id, function()
          vim.cmd('norm! ' .. cur[1] .. 'G')
          vim.api.nvim_win_set_cursor(main.id, cur)
        end)
      end
    end
  end

  -- Divergence 8: a file that is new (added, untracked) or deleted has only
  -- one side worth showing; diffview still splits it beside an empty pane.
  -- Give such entries diffview's own one-window layout (Diff1) holding the
  -- side that exists -- the new file, or the deleted file's last version --
  -- without diff mode / scroll binding. Its tab says which (red / green,
  -- "(deleted)", section 7).
  local ok_fe, fe_mod = pcall(require, 'diffview.scene.file_entry')
  local ok_d1, d1_mod = pcall(require, 'diffview.scene.layouts.diff_1')
  local ok_d2, d2_mod = pcall(require, 'diffview.scene.layouts.diff_2')
  if ok_fe and ok_d1 and ok_d2 and fe_mod.FileEntry and fe_mod.FileEntry.with_layout then
    local FE, Diff1, Diff2 = fe_mod.FileEntry, d1_mod.Diff1, d2_mod.Diff2
    local orig_wl = FE.with_layout
    FE.with_layout = function(layout_class, opt)
      local entry = orig_wl(layout_class, opt)
      local st = opt and opt.status
      if not (st == 'A' or st == '?' or st == 'D') then return entry end
      pcall(function() -- anything unexpected keeps diffview's split
        local lay = entry.layout
        if not (lay and lay:instanceof(Diff2)) then return end
        local file = st == 'D' and lay.a.file or lay.b.file
        file.nulled = false
        file.winopts = vim.tbl_extend('force', file.winopts or {}, {
          diff = false, scrollbind = false, cursorbind = false,
          foldmethod = 'manual', foldcolumn = '0', foldenable = false,
        })
        entry.layout = Diff1({ b = file })
      end)
      return entry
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
  end -- dv_patch_ui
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

-- Branch labels: a repo's folder in the tree shows its branch after the
-- name, muted, with the git branch icon -- "infra  main ↑2" (ahead /
-- behind its upstream). A setting
-- (File tree: branch next to repo folders).
local RepoBranches = require('nvim-tree.api').Decorator:extend()
function RepoBranches:new()
  self.enabled, self.highlight_range, self.icon_placement = true, 'none', 'after'
end
local repo_by_name -- basename -> { repo, ... }: a cheap filter before realpath
function RepoBranches:icons(node)
  if not Settings.get('tree_repo_branches') or node.type ~= 'directory' or not repo_by_name then return nil end
  local cands = repo_by_name[node.name]
  if not cands then return nil end
  local path = vim.uv.fs_realpath(node.absolute_path) or node.absolute_path
  for _, r in ipairs(cands) do
    if r.path == path then
      local label = Repos.branch_label(r)
      -- the git branch icon (U+E725), as in the status line
      if label ~= '' then return { { str = ' \u{e725} ' .. label, hl = { 'DevopsTreeBranch' } } } end
    end
  end
end
local function tree_branch_hl()
  local p = require('catppuccin.palettes').get_palette('frappe')
  vim.api.nvim_set_hl(0, 'DevopsTreeBranch', { fg = p.overlay0, italic = true })
end
tree_branch_hl()
vim.api.nvim_create_autocmd('ColorScheme', { callback = tree_branch_hl })

---Redraw the tree's rows (no rescan) when the labels change.
local tree_labels_drawn
local function tree_redraw_labels(force)
  local by, sig = {}, {}
  for _, r in ipairs(Repos.repos) do
    local n = vim.fs.basename(r.path)
    by[n] = by[n] or {}
    table.insert(by[n], r)
    sig[#sig + 1] = r.path .. '=' .. Repos.branch_label(r)
  end
  repo_by_name = by
  local s = table.concat(sig, '\n') .. tostring(Settings.get('tree_repo_branches'))
  if s == tree_labels_drawn and not force then return end
  tree_labels_drawn = s
  pcall(function()
    local ex = require('nvim-tree.core').get_explorer()
    if ex and ex.renderer then ex.renderer:draw() end
  end)
end
vim.api.nvim_create_autocmd('User', { pattern = 'NeoCodeRepos', callback = function() tree_redraw_labels() end })
Settings.watch('tree_repo_branches', function() tree_redraw_labels(true) end)

-- Preview files (VS Code's preview editor): a file opened from the tree is a
-- preview -- its tab in italics -- until you edit or save it (or double-
-- click it / its tab); the next file opened from the tree replaces a preview
-- that is still untouched. At most one preview at a time.
local Preview = {}
do
  ---The preview buffer, if any.
  function Preview.current()
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_valid(b) and vim.b[b].neocode_preview then return b end
    end
  end
  function Preview.pin(b)
    if b and vim.api.nvim_buf_is_valid(b) and vim.b[b].neocode_preview then
      vim.b[b].neocode_preview = nil
      vim.cmd.redrawtabline()
    end
  end
  -- edited or saved: it stays
  vim.api.nvim_create_autocmd({ 'BufModifiedSet', 'BufWritePost' }, {
    callback = function(args)
      if args.event == 'BufWritePost' or vim.bo[args.buf].modified then Preview.pin(args.buf) end
    end,
  })

  ---Open tree node `node` (a file): as a preview unless `pin`, the focus
  ---staying in the tree when `stay`. An untouched preview it replaces goes.
  function Preview.open_from_tree(node, pin, stay)
    local api = require('nvim-tree.api')
    local path = node.absolute_path
    local before = vim.fn.bufnr(path)
    -- a file already open for good stays that way
    local was_pinned = before ~= -1 and vim.bo[before].buflisted and not vim.b[before].neocode_preview
    local old = Preview.current()
    if stay then api.node.open.preview(node) else api.node.open.edit(node) end
    local b = vim.fn.bufnr(path)
    if b == -1 then return end
    if pin or was_pinned then
      vim.b[b].neocode_preview = nil
    else
      vim.b[b].neocode_preview = true
    end
    if old and old ~= b and vim.api.nvim_buf_is_valid(old) and vim.b[old].neocode_preview
      and not vim.bo[old].modified and vim.fn.bufwinid(old) == -1 then
      pcall(vim.api.nvim_buf_delete, old, {})
    end
    vim.cmd.redrawtabline()
  end
end

---A click's release on the text of the current window (not a drag of a
---window border, not a click somewhere else).
local function click_on_text()
  local m = vim.fn.getmousepos()
  return m.winid == vim.api.nvim_get_current_win() and m.line > 0
    and m.line == vim.fn.line('.') and m.wincol >= 1 and m.wincol <= vim.api.nvim_win_get_width(m.winid)
end

require('nvim-tree').setup({
  view = { width = 34, cursorline = true }, -- highlight the whole current row, not just the cursor
  sync_root_with_cwd = true,
  update_focused_file = { enable = true },
  -- builtin decorators, minus "Git" (its glyphs are replaced by GitBadges)
  renderer = {
    group_empty = true,
    decorators = { 'Open', 'Hidden', 'Modified', 'Bookmark', 'Diagnostics', 'Copied', 'Cut', GitBadges, RepoBranches },
  },
  git = { enable = true, ignore = false }, -- show git-ignored files too, just dimmed
  filters = { dotfiles = false },
  on_attach = function(bufnr)
    local api = require('nvim-tree.api')
    api.map.on_attach.default(bufnr) -- keep all the default nvim-tree keys
    local function opts(desc)
      return { desc = 'nvim-tree: ' .. desc, buffer = bufnr, noremap = true, silent = true, nowait = true }
    end
    -- files open as a preview (italic tab, replaced by the next one until
    -- edited / saved); folders expand / collapse
    local function open(pin, stay)
      return function()
        local node = api.tree.get_node_under_cursor()
        if not node then return end
        if node.type == 'file' or (node.type == 'link' and node.link_to and vim.fn.isdirectory(node.link_to) == 0) then
          Preview.open_from_tree(node, pin, stay)
        else
          api.node.open.edit(node) -- folder: expand / collapse
        end
      end
    end
    -- VS Code style: l opens/expands, h closes/collapses
    vim.keymap.set('n', 'l', open(false, false), opts('Open (preview)'))
    vim.keymap.set('n', '<CR>', open(false, false), opts('Open (preview)'))
    vim.keymap.set('n', 'o', open(false, false), opts('Open (preview)'))
    -- the mouse: a single click expands / collapses a folder or previews a
    -- file (focus stays in the tree); a double click opens a file for good
    vim.keymap.set('n', '<LeftRelease>', function()
      if click_on_text() then open(false, true)() end
    end, opts('Click: preview / expand'))
    vim.keymap.set('n', '<2-LeftMouse>', function()
      local node = api.tree.get_node_under_cursor()
      if node and node.type ~= 'directory' then open(true, false)() end
      -- a folder: the first click already toggled it
    end, opts('Double-click: open'))
    -- q does not close the tree (nvim-tree's default); <Space>b / Cmd+B do
    vim.keymap.set('n', 'q', '<Nop>', opts('Nothing (tree stays open)'))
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

-- A file written for the first time (:w name from an empty buffer, :saveas)
-- shows up in the tree right away: nvim-tree's file watcher can miss it, so
-- the tree reloads after the write. Files that already existed don't trigger
-- it -- nothing in the tree's listing changes for them.
do
  local new_file = {}
  vim.api.nvim_create_autocmd('BufWritePre', {
    callback = function(args)
      new_file[args.buf] = vim.fn.filereadable(vim.api.nvim_buf_get_name(args.buf)) == 0
    end,
  })
  vim.api.nvim_create_autocmd('BufWritePost', {
    callback = function(args)
      if not new_file[args.buf] then return end
      new_file[args.buf] = nil
      vim.schedule(function()
        local ok, api = pcall(require, 'nvim-tree.api')
        if ok and api.tree.is_visible() then pcall(api.tree.reload) end
      end)
    end,
  })
end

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
  -- the diff view's file lists select a row the same way (see CARETLESS below)
  vim.api.nvim_set_hl(0, 'DevopsListCursorLine', { bg = frappe.surface1 })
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
-- the same for the diff view's file lists: lists, not editors
local CARETLESS = { DiffviewFiles = true, DiffviewFileHistory = true }

-- Side panels are lists, not editors: no ~ below their last entry, and the
-- diff view's lists select a whole row like the tree (DevopsListCursorLine).
local PANELS = { NvimTree = true, DiffviewFiles = true, DiffviewFileHistory = true, devopsdiffhome = true }
local function panel_winopts(buf)
  if not (vim.api.nvim_buf_is_valid(buf) and PANELS[vim.bo[buf].filetype]) then return end
  for _, w in ipairs(vim.fn.win_findbuf(buf)) do
    vim.api.nvim_win_call(w, function() vim.opt_local.fillchars:append({ eob = ' ' }) end)
    if CARETLESS[vim.bo[buf].filetype] then
      vim.wo[w].cursorline = true
      vim.wo[w].signcolumn = 'yes' -- the same 2-column gutter as nvim-tree, so both lists line up
      local wh = vim.wo[w].winhighlight
      if not wh:find('CursorLine:', 1, true) then
        vim.wo[w].winhighlight = (wh == '' and '' or wh .. ',') .. 'CursorLine:DevopsListCursorLine'
      end
    end
  end
end
vim.api.nvim_create_autocmd({ 'FileType', 'BufWinEnter', 'WinEnter' }, {
  callback = function(args) panel_winopts(args.buf) end,
})
vim.api.nvim_create_autocmd({ 'WinEnter', 'BufEnter', 'ColorScheme' }, {
  callback = function()
    local buf = vim.api.nvim_get_current_buf()
    local is_tree = require('nvim-tree.api').tree.is_tree_buf(buf) or CARETLESS[vim.bo[buf].filetype]
    if is_tree then
      vim.api.nvim_set_hl(0, 'UICursor',
        { fg = frappe.surface1, bg = frappe.surface1, blend = 100 })
    else
      vim.api.nvim_set_hl(0, 'UICursor', {})
    end
  end,
})

---------------------------------------------------------------------------
-- Diffview: two tabs. The editor lives in its own tab page, a review in
-- another (diffview opens it); the top bar shows them as "Editor" and
-- "Changes"/"History" blocks. At most one view per repo -- <Space>gd/gf open
-- or focus it (replacing a view of the other kind) and, pressed inside it,
-- go back to the editor. Nothing that opens a file runs inside the review --
-- it would put that file into a diff pane and tear the review apart -- so
-- <Space>1..9, buffer-line clicks, + and the pickers first switch to the editor
-- tab and do their work there; the review stays open in its tab. Cmd+B
-- toggles the view's own file-list panel. Closing any piece of the view --
-- q, Cmd+W, :close -- closes the whole view, never a half-torn review (a
-- typed :q quits Neovim altogether, see "Typed :q quits Neovim").
---------------------------------------------------------------------------
---diffview's view registry -- nil until diffview was loaded (dv_load), so
---the bars and the scroll features don't pull it in at startup.
local function dv_lib()
  if not dv_loaded then return nil end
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

---The Diff tab before a review is open: an empty placeholder tab page made at
---startup (and again after a review closes), so the bar always shows Editor
---and Diff. Entering it loads diffview and opens the review in its place.
local function dv_is_home(tp)
  tp = tp or vim.api.nvim_get_current_tabpage()
  return vim.api.nvim_tabpage_is_valid(tp) and vim.t[tp].devops_diff_home == true
end

local function dv_home_tab()
  for _, tp in ipairs(vim.api.nvim_list_tabpages()) do
    if dv_is_home(tp) then return tp end
  end
end

---A tab page that holds a review or the Diff placeholder.
local function dv_is_diff_tab(tp)
  tp = tp or vim.api.nvim_get_current_tabpage()
  local lib = dv_lib()
  return dv_is_home(tp) or (lib and lib.tabpage_to_view(tp)) ~= nil
end

---The editor's tab page: the first one that isn't a Diff tab. If the user
---closed it, a fresh one is made (as the first tab).
local function dv_editor_tab()
  for _, tp in ipairs(vim.api.nvim_list_tabpages()) do
    if not dv_is_diff_tab(tp) then return tp end
  end
  local cur = vim.api.nvim_get_current_tabpage()
  vim.cmd('tabnew | tabmove 0')
  local tp = vim.api.nvim_get_current_tabpage()
  vim.api.nvim_set_current_tabpage(cur)
  return tp
end

---In the empty Diff placeholder: switch to the editor tab (the tree and the
---editor keys have nothing to act on there).
local function dv_to_editor_if_home()
  if dv_is_home() then vim.api.nvim_set_current_tabpage(dv_editor_tab()) end
end

---In the Diff tab (review or placeholder): switch to the editor tab.
---Returns true if it switched.
local function dv_to_editor()
  if not dv_is_diff_tab() then return false end
  vim.api.nvim_set_current_tabpage(dv_editor_tab())
  return true
end

local DV_HOME_TEXT = {
  '',
  '  Diff',
  '',
  '  The review of this folder\'s repositories opens here.',
  '  No git repository in this folder or the ones below it.',
}

---Make the Diff placeholder tab (last position) unless a review or one
---already exists. Focus stays where it was.
local function dv_make_home()
  if dv_home_tab() then return end
  local lib = dv_lib()
  for _, v in ipairs((lib and lib.views) or {}) do
    if v.tabpage and vim.api.nvim_tabpage_is_valid(v.tabpage) then return end
  end
  local cur = vim.api.nvim_get_current_tabpage()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].filetype = 'devopsdiffhome'
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, DV_HOME_TEXT)
  vim.bo[buf].modifiable = false
  vim.cmd('noautocmd $tab sbuffer ' .. buf)
  local tp = vim.api.nvim_get_current_tabpage()
  vim.t[tp].devops_diff_home = true
  local w = vim.api.nvim_get_current_win()
  for opt, val in pairs({ number = false, relativenumber = false, signcolumn = 'no',
    cursorline = false, list = false, foldcolumn = '0' }) do
    vim.api.nvim_set_option_value(opt, val, { scope = 'local', win = w })
  end
  vim.cmd('noautocmd tabnext ' .. vim.api.nvim_tabpage_get_number(cur))
end

---Close the placeholder (a review takes its place).
local function dv_close_home()
  local tp = dv_home_tab()
  if tp then pcall(vim.cmd, vim.api.nvim_tabpage_get_number(tp) .. 'tabclose') end
end

---Bring a working-diff view to the file `src` was taken from: select its
---entry (working changes first, then conflicts, then staged), focus the
---worktree pane and put the cursor on the same line, centred. A clean file
---leaves the view as diffview opened it. Works on a view that is still
---loading its file list: the first file_open_post (diffview opening its
---default file) is the cue to switch, the one for our entry to place.
---@param src { path: string, lnum: integer, col: integer }
local function dv_reveal(view, src)
  if not (src and view and view.files and view.emitter) then return end
  local target, done, switched

  local function pick()
    for _, list in ipairs({ view.files.working, view.files.conflicting, view.files.staged }) do
      for _, f in ipairs(list or {}) do
        if dv_real(f.absolute_path) == src.path then return f end
      end
    end
  end

  local function place()
    local main = view.cur_layout and view.cur_layout:get_main_win()
    if not (main and vim.api.nvim_win_is_valid(main.id)) then return end
    vim.api.nvim_set_current_win(main.id)
    local lnum = math.min(src.lnum, vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(main.id)))
    -- a real motion, so cursorbind maps the line onto the index pane
    vim.cmd('norm! ' .. lnum .. 'G')
    pcall(vim.api.nvim_win_set_cursor, main.id, { lnum, src.col })
    vim.cmd('norm! zz')
  end

  local listener
  local function finish()
    done = true
    vim.schedule(function() pcall(view.emitter.off, view.emitter, listener, 'file_open_post') end)
  end

  local function step(entry)
    if done then return end
    target = target or pick()
    if not target then return finish() end -- no changes in that file
    if entry == target then
      finish()
      return vim.schedule(function() pcall(place) end)
    end
    if not switched then
      switched = true
      view:set_file(target, true, true)
    end
  end

  listener = function(_, entry) pcall(step, entry) end
  view.emitter:on('file_open_post', listener)
  if view.files:len() > 0 then pcall(step, view.cur_entry) end -- already loaded
end

---The repo a view reviews (real path).
local function dv_view_root(v)
  return dv_real(v and v.adapter and v.adapter.ctx and v.adapter.ctx.toplevel)
end

---A working-changes review (not a file history).
local function dv_is_review(v)
  return v ~= nil and v.files ~= nil and v.files.working ~= nil
end

---The open view of `kind` for repo `root`, if any.
local function dv_find_view(root, kind)
  local lib = dv_lib()
  for _, v in ipairs((lib and lib.views) or {}) do
    if v.tabpage and vim.api.nvim_tabpage_is_valid(v.tabpage) and dv_view_root(v) == root
      and (not kind or dv_kind(v) == kind) then
      return v
    end
  end
end

---No file to take the repo from (home page, the tree, a folder of repos):
---the first repo with changes, else the first one.
local function dv_default_root()
  local list = Repos.list()
  for _, r in ipairs(list) do if (r.changes or 0) > 0 then return r.path end end
  return list[1] and list[1].path
end

---Open a view of `kind`, or focus / replace the one for this repo.
---Each repo has its own review (diffview reviews one repo); the bar shows
---them as one Diff tab (the last one used) and the Repositories section /
---Space g r switch between them.
---@param kind string panel filetype identifying the view kind
---@param cmd string diffview command to run when opening fresh
---@param root? string repo to review (a switch); default: the file's repo
local function dv_open(kind, cmd, root)
  dv_load()
  local lib = dv_lib()
  if not lib then return vim.cmd(cmd) end
  root = dv_real(root)
  -- from the Diff placeholder: work from the editor's file (its path, line,
  -- repo, and % for the history); the review then replaces the placeholder
  if dv_is_home() then vim.api.nvim_set_current_tabpage(dv_editor_tab()) end

  -- working diff opened from a file: land on that file's changes
  local src
  if kind == 'DiffviewFiles' and vim.bo.buftype == '' and vim.fn.expand('%') ~= '' then
    local pos = vim.api.nvim_win_get_cursor(0)
    src = { path = dv_real(vim.fn.expand('%:p')), lnum = pos[1], col = pos[2] }
    if root and not vim.startswith(src.path, root .. '/') then src = nil end
  end

  local function close(view)
    view:close()
    lib.dispose_view(view)
  end

  local cur = lib.get_current_view()
  if cur and not (root and dv_view_root(cur) ~= root) then
    if dv_kind(cur) == kind then return dv_to_editor() end -- pressed again: back to the editor
    close(cur)
  else
    root = root or dv_real(dv_repo_root()) or dv_real(dv_default_root())
    local v = root and dv_find_view(root)
    if v then
      if dv_kind(v) == kind then
        vim.api.nvim_set_current_tabpage(v.tabpage) -- focus, don't spawn
        return dv_reveal(v, src)
      end
      close(v) -- asked for the other kind: replace it
    end
  end
  lib.dispose_stray_views() -- drop views whose tabpage was closed by hand
  if root and kind == 'DiffviewFiles' then
    require('diffview').open({ '-C' .. root })
  else
    vim.cmd(cmd)
  end
  local view = lib.get_current_view()
  if view then
    -- the review takes the placeholder's place: diffview opened it right
    -- after the editor tab, so closing the placeholder leaves Editor | Diff
    dv_close_home()
    dv_reveal(view, src)
  end
end

---Show repo `root`'s review: its waiting review comes forward, or a new one
---opens. Focus lands in its file list.
local function dv_switch_repo(root)
  if not root then return end
  local waiting = dv_find_view(dv_real(root), 'DiffviewFiles')
  dv_open('DiffviewFiles', 'DiffviewOpen', root)
  local v = dv_find_view(dv_real(root), 'DiffviewFiles')
  if not (v and v.panel) then return end
  if waiting then return pcall(function() v.panel:focus() end) end
  -- a new review opens its first change after loading, and a layout change
  -- (one pane for a new file) moves the focus: back to the list after that
  local listener
  listener = function()
    vim.schedule(function()
      pcall(v.emitter.off, v.emitter, listener, 'file_open_post')
      pcall(function() v.panel:focus() end)
    end)
  end
  v.emitter:on('file_open_post', listener)
end

---Enter on a Repositories row: switch to that repo. Returns true if it was one.
function _G.NeoCodeRepoRowOpen()
  local view = dv_current()
  local rows = view and view.panel and view.panel.neocode_repo_rows
  local root = rows and rows[vim.fn.line('.')]
  if not root then return false end
  if root ~= dv_view_root(view) then dv_switch_repo(root) end
  return true
end

---]r / [r: the next / previous repo with changes, round the list.
function _G.NeoCodeRepoStep(dir)
  local here = dv_view_root(dv_current()) or dv_real(dv_repo_root())
  local list = vim.tbl_filter(function(r) return (r.changes or 0) > 0 or r.path == here end, Repos.list())
  if #list < 2 then return vim.notify('No other repo has changes', vim.log.levels.INFO) end
  local at = 0
  for i, r in ipairs(list) do if r.path == here then at = i end end
  dv_switch_repo(list[(at - 1 + dir) % #list + 1].path)
end

---Space g r: pick a repo of the workspace, review its changes.
local function repo_picker()
  local list = Repos.list()
  if #list == 0 then return vim.notify('No git repository in ' .. vim.fn.getcwd(), vim.log.levels.INFO) end
  local w = 0
  for _, r in ipairs(list) do w = math.max(w, vim.fn.strdisplaywidth(r.name)) end
  local lines, by_line = {}, {}
  for _, r in ipairs(list) do
    local n = r.changes == nil and '' or r.changes == 0 and 'no changes'
      or (r.changes .. (r.changes == 1 and ' change' or ' changes'))
    local line = r.name .. (' '):rep(w - vim.fn.strdisplaywidth(r.name) + 2)
      .. Repos.branch_label(r) .. (n ~= '' and ('  · ' .. n) or '')
    lines[#lines + 1] = line
    by_line[line] = r.path
  end
  require('fzf-lua').fzf_exec(lines, {
    prompt = 'Repo> ',
    actions = { ['default'] = function(sel) if sel[1] then dv_switch_repo(by_line[sel[1]]) end end },
  })
end

-- the Diff placeholder: made at startup and again when a review closes;
-- entering it opens the review (that's when diffview loads)
vim.api.nvim_create_autocmd('VimEnter', {
  callback = function()
    if #vim.api.nvim_list_uis() == 0 then return end -- headless / scripted runs
    pcall(dv_make_home)
  end,
})
vim.api.nvim_create_autocmd('User', {
  pattern = 'DiffviewViewClosed',
  callback = function() vim.schedule(function() pcall(dv_make_home) end) end,
})
-- however a review opens (keys, the Diff tab, a typed :DiffviewOpen), it
-- takes the placeholder's place
vim.api.nvim_create_autocmd('User', {
  pattern = 'DiffviewViewOpened',
  callback = function() vim.schedule(function() pcall(dv_close_home) end) end,
})
vim.api.nvim_create_autocmd('TabEnter', {
  callback = function()
    if dv_is_home() then
      vim.schedule(function()
        if dv_is_home() then dv_open('DiffviewFiles', 'DiffviewOpen') end
      end)
    end
  end,
})

---------------------------------------------------------------------------
-- The Diff tab's own tabs. Every change opened in the review becomes a tab
-- in the Diff tab's bar (VS Code's diff editors): "name", "name (staged)",
-- "name (conflict)", or "name @abc1234" in a file history. Like VS Code's
-- preview tab, a change opened in passing (Tab in the file list) replaces
-- the previous passing one, shown in italics; it stays once you go into the
-- diff (Enter, a click into a pane, <Space>gd from the file) or click its tab.
-- <Space>1..9 pick these tabs while you're in the review, × removes one (the
-- last one closes the review).
-- The review also stops putting files into the editor's tab list: diffview
-- opens the working-tree side as the real file buffer and lists it; files
-- you never opened in the editor are unlisted again right after.
---------------------------------------------------------------------------
local DvTabs = setmetatable({}, { __mode = 'k' }) -- [view] = { list = { {key,label,file,kept} } }
-- the review's empty state (no change open): a home page over the panes,
-- the file list stays active; set with the editor's home page (section 7)
local dv_home_show, dv_home_hide

---The repo a file entry belongs to (real path).
local function dv_entry_root(f)
  return dv_real(f.adapter and f.adapter.ctx and f.adapter.ctx.toplevel) or ''
end

local function dv_entry_key(f)
  if f.commit and f.commit.hash then return f.commit.hash .. ':' .. f.path end
  -- the repo is part of it: values.yaml in two repos are two tabs
  return dv_entry_root(f) .. '|' .. (f.kind or '') .. ':' .. f.path
end

local function dv_entry_label(f)
  local name = vim.fn.fnamemodify(f.path, ':t')
  if f.status == 'D' then name = name .. ' (deleted)' end
  if f.commit and f.commit.hash then return name .. ' @' .. f.commit.hash:sub(1, 7) end
  if f.kind == 'staged' then return name .. ' (staged)' end
  if f.kind == 'conflicting' then return name .. ' (conflict)' end
  return name
end

-- The reviews of all repos share one tab list -- a feature's changes across
-- repos line up side by side; a file history keeps its own.
local DvShared = { list = {} }
local DvHooked = setmetatable({}, { __mode = 'k' }) -- [view] = true once tracked

local function dv_tabs(view)
  if dv_is_review(view) then return DvShared end
  local t = DvTabs[view]
  if not t then t = { list = {} }; DvTabs[view] = t end
  return t
end

-- The review the Diff tab shows: the last one entered. The other repos'
-- reviews wait in their own (hidden) tab pages.
local dv_active
local function dv_shown_review()
  local lib = dv_lib()
  local first
  for _, v in ipairs((lib and lib.views) or {}) do
    if dv_is_review(v) and v.tabpage and vim.api.nvim_tabpage_is_valid(v.tabpage) then
      if v == dv_active then return v end
      first = first or v
    end
  end
  return first
end

-- files the user opened in the editor (a normal window in the editor tab)
vim.api.nvim_create_autocmd('BufEnter', {
  callback = function(args)
    local b = args.buf
    if vim.bo[b].buftype ~= '' or vim.api.nvim_buf_get_name(b) == '' then return end
    if vim.api.nvim_win_get_config(0).relative ~= '' or dv_is_diff_tab() then return end
    vim.b[b].devops_editor = true
    if not vim.bo[b].buflisted then vim.bo[b].buflisted = true end
  end,
})

local function dv_unlist_review_bufs(view)
  for _, w in ipairs((view.cur_layout and view.cur_layout.windows) or {}) do
    if vim.api.nvim_win_is_valid(w.id) then
      local b = vim.api.nvim_win_get_buf(w.id)
      if vim.bo[b].buftype == '' and not vim.b[b].devops_editor then vim.bo[b].buflisted = false end
    end
  end
  vim.cmd.redrawtabline()
end

local function dv_add_tab(view, f)
  if not (f and f.path) then return end
  local t, key = dv_tabs(view), dv_entry_key(f)
  for _, e in ipairs(t.list) do
    if e.key == key then e.file = f return end
  end
  local at = #t.list + 1
  for i, e in ipairs(t.list) do -- the passing (preview) tab makes room
    if not e.kept then table.remove(t.list, i) at = i break end
  end
  table.insert(t.list, at, { key = key, label = dv_entry_label(f), file = f, kept = false, root = dv_entry_root(f) })
end

---The tab of the change shown right now, kept: going into the diff means
---it isn't just passing by.
local function dv_keep_current(view)
  local t = dv_tabs(view)
  if not (t and view.cur_entry) then return end
  local key = dv_entry_key(view.cur_entry)
  for _, e in ipairs(t.list) do if e.key == key then e.kept = true end end
end

local function dv_focus_in_pane(view)
  local cur = vim.api.nvim_get_current_win()
  for _, w in ipairs((view.cur_layout and view.cur_layout.windows) or {}) do
    if w.id == cur then return true end
  end
  return false
end

local function dv_track(view)
  if not (view and view.emitter) or DvHooked[view] then return end
  DvHooked[view] = true
  if dv_is_review(view) then dv_active = view end
  if view.cur_entry then dv_add_tab(view, view.cur_entry) end
  view.emitter:on('file_open_post', function(_, f)
    if dv_home_hide then pcall(dv_home_hide, view) end -- a change is open again
    pcall(dv_add_tab, view, f)
    -- after the open finished: opened into the diff (Enter, <Space>gd from
    -- the file) keeps the tab, opened from the list (Tab) stays passing
    vim.schedule(function()
      if dv_focus_in_pane(view) then pcall(dv_keep_current, view) end
      pcall(dv_unlist_review_bufs, view)
    end)
  end)
end

vim.api.nvim_create_autocmd('User', {
  pattern = 'DiffviewViewOpened',
  callback = function()
    local lib = dv_lib()
    pcall(dv_track, lib and lib.get_current_view())
  end,
})

-- clicking / moving into a diff pane later keeps the shown change's tab too
vim.api.nvim_create_autocmd('WinEnter', {
  callback = function()
    local view = dv_current()
    if view and dv_focus_in_pane(view) then
      pcall(dv_keep_current, view)
      vim.cmd.redrawtabline()
    end
  end,
})

-- entering a repo's review makes it the one the Diff tab shows; the change
-- it shows gets its tab back if that was closed meanwhile
vim.api.nvim_create_autocmd('TabEnter', {
  callback = function()
    local view = dv_current()
    if not dv_is_review(view) then return end
    dv_active = view
    pcall(function() view:update_files() end) -- commits / staging made elsewhere
    if view.cur_entry and not view.nulled then pcall(dv_add_tab, view, view.cur_entry) end
    Repos.refresh_soon(100)
    vim.cmd.redrawtabline()
  end,
})

---Open tab `i` of the review in this tab page -- in a review, possibly a
---change of another repo: that repo's review comes forward first.
local function dv_tab_select(i)
  local view = dv_current()
  local t = view and dv_tabs(view)
  local e = t and t.list[i]
  if not e then return end
  e.kept = true
  if dv_is_review(view) and e.root and e.root ~= dv_view_root(view) then
    local other = dv_find_view(e.root, 'DiffviewFiles')
    if not other then
      table.remove(t.list, i)
      vim.cmd.redrawtabline()
      return vim.notify(e.label .. ': its repo is no longer open in the review', vim.log.levels.INFO)
    end
    vim.api.nvim_set_current_tabpage(other.tabpage)
    view = other
  end
  if dv_kind(view) == 'DiffviewFiles' then
    -- the file list is rebuilt on refresh: find the change by path and kind
    local hit
    for _, f in view.files:iter() do
      if dv_entry_key(f) == e.key then hit = f end
    end
    if not hit then
      table.remove(t.list, i)
      vim.cmd.redrawtabline()
      return vim.notify(e.label .. ' has no changes any more', vim.log.levels.INFO)
    end
    view:set_file(hit, true, true)
  else
    view:set_file(e.file, true)
  end
end

---Remove tab `i`; the one shown moves to a neighbour. After the last one the
---review stays open with nothing shown: empty panes under a home page, the
---file list still there to pick the next change from (q closes the review).
local function dv_tab_close(i)
  local view = dv_current()
  local t = view and dv_tabs(view)
  local e = t and t.list[i]
  if not e then return end
  local shown = view.cur_entry and dv_entry_key(view.cur_entry) == e.key
  table.remove(t.list, i)
  if #t.list == 0 then
    pcall(function()
      view.cur_layout:detach_files() -- diffview's own empty state (file_safeguard)
      view.cur_layout:open_null()
      view.nulled = true
    end)
    if dv_home_show then pcall(dv_home_show, view) end
    pcall(function() view.panel:focus() end) -- the list is what there is to use now
    return vim.cmd.redrawtabline()
  end
  if shown then dv_tab_select(math.min(i, #t.list)) end
  vim.cmd.redrawtabline()
end

---q / Cmd+W in the review: the Diff tab goes, every repo's review with it
---(a file history closes alone).
function _G.NeoCodeCloseReview()
  local view, lib = dv_current(), dv_lib()
  if not (view and lib) then return end
  if not dv_is_review(view) then return vim.cmd.DiffviewClose() end
  for _, v in ipairs(vim.list_slice(lib.views or {})) do
    if dv_is_review(v) then
      pcall(function() v:close() end)
      pcall(lib.dispose_view, v)
    end
  end
end

-- a closed review takes its repo's tabs along
vim.api.nvim_create_autocmd('User', {
  pattern = 'DiffviewViewClosed',
  callback = function()
    vim.schedule(function()
      local open = {}
      local lib = dv_lib()
      for _, v in ipairs((lib and lib.views) or {}) do
        if dv_is_review(v) and v.tabpage and vim.api.nvim_tabpage_is_valid(v.tabpage) then
          open[dv_view_root(v)] = true
        end
      end
      DvShared.list = vim.tbl_filter(function(e) return e.root and open[e.root] end, DvShared.list)
      vim.cmd.redrawtabline()
    end)
  end,
})

function _G.DevopsDiffTabClick(i) dv_tab_select(i) end
function _G.DevopsDiffTabClose(i) dv_tab_close(i) end

---Wrap an action that opens files so it runs in the editor tab: inside a
---diff view it first switches there.
local function in_editor(fn)
  return function(...)
    dv_to_editor()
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

---The two file windows (left, right) of the diff pair `win` belongs to, else
---nil. Real diff windows only, never the null buffer or panels; exactly two
---means a diff2 layout. Shared by the scroll sync and the scroll map.
local function dv_pair_of(win)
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
        if id == win then hit = true end
        pair[#pair + 1] = id
      end
    end
    if hit and #pair == 2 then return pair[1], pair[2] end
  end
end

---------------------------------------------------------------------------
-- Scroll sync for the side-by-side pair. Native scrollbind only propagates
-- from the FOCUSED window, so wheel-scrolling the unfocused pane leaves the
-- other one behind. WinScrolled re-syncs from whichever pane scrolled:
--  * vertical: diffview's net-zero <c-e><c-y> run inside the scrolled pane
--    lets scrollbind map its topline through the diff onto the partner;
--  * horizontal: zl/zh (not winrestview, whose leftcol gets pulled back to
--    the cursor) bring both panes to the scrolled pane's leftcol -- or, when
--    the scroll was vertical, to the partner's, since a vertical wheel can
--    shift the scrolled pane's leftcol as a side effect.
-- The <c-e><c-y> also cursorbinds the scrolled pane's cursor column onto the
-- focused pane, possibly off-screen; it is moved back into view, otherwise
-- the next redraw scrolls leftcol to it. 'virtualedit=all' on the diff
-- windows (apply_file_winopts above) covers the other half: without it, a
-- cursor landing on a short or empty line drags leftcol to that line's end.
-- Next to one-sided blocks (added/deleted lines, filler on the other side):
-- a scroll inside the filler moves only topfill, so the event's topfill
-- delta counts as vertical too; scrollbind's bookkeeping is re-anchored on
-- the focused pane after every re-sync; and the panes run with 'scrolloff'
-- 0. Without the last two, scrolling past a block taller than the window
-- throws the view back into it on every notch.
---------------------------------------------------------------------------
do
  local busy = false
  local PRIMITIVE =
    vim.api.nvim_replace_termcodes('<c-e><c-y>', true, true, true)
  local pair_of = dv_pair_of

  local function view(win)
    local v = vim.api.nvim_win_call(win, vim.fn.winsaveview)
    return v.topline, v.leftcol
  end

  ---'scrolloff' 0 in the diff panes. Right above a one-sided block, a pane
  ---shows a few real lines and then filler rows, so no cursor line there can
  ---have 'scrolloff' lines below it; nvim validates the panes during the
  ---re-sync and scrolls back into the block to satisfy 'scrolloff' -- past
  ---a block taller than the window, on every notch: "thrown back, can't
  ---scroll past it". Both panes need it (one is not enough, tested).
  local function no_scrolloff(w)
    if vim.api.nvim_win_is_valid(w) and vim.wo[w].diff then
      vim.api.nvim_set_option_value('scrolloff', 0, { scope = 'local', win = w })
    end
  end

  ---Re-anchor scrollbind's bookkeeping on the focused window. The re-sync
  ---runs a normal command inside the other pane, which leaves nvim's
  ---end-of-command check thinking the focused pane was just jumped to, and
  ---it re-syncs the other pane from it. Normally a no-op, but next to a
  ---one-sided block taller than the window the focused pane cannot show that
  ---much filler, and the re-sync drags the scrolled pane back every notch.
  ---Toggling 'scrollbind' only takes a snapshot.
  local function reanchor()
    local focus = vim.api.nvim_get_current_win()
    if vim.wo[focus].scrollbind then
      vim.wo[focus].scrollbind = false
      vim.wo[focus].scrollbind = true
    end
  end

  vim.api.nvim_create_autocmd('WinScrolled', {
    desc = 'keep a two-window diff pair scroll-aligned when either pane scrolls',
    callback = function(args)
      if busy then return end
      local win = tonumber(args.match)
      local a, b = pair_of(win)
      if not a then return end
      busy = true
      -- normally set by apply_file_winopts already; covers other diff pairs
      pcall(no_scrolloff, a)
      pcall(no_scrolloff, b)
      pcall(function()
        local other = (win == a) and b or a
        local ev = vim.v.event[tostring(win)]
        -- inside a filler block only topfill moves, topline stays put
        local vertical = ev and (ev.topline ~= 0 or ev.topfill ~= 0)
        -- Native scrollbind already follows the focused pane; only a scroll
        -- of the other one needs the re-sync. Toplines are no measure of
        -- alignment (they differ by design next to one-sided blocks), so the
        -- event's own deltas decide.
        local resync = vertical and win ~= vim.api.nvim_get_current_win()
        local _, left = view(win)
        local _, oleft = view(other)
        if not resync and left == oleft then return end
        if vertical then left = oleft end
        if resync then
          vim.api.nvim_win_call(win, function() vim.cmd('norm! ' .. PRIMITIVE) end)
          for _, w in ipairs({ win, other }) do
            vim.api.nvim_win_call(w, function()
              local vc = vim.fn.virtcol('.') - 1
              local tw = vim.api.nvim_win_get_width(w)
                - vim.fn.getwininfo(w)[1].textoff
              if vc < left or vc >= left + tw then
                vim.cmd('norm! ' .. (left + 1) .. '|')
              end
            end)
          end
        end
        for _, w in ipairs({ win, other }) do
          local _, l = view(w)
          if l ~= left then
            vim.api.nvim_win_call(w, function()
              vim.cmd('norm! ' .. math.abs(left - l) .. (left > l and 'zl' or 'zh'))
            end)
          end
        end
        if resync then reanchor() end
      end)
      busy = false
    end,
  })
end

---------------------------------------------------------------------------
-- Scroll map, VS Code's overview ruler: a one-column strip on a window's
-- right edge showing every change in the whole file -- red left half for
-- removed lines, green right half for added ones, both for changed lines --
-- with a lighter thumb over the part on screen. Two sources:
--  * diff pair (diffview): on the right pane. Positions are aligned rows
--    (real lines plus filler rows), the space both panes scroll in, read
--    through nvim's own diff oracles (diff_filler / diff_hlID), so the map
--    agrees with what the panes draw, whatever 'diffopt' says. Rescanned on
--    DiffUpdated and diffview layout events; no map over MAX_LINES.
--  * plain file window: gitsigns' hunks against the index, refreshed on
--    GitSignsUpdate. A deleted block marks the line it was removed below.
--    Diff-mode windows, floats and special buffers (tree, panels, help,
--    terminals) get none.
-- A file that fits the window maps 1:1, marks beside their lines and no
-- thumb; longer files scale down, several rows share a cell and any change
-- in it marks the cell, so a one-line hunk in 10k lines still shows. The
-- thumb spans the lines actually on screen (w0..w$), so folds and wrapped
-- lines don't skew it. Scrolling and resizing only repaint. A strip with
-- nothing to show is hidden. It covers the window's last text column (a
-- window cannot reserve a margin); mouse=false lets clicks and the wheel
-- reach the window below.
---------------------------------------------------------------------------
do
  local NS = vim.api.nvim_create_namespace('devops-diff-scrollmap')
  local MAX_LINES = 50000
  -- [window] = { float, buf, total, del, add, gaps (diff pairs only) }
  local maps = {}
  local inert = false
  local pending = false

  local function hl_apply()
    local pal = require('catppuccin.palettes').get_palette('frappe')
    local thumb = pal.surface0
    local set = vim.api.nvim_set_hl
    set(0, 'DevopsMapBase', { bg = pal.base })
    set(0, 'DevopsMapThumb', { bg = thumb })
    set(0, 'DevopsMapDel', { fg = pal.red, bg = pal.base })
    set(0, 'DevopsMapDelThumb', { fg = pal.red, bg = thumb })
    set(0, 'DevopsMapAdd', { fg = pal.green, bg = pal.base })
    set(0, 'DevopsMapAddThumb', { fg = pal.green, bg = thumb })
    set(0, 'DevopsMapBoth', { fg = pal.red, bg = pal.green })
  end
  hl_apply()
  vim.api.nvim_create_autocmd('ColorScheme', { callback = hl_apply })

  ---Aligned-row picture of the pair, from the right pane: filler rows there
  ---are lines only the left side has (removed), DiffAdd lines were added,
  ---any other diff highlight is a changed line.
  local function scan(pane)
    local n = vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(pane))
    if n > MAX_LINES then return nil end
    return vim.api.nvim_win_call(pane, function()
      local add_id = vim.fn.hlID('DiffAdd')
      local del, add, gaps, row = {}, {}, {}, 0
      for l = 1, n + 1 do
        local f = vim.fn.diff_filler(l)
        if f > 0 then
          gaps[#gaps + 1] = { l, f }
          for r = row, row + f - 1 do del[r] = true end
          row = row + f
        end
        if l <= n then
          local id = vim.fn.diff_hlID(l, 1)
          if id == add_id then
            add[row] = true
          elseif id ~= 0 then
            del[row], add[row] = true, true
          end
          row = row + 1
        end
      end
      return { del = del, add = add, gaps = gaps, total = row }
    end)
  end

  ---Plain file window: gitsigns' hunks as removed/added rows (0-based).
  local function git_scan(win)
    local buf = vim.api.nvim_win_get_buf(win)
    local del, add = {}, {}
    local ok, hunks = pcall(function() return require('gitsigns').get_hunks(buf) end)
    for _, h in ipairs(ok and hunks or {}) do
      local s, c = h.added.start, h.added.count
      if h.type == 'delete' then
        del[math.max(s, 1) - 1] = true
      else
        for r = s - 1, s + c - 2 do
          if h.type == 'add' then add[r] = true else del[r], add[r] = true, true end
        end
      end
    end
    return { del = del, add = add, total = vim.api.nvim_buf_line_count(buf) }
  end

  ---A window that gets the git map: a real file in a normal window.
  local function plain(win)
    if vim.api.nvim_win_get_config(win).relative ~= '' or vim.wo[win].diff then
      return false
    end
    local buf = vim.api.nvim_win_get_buf(win)
    return vim.bo[buf].buftype == '' and vim.api.nvim_buf_get_name(buf) ~= ''
  end

  local function close(pane)
    local m = maps[pane]
    maps[pane] = nil
    if m and vim.api.nvim_win_is_valid(m.float) then
      pcall(vim.api.nvim_win_close, m.float, true)
    end
  end

  ---First aligned row on screen: rows above topline, minus the filler rows
  ---above it that are scrolled into view (topfill).
  local function first_row(pane, m)
    local v = vim.api.nvim_win_call(pane, vim.fn.winsaveview)
    local row = v.topline - 1
    for _, g in ipairs(m.gaps) do
      if g[1] > v.topline then break end
      row = row + g[2]
    end
    return row - (v.topfill or 0)
  end

  ---First and last row on screen, 0-based in the map's row space.
  local function visible(pane, m, H)
    if m.gaps then
      local first = math.max(first_row(pane, m), 0)
      return first, first + H - 1
    end
    local w = vim.api.nvim_win_call(pane, function()
      return { vim.fn.line('w0'), vim.fn.line('w$') }
    end)
    return w[1] - 1, w[2] - 1
  end

  local function render(pane)
    local m = maps[pane]
    if not m then return end
    if not vim.api.nvim_win_is_valid(pane) then return close(pane) end
    -- text rows only: nvim_win_get_height counts diffview's winbar too, and
    -- a relative='win' float already starts below it
    local info = vim.fn.getwininfo(pane)[1]
    local H, W = info.height, info.width
    if H < 1 or W < 3 then return close(pane) end
    if not m.gaps then -- plain window: the line count moves as you type
      m.total = vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(pane))
    end
    local denom = math.max(m.total, H)
    local function cell(r) return math.floor(r * H / denom) end
    local cdel, cadd = {}, {}
    for r in pairs(m.del) do cdel[cell(r)] = true end
    for r in pairs(m.add) do cadd[cell(r)] = true end
    local t0, t1 = -1, -2
    local first, last = visible(pane, m, H)
    if first > 0 or last < m.total - 1 then
      t0 = cell(first)
      t1 = math.max(cell(math.min(last, denom - 1)), t0)
    end

    local cfg = {
      relative = 'win', win = pane, row = 0, col = W - 1, width = 1, height = H,
      focusable = false, mouse = false, zindex = 20, style = 'minimal',
      hide = t0 < 0 and next(cdel) == nil and next(cadd) == nil,
    }
    if not (m.float and vim.api.nvim_win_is_valid(m.float)) then
      m.buf = vim.api.nvim_create_buf(false, true)
      vim.bo[m.buf].bufhidden = 'wipe'
      cfg.noautocmd = true
      m.float = vim.api.nvim_open_win(m.buf, false, cfg)
      vim.api.nvim_set_option_value('winhl', 'Normal:DevopsMapBase',
        { scope = 'local', win = m.float })
    else
      vim.api.nvim_win_set_config(m.float, cfg)
    end
    if cfg.hide then return end

    local lines, hls = {}, {}
    for c = 0, H - 1 do
      local thumb = c >= t0 and c <= t1
      local ch, hl = ' ', thumb and 'DevopsMapThumb' or nil
      if cdel[c] and cadd[c] then
        ch, hl = '▌', 'DevopsMapBoth'
      elseif cdel[c] then
        ch, hl = '▌', thumb and 'DevopsMapDelThumb' or 'DevopsMapDel'
      elseif cadd[c] then
        ch, hl = '▐', thumb and 'DevopsMapAddThumb' or 'DevopsMapAdd'
      end
      lines[c + 1], hls[c + 1] = ch, hl
    end
    vim.bo[m.buf].modifiable = true
    vim.api.nvim_buf_set_lines(m.buf, 0, -1, false, lines)
    vim.bo[m.buf].modifiable = false
    vim.api.nvim_buf_clear_namespace(m.buf, NS, 0, -1)
    for i, hl in pairs(hls) do
      vim.api.nvim_buf_set_extmark(m.buf, NS, i - 1, 0,
        { end_col = #lines[i], hl_group = hl })
    end
  end

  ---Rescan every window in the current tabpage: a diff pair's right pane
  ---gets the diff map, a plain file window the git map; drop the rest.
  local function refresh()
    local tab = vim.api.nvim_get_current_tabpage()
    local seen = {}
    local function put(w, data)
      seen[w] = true
      if not data then return close(w) end
      local m = maps[w] or {}
      m.del, m.add, m.gaps, m.total = data.del, data.add, data.gaps, data.total
      maps[w] = m
      render(w)
    end
    for _, w in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
      local _, b = dv_pair_of(w)
      if b then
        if not seen[b] then put(b, scan(b)) end
      elseif plain(w) then
        put(w, git_scan(w))
      end
    end
    for pane in pairs(maps) do
      if not vim.api.nvim_win_is_valid(pane)
        or (vim.api.nvim_win_get_tabpage(pane) == tab and not seen[pane]) then
        close(pane)
      end
    end
  end

  local function guard(fn)
    if inert then return end
    if not pcall(fn) then
      inert = true -- unexpected: no map for the rest of the session
      for pane in pairs(maps) do pcall(close, pane) end
    end
  end

  local function refresh_soon()
    if pending or inert then return end
    pending = true
    vim.schedule(function()
      pending = false
      guard(refresh)
    end)
  end

  local function repaint()
    guard(function()
      for pane in pairs(maps) do render(pane) end
    end)
  end

  vim.api.nvim_create_autocmd({ 'DiffUpdated', 'BufWinEnter', 'WinNew', 'TabEnter',
    'VimEnter', 'OptionSet' }, {
    callback = function(args)
      -- OptionSet: only 'diff' moves a window between the two kinds of map
      if args.event == 'OptionSet' and args.match ~= 'diff' then return end
      refresh_soon()
    end,
  })
  vim.api.nvim_create_autocmd('User', {
    pattern = { 'DiffviewViewPostLayout', 'DiffviewDiffBufWinEnter', 'DiffviewViewEnter',
      'GitSignsUpdate' },
    callback = refresh_soon,
  })
  vim.api.nvim_create_autocmd({ 'WinScrolled', 'WinResized' }, { callback = repaint })
  vim.api.nvim_create_autocmd('WinClosed', {
    callback = function(args)
      local w = tonumber(args.match)
      if w and maps[w] then
        vim.schedule(function() guard(function() close(w) end) end)
      end
    end,
  })
end

---------------------------------------------------------------------------
-- 7. Buffer line: numbered buffers at the top, matching <Space>1..9, styled
--    after herdr's tab bar: flat blocks on a dark bar, the current one filled
--    blue, a + for a new buffer, a thin blue rule along the bottom (a coloured
--    underline across every cell). While the tree or a panel has focus, the
--    buffer last shown in an editor window stays marked. Each tab has a close
--    button: × (● while it has unsaved changes -- clicking it then explains
--    instead of closing). Tabs that don't fit scroll around the current one
--    (‹ ›). On the right, blocks for the tab pages -- Editor and Diff -- with
--    a × on Diff while a review is open. In the Diff tab the file tabs are
--    hidden: they belong to the editor.
---------------------------------------------------------------------------
local function listed_bufs()
  return vim.tbl_map(function(b) return b.bufnr end, vim.fn.getbufinfo({ buflisted = 1 }))
end

-- Two accents: blue in the editor, yellow in the Diff tab -- the colour of
-- the tree's modified "M" badge (TreeGitModified), so "changes" read the same
-- everywhere. The Diff tab's groups carry a "Diff" suffix.
local function bar_hl_apply()
  local p = require('catppuccin.palettes').get_palette('frappe')
  ---`a` blended into `b` at `t` (0..1), both '#rrggbb'
  local function mix(a, b, t)
    local out = '#'
    for i = 2, 6, 2 do
      local x, y = tonumber(a:sub(i, i + 1), 16), tonumber(b:sub(i, i + 1), 16)
      out = out .. ('%02x'):format(math.floor(x * t + y * (1 - t) + 0.5))
    end
    return out
  end
  for suffix, accent in pairs({ [''] = p.blue, Diff = p.yellow }) do
    local function set(name, spec) vim.api.nvim_set_hl(0, name .. suffix, spec) end
    -- the rule under the bar, drawn in the spacer row below it (see below)
    set('DevopsRule', { fg = accent })
    set('DevopsTabFill', { bg = p.crust, fg = p.overlay1 })
    set('DevopsTab', { bg = p.mantle, fg = p.overlay1 })
    set('DevopsTabMod', { bg = p.mantle, fg = p.peach })
    set('DevopsTabSel', { bg = accent, fg = p.crust, bold = true })
    -- a change opened in passing in the review (VS Code's preview tab)
    set('DevopsTabPreview', { bg = p.mantle, fg = p.overlay1, italic = true })
    set('DevopsTabSelPreview', { bg = accent, fg = p.crust, bold = true, italic = true })
    set('DevopsTabMore', { bg = p.crust, fg = accent })
    -- review tabs of new (green), deleted (red) and modified (yellow, the
    -- M badge) files: the colour as the background -- full when shown, a dim
    -- tint otherwise
    for kind, c in pairs({ Add = p.green, Del = p.red, Chg = p.yellow }) do
      local tint = mix(c, p.mantle, 0.3)
      set('DevopsTab' .. kind, { bg = tint, fg = p.text })
      set('DevopsTabPreview' .. kind, { bg = tint, fg = p.text, italic = true })
      set('DevopsTabSel' .. kind, { bg = c, fg = p.crust, bold = true })
      set('DevopsTabSelPreview' .. kind, { bg = c, fg = p.crust, bold = true, italic = true })
    end
  end
  -- the Diff / History block seen from the editor: its label in the diff accent
  vim.api.nvim_set_hl(0, 'DevopsTabDiffLabel', { bg = p.mantle, fg = p.yellow })
end
bar_hl_apply()
vim.api.nvim_create_autocmd('ColorScheme', { callback = bar_hl_apply })

-- the buffer the bar marks as current: the focused one, or while focus is in
-- the tree / a panel / a float, the last one shown in an editor window
local last_buf
vim.api.nvim_create_autocmd('BufEnter', {
  callback = function(args)
    if vim.bo[args.buf].buflisted then last_buf = args.buf end
  end,
})

local TAB_MIN = 8 -- cells; short names still get a clickable block
-- where the bar's tabs are scrolled to: first tab shown, the furthest it can
-- go, the current tab last seen (editor and Diff tab apart)
local bar_scroll = { editor = {}, diff = {} }

function _G.BufTabline()
  local cur = vim.api.nvim_get_current_buf()
  if not vim.bo[cur].buflisted then cur = last_buf end
  local in_diff = dv_is_diff_tab()
  local tabs, sel = {}, 1
  ---One tab: `id` goes to the click / close handlers (a buffer number in
  ---the editor, a position in the review); `preview` draws it in italics.
  ---`tone` 'Add' / 'Del' / 'Chg' colours a review tab of a new / deleted /
  ---modified file.
  local function add_tab(i, label, is_cur, id, click, close, mod, preview, tone)
    local text = (i <= 9 and (i .. ' ') or '') .. label
    local w = vim.fn.strdisplaywidth(text) + 2 -- 2: ' ×' / ' ●'
    local pad = math.max(TAB_MIN - w, 2)
    local l, r = math.floor(pad / 2), pad - math.floor(pad / 2)
    local hl = (is_cur and 'DevopsTabSel' or 'DevopsTab') .. (preview and 'Preview' or '') .. (tone or '')
    local btn = mod and ((is_cur and '' or '%#DevopsTabMod#') .. '●%#' .. hl .. '#') or '×'
    tabs[#tabs + 1] = {
      w = w + pad,
      s = '%#' .. hl .. '#%' .. id .. '@v:lua.' .. click .. '@' .. (' '):rep(l)
        .. text:gsub('%%', '%%%%') .. ' %X%' .. id .. '@v:lua.' .. close .. '@' .. btn
        .. '%X' .. (' '):rep(r),
    }
    if is_cur then sel = #tabs end
  end
  if in_diff then
    -- the review's own tabs: the changes opened in it
    local view = dv_current()
    local list = view and dv_tabs(view).list or {}
    local shown = view and not view.nulled and view.cur_entry and dv_entry_key(view.cur_entry)
    -- the same name from two repos: each tab names its repo ("values.yaml · infra")
    local roots_of = {}
    for _, e in ipairs(list) do
      roots_of[e.label] = roots_of[e.label] or {}
      roots_of[e.label][e.root or ''] = true
    end
    for i, e in ipairs(list) do
      local st = e.file and e.file.status
      local tone = (st == 'A' or st == '?') and 'Add' or st == 'D' and 'Del'
        or (st == 'M' or st == 'R' or st == 'C' or st == 'T') and 'Chg' or nil
      local label = e.label
      if e.root and vim.tbl_count(roots_of[e.label]) > 1 then
        local r = Repos.find(e.root)
        label = label .. ' · ' .. (r and r.name or vim.fs.basename(e.root))
      end
      add_tab(i, label, e.key == shown, i, 'DevopsDiffTabClick', 'DevopsDiffTabClose', false, not e.kept, tone)
    end
  else
    for i, b in ipairs(listed_bufs()) do
      local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(b), ':t')
      if name == '' then name = '[No Name]' end
      add_tab(i, name, b == cur, b, 'BufTablineClick', 'BufTablineClose', vim.bo[b].modified,
        vim.b[b].neocode_preview == true) -- a preview file: italics
    end
  end

  -- tab pages on the right, named by what they hold, only while there is more
  -- than one: "Editor" and "Diff" (the review, or its placeholder before the
  -- first open), "History" while the review shows a file's history
  local pages, pages_w = '', 0
  local tps = vim.api.nvim_list_tabpages()
  if #tps > 1 then
    local lib, curtp, editors = dv_lib(), vim.api.nvim_get_current_tabpage(), 0
    -- one Diff block for all repos' reviews: the one shown (last used), or
    -- the current one while in a review; the others wait in hidden tab pages
    local shown = dv_shown_review()
    for t, tp in ipairs(tps) do
      local view = lib and lib.tabpage_to_view(tp)
      local label
      if view and dv_is_review(view) and view ~= shown then
        goto next_page
      elseif view then
        label = dv_kind(view) == 'DiffviewFileHistory' and 'History' or 'Diff'
      elseif dv_is_home(tp) then
        label = 'Diff'
      else
        editors = editors + 1
        label = editors == 1 and 'Editor' or ('Editor ' .. editors)
      end
      local hl = tp == curtp and 'DevopsTabSel'
        or ((view or dv_is_home(tp)) and not in_diff and 'DevopsTabDiffLabel' or 'DevopsTab')
      pages = pages .. '%#DevopsTabFill# %#' .. hl .. '#%' .. t .. 'T  ' .. label .. '  %T'
      pages_w = pages_w + vim.api.nvim_strwidth(label) + 5
      ::next_page::
    end
  end

  -- Tabs that don't fit scroll: the mouse wheel over the bar or a click on
  -- ‹ › moves them a tab at a time; switching to a tab out of view brings
  -- it in. The editor and the Diff tab keep their own position.
  local avail = vim.o.columns - 3 - pages_w -- 3 = ' + '
  local st = bar_scroll[in_diff and 'diff' or 'editor']
  local total = -1
  for _, t in ipairs(tabs) do total = total + 1 + t.w end
  local lo, hi = 1, #tabs
  if total > avail then
    local room = avail - 4 -- 4: the ‹ › markers
    local function last_from(first) -- last tab that fits when `first` leads
      local used, last = 0, first
      for j = first, #tabs do
        used = used + tabs[j].w + (j > first and 1 or 0)
        if used > room then break end
        last = j
      end
      return last
    end
    local function first_for(last) -- first tab when `last` ends the bar
      local used, first = 0, last
      for j = last, 1, -1 do
        used = used + tabs[j].w + (j < last and 1 or 0)
        if used > room then break end
        first = j
      end
      return first
    end
    local max_first = first_for(#tabs)
    local first = st.first or 1
    if sel ~= st.sel then -- another tab became current: into view if it isn't
      if sel < first then first = sel
      elseif sel > last_from(first) then first = first_for(sel) end
      st.sel = sel
    end
    first = math.max(1, math.min(first, max_first))
    st.first, st.max = first, max_first
    lo, hi = first, last_from(first)
  else
    st.first, st.max, st.sel = 1, 1, sel
  end

  local parts = {}
  for j = lo, hi do parts[#parts + 1] = tabs[j].s end
  local s = (lo > 1 and '%#DevopsTabMore#%1@v:lua.DevopsTabScrollClick@ ‹%X' or '')
    .. table.concat(parts, '%#DevopsTabFill# ')
    .. (hi < #tabs and '%#DevopsTabMore#%2@v:lua.DevopsTabScrollClick@› %X' or '')
    .. (in_diff and '%#DevopsTabFill#' or '%#DevopsTabFill# %0@v:lua.BufTablineNew@+%X %#DevopsTabFill#')
    .. '%=' .. pages
  -- in the Diff tab the whole bar takes the diff accent
  if in_diff then s = s:gsub('%%#(DevopsTab%a*)#', '%%#%1Diff#') end
  return s
end

vim.o.showtabline = 2
vim.o.tabline = '%!v:lua.BufTabline()'

---Scroll the bar's tabs by `delta` (negative: towards the first).
function _G.DevopsTabScroll(delta)
  local st = bar_scroll[dv_is_diff_tab() and 'diff' or 'editor']
  st.first = math.max(1, math.min((st.first or 1) + delta, st.max or 1))
  vim.cmd.redrawtabline()
end
-- a click on ‹ (1) or › (2)
function _G.DevopsTabScrollClick(id) DevopsTabScroll(id == 1 and -1 or 1) end

-- the mouse wheel over the bar scrolls its tabs; anywhere else it scrolls
-- as always
for key, delta in pairs({ ScrollWheelUp = -1, ScrollWheelLeft = -1, ScrollWheelDown = 1, ScrollWheelRight = 1 }) do
  vim.keymap.set({ 'n', 'i', 'v' }, '<' .. key .. '>', function()
    if vim.fn.getmousepos().screenrow == 1 then
      vim.schedule(function() DevopsTabScroll(delta) end)
      return ''
    end
    return '<' .. key .. '>'
  end, { expr = true, desc = 'Scroll (the tab bar when over it)' })
end

-- The rule under the bar, and room to breathe: every window starts with a
-- winbar row whose top edge carries a thin line (▔, the upper eighth of a
-- cell) in the accent -- blue in the editor, yellow in the Diff tab -- so the
-- line sits just below the bar's background and the rest of the row is
-- space before the first line of text (a terminal can only add space in
-- whole rows). Floating windows don't get it; diffview's own winbar labels
-- are off for the same reason (setup above). Where windows sit side by side
-- the divider │ crosses this row.
function _G.DevopsSpacer()
  local w = vim.g.statusline_winid or vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(w) then return '' end
  local diff = dv_is_diff_tab(vim.api.nvim_win_get_tabpage(w))
  return '%#DevopsRule' .. (diff and 'Diff' or '') .. '#'
    .. ('\u{2594}'):rep(vim.api.nvim_win_get_width(w)) -- ▔ upper one-eighth block
end
vim.o.winbar = '%!v:lua.DevopsSpacer()'
local function spacer_hl_apply()
  vim.api.nvim_set_hl(0, 'WinBar', {})
  vim.api.nvim_set_hl(0, 'WinBarNC', {})
end
spacer_hl_apply()
vim.api.nvim_create_autocmd('ColorScheme', { callback = spacer_hl_apply })

-- First normal editing window (not the file tree or a floating window).
local function main_win()
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local b = vim.api.nvim_win_get_buf(w)
    if vim.bo[b].buftype == '' and vim.api.nvim_win_get_config(w).relative == '' then return w end
  end
end

---Show buffer `b` in the editor window -- from inside a review, in the
---editor tab (the review stays open in its own).
local function show_buf(b)
  if not (b and vim.api.nvim_buf_is_valid(b)) then return end
  if vim.fn.mode() == 'i' then vim.cmd.stopinsert() end
  dv_to_editor()
  local w = main_win()
  if w then vim.api.nvim_set_current_win(w) end
  vim.cmd.buffer(b)
end

-- <Space>1..9: the editor's file tabs, or inside the review its own tabs
local function goto_buf(i)
  if dv_current() then return dv_tab_select(i) end
  show_buf(listed_bufs()[i])
end

-- a click on a buffer-line tab
function _G.BufTablineClick(bufnr, clicks)
  show_buf(bufnr)
  if clicks == 2 then Preview.pin(bufnr) end -- double-click: keep the preview
end

---------------------------------------------------------------------------
-- 7a. Home page: what the editor shows when no file is open -- after the last
--     tab is closed, or at startup without a file -- and what the Diff tab
--     shows when no change is open. The name in block letters, Neovim
--     version, plugins and startup time, the project and branch, and the
--     keys to get going; centred, redrawn on resize. Not an editor: no
--     numbers, no caret, no ~, not editable. The file tree (and the diff
--     view's file list) stay where they are and work as usual; opening a
--     file replaces the page.
---------------------------------------------------------------------------
local HOME_NS = vim.api.nvim_create_namespace('devops-home')

-- "NEOCODE" in the ANSI Shadow figlet style, letter by letter
local HOME_LETTERS = {
  n = { '███╗   ██╗', '████╗  ██║', '██╔██╗ ██║', '██║╚██╗██║', '██║ ╚████║', '╚═╝  ╚═══╝' },
  e = { '███████╗', '██╔════╝', '█████╗  ', '██╔══╝  ', '███████╗', '╚══════╝' },
  o = { ' ██████╗ ', '██╔═══██╗', '██║   ██║', '██║   ██║', '╚██████╔╝', ' ╚═════╝ ' },
  c = { ' ██████╗', '██╔════╝', '██║     ', '██║     ', '╚██████╗', ' ╚═════╝' },
  d = { '██████╗ ', '██╔══██╗', '██║  ██║', '██║  ██║', '██████╔╝', '╚═════╝ ' },
}
local HOME_TITLE = {}
for row = 1, 6 do
  local line = ''
  for _, ch in ipairs({ 'n', 'e', 'o', 'c', 'o', 'd', 'e' }) do line = line .. HOME_LETTERS[ch][row] end
  HOME_TITLE[row] = line
end

local function home_hl_apply()
  local p = require('catppuccin.palettes').get_palette('frappe')
  local set = function(n, s) vim.api.nvim_set_hl(0, n, s) end
  set('DevopsHomeTitle', { fg = p.blue, bold = true })
  set('DevopsHomeTitleDiff', { fg = p.yellow, bold = true })
  set('DevopsHomeKey', { fg = p.blue, bold = true })
  set('DevopsHomeKeyDiff', { fg = p.yellow, bold = true })
  set('DevopsHomeText', { fg = p.text })
  set('DevopsHomeMuted', { fg = p.overlay1 })
end
home_hl_apply()
vim.api.nvim_create_autocmd('ColorScheme', { callback = home_hl_apply })

local home_ready_ms -- set at VimEnter
local function home_info()
  local v = vim.version()
  local ok, plugins = pcall(vim.pack.get, nil, { info = false })
  local parts = { ('Neovim %d.%d.%d'):format(v.major, v.minor, v.patch) }
  if ok and type(plugins) == 'table' then parts[#parts + 1] = #plugins .. ' plugins' end
  if home_ready_ms then parts[#parts + 1] = ('ready in %d ms'):format(home_ready_ms) end
  return table.concat(parts, ' · ')
end

---Lines for a home page: { { {text, hl}, … }, … }
local function home_content(kind, width, view)
  local diff = kind == 'diff'
  local accent = diff and 'Diff' or ''
  local block = {}
  local function line(...) block[#block + 1] = { ... } end
  if width >= vim.fn.strdisplaywidth(HOME_TITLE[1]) + 4 then
    for _, l in ipairs(HOME_TITLE) do line({ l, 'DevopsHomeTitle' .. accent }) end
  else
    line({ 'NeoCode', 'DevopsHomeTitle' .. accent })
  end
  line()
  if diff then
    local f = view and view.files
    local parts = {}
    if f and f.working then
      if #f.conflicting > 0 then parts[#parts + 1] = #f.conflicting .. ' conflicts' end
      parts[#parts + 1] = #f.working .. (#f.working == 1 and ' change' or ' changes')
      if #f.staged > 0 then parts[#parts + 1] = #f.staged .. ' staged' end
    end
    line({ 'Review' .. (#parts > 0 and (' · ' .. table.concat(parts, ' · ')) or ''), 'DevopsHomeText' })
    line({ 'Pick a change from the list to open it', 'DevopsHomeMuted' })
  else
    local where = vim.fn.fnamemodify(vim.fn.getcwd(), ':~')
    local repos = Repos.list()
    if #repos < 2 then
      local head = vim.trim(vim.fn.system({ 'git', '-C', vim.fn.getcwd(), 'branch', '--show-current' }))
      if vim.v.shell_error == 0 and head ~= '' then where = where .. '  ' .. head end
    end
    line({ where, 'DevopsHomeText' })
    line({ home_info(), 'DevopsHomeMuted' })
    -- a folder of repos: each with its branch and changes (up to 8)
    if #repos > 1 then
      line()
      local nw, bw = 0, 0
      for i, r in ipairs(repos) do
        if i > 8 then break end
        nw = math.max(nw, vim.fn.strdisplaywidth(r.name))
        bw = math.max(bw, vim.fn.strdisplaywidth(Repos.branch_label(r)))
      end
      for i, r in ipairs(repos) do
        if i > 8 then
          line({ ('… %d more (Space g r)'):format(#repos - 8), 'DevopsHomeMuted' })
          break
        end
        local b = Repos.branch_label(r)
        local n = r.changes == nil and '' or r.changes == 0 and 'clean'
          or (r.changes .. (r.changes == 1 and ' change ' or ' changes'))
        line({ r.name .. (' '):rep(nw - vim.fn.strdisplaywidth(r.name)), 'DevopsHomeText' },
          { '   ' .. b .. (' '):rep(bw - vim.fn.strdisplaywidth(b)), 'DevopsHomeMuted' },
          { '   ' .. n .. (' '):rep(9 - vim.fn.strdisplaywidth(n)), (r.changes or 0) > 0 and 'DevopsHomeKey' or 'DevopsHomeMuted' })
      end
    end
  end
  line()
  -- the recent projects (lua/recent.lua), numbered: 1..5 on the page open one
  local projects = {}
  if not diff then
    local ok, recent = pcall(require, 'recent')
    for _, it in ipairs(ok and recent.entries() or {}) do
      if not it.current and #projects < 5 then projects[#projects + 1] = it.path end
    end
    if #projects > 0 then
      local labels, pw = {}, 0
      for i, p in ipairs(projects) do
        labels[i] = vim.fn.fnamemodify(p, ':~')
        pw = math.max(pw, vim.fn.strdisplaywidth(labels[i]))
      end
      line({ 'Recent projects', 'DevopsHomeText' })
      for i, l in ipairs(labels) do
        line({ tostring(i), 'DevopsHomeKey' }, { '   ' .. l .. (' '):rep(pw - vim.fn.strdisplaywidth(l)), 'DevopsHomeMuted' })
      end
      line()
    end
  end
  local keys = diff and {
    { 'Enter', 'Open the change' },
    { 'Tab', 'Next change in the list' },
    { 'Space g d', 'Back to the editor' },
    { 'q', 'Close the review' },
  } or {
    { 'Cmd+P', 'Find file' },
    { 'Cmd+R', 'Recent projects' },
    { 'Cmd+Shift+F', 'Search in files' },
    { 'Space g d', 'Review changes' },
    { 'Space', 'All keys' },
    { 'Space ,', 'Settings' },
    { 'Cmd+B', 'File tree' },
  }
  if #Repos.repos > 1 then -- a folder of repos: the keys to move between them
    table.insert(keys, diff and 3 or 5, diff and { ']r  [r', 'Next / previous repo with changes' }
      or { 'Space g r', 'Review another repo' })
  end
  local kw, dw = 0, 0
  for _, k in ipairs(keys) do
    kw = math.max(kw, vim.fn.strdisplaywidth(k[1]))
    dw = math.max(dw, vim.fn.strdisplaywidth(k[2]))
  end
  for _, k in ipairs(keys) do
    line({ (' '):rep(kw - vim.fn.strdisplaywidth(k[1])) .. k[1], 'DevopsHomeKey' .. accent },
      { '   ' .. k[2] .. (' '):rep(dw - vim.fn.strdisplaywidth(k[2])), 'DevopsHomeMuted' })
  end
  return block, projects
end

---Fill `buf` with the page, centred for a `width` x `height` area.
local function home_fill(buf, kind, width, height, view)
  local block, projects = home_content(kind, width, view)
  -- 1..9 on the page open the listed recent project (cd, tree rooted there)
  for i = 1, 9 do
    pcall(vim.keymap.del, 'n', tostring(i), { buffer = buf })
    if projects and projects[i] then
      local path = projects[i]
      vim.keymap.set('n', tostring(i), function() require('recent').open(path) end,
        { buffer = buf, nowait = true, desc = 'Open recent project ' .. i })
    end
  end
  local lines, marks = {}, {}
  local top = math.max(math.floor((height - #block) / 2), 0)
  for _ = 1, top do lines[#lines + 1] = '' end
  for _, segs in ipairs(block) do
    local w = 0
    for _, s in ipairs(segs) do w = w + vim.fn.strdisplaywidth(s[1]) end
    local line = (' '):rep(math.max(math.floor((width - w) / 2), 0))
    for _, s in ipairs(segs) do
      marks[#marks + 1] = { #lines, #line, #line + #s[1], s[2] }
      line = line .. s[1]
    end
    lines[#lines + 1] = line
  end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].modified = false
  vim.api.nvim_buf_clear_namespace(buf, HOME_NS, 0, -1)
  for _, m in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(buf, HOME_NS, m[1], m[2], { end_col = m[3], hl_group = m[4] })
  end
end

local function home_buf()
  local buf = vim.api.nvim_create_buf(false, true)
  -- buftype '' on purpose: nvim-tree's window picker skips 'nofile' windows
  -- and would open files in a new split instead of in place of the page
  vim.bo[buf].buftype = ''
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = 'devopshome'
  return buf
end

local function home_winopts(w)
  for opt, val in pairs({ number = false, relativenumber = false, signcolumn = 'no',
    cursorline = false, list = false, foldcolumn = '0', spell = false }) do
    vim.api.nvim_set_option_value(opt, val, { scope = 'local', win = w })
  end
  vim.api.nvim_win_call(w, function() vim.opt_local.fillchars:append({ eob = ' ' }) end)
end

---Show the editor's home page in window `w`.
local function show_home(w)
  if not (w and vim.api.nvim_win_is_valid(w)) then return end
  local buf = home_buf()
  vim.api.nvim_win_set_buf(w, buf)
  home_winopts(w)
  local info = vim.fn.getwininfo(w)[1]
  home_fill(buf, 'editor', info.width - info.textoff, info.height)
end
CARETLESS.devopshome = true -- the page hides the caret like the tree

-- the Diff tab's empty state: the same page, as a window over the panes
local dv_home_wins = setmetatable({}, { __mode = 'k' }) -- [view] = float
dv_home_hide = function(view)
  local w = dv_home_wins[view]
  dv_home_wins[view] = nil
  if w and vim.api.nvim_win_is_valid(w) then pcall(vim.api.nvim_win_close, w, true) end
end
dv_home_show = function(view)
  dv_home_hide(view)
  local wins = (view.cur_layout and view.cur_layout.windows) or {}
  local first, last = wins[1], wins[#wins]
  if not (first and vim.api.nvim_win_is_valid(first.id) and vim.api.nvim_win_is_valid(last.id)) then return end
  local p1, p2 = vim.fn.win_screenpos(first.id), vim.fn.win_screenpos(last.id)
  local info = vim.fn.getwininfo(first.id)[1]
  local width = p2[2] + vim.api.nvim_win_get_width(last.id) - p1[2]
  local buf = home_buf()
  vim.bo[buf].filetype = 'devopshome'
  local w = vim.api.nvim_open_win(buf, false, {
    relative = 'win', win = first.id, row = 0, col = 0, width = width, height = info.height,
    focusable = false, zindex = 40, style = 'minimal', noautocmd = true,
  })
  vim.api.nvim_set_option_value('winhighlight', 'Normal:Normal,NormalFloat:Normal', { scope = 'local', win = w })
  home_winopts(w)
  home_fill(buf, 'diff', width, info.height, view)
  dv_home_wins[view] = w
end
vim.api.nvim_create_autocmd('User', {
  pattern = 'DiffviewViewClosed',
  callback = function()
    for view in pairs(dv_home_wins) do pcall(dv_home_hide, view) end
  end,
})

-- keep pages centred when windows change size, current when the project does
local function home_redraw_all()
  for _, w in ipairs(vim.api.nvim_list_wins()) do
    local b = vim.api.nvim_win_get_buf(w)
    if vim.bo[b].filetype == 'devopshome' and vim.api.nvim_win_get_config(w).relative == '' then
      local info = vim.fn.getwininfo(w)[1]
      pcall(home_fill, b, 'editor', info.width - info.textoff, info.height)
    end
  end
  for view, _ in pairs(dv_home_wins) do pcall(dv_home_show, view) end
end
vim.api.nvim_create_autocmd({ 'WinResized', 'VimResized', 'DirChanged' }, { callback = home_redraw_all })
-- new repo numbers: the page's repo table follows
vim.api.nvim_create_autocmd('User', { pattern = 'NeoCodeRepos', callback = home_redraw_all })

-- startup without a file: the page instead of an empty [No Name] buffer
vim.api.nvim_create_autocmd('VimEnter', {
  callback = function()
    home_ready_ms = math.floor((vim.uv.hrtime() - INIT_START) / 1e6)
    vim.schedule(function()
      local w = main_win()
      if not w then return end
      local b = vim.api.nvim_win_get_buf(w)
      local named = vim.tbl_filter(function(x) return vim.api.nvim_buf_get_name(x) ~= '' end, listed_bufs())
      if #named == 0 and vim.api.nvim_buf_get_name(b) == '' and not vim.bo[b].modified
        and vim.api.nvim_buf_line_count(b) == 1 and vim.api.nvim_buf_get_lines(b, 0, 1, false)[1] == '' then
        show_home(w)
        if vim.api.nvim_buf_is_valid(b) and not vim.bo[b].modified then pcall(vim.cmd.bwipeout, b) end
      end
    end)
  end,
})

---Close buffer `b` (a file tab): windows showing it switch to the
---neighbouring tab first, so the layout stays. Refuses with unsaved changes,
---and while the file is open in the diff view (its working-tree pane).
local function close_buffer(b)
  if not (b and vim.api.nvim_buf_is_valid(b)) then return end
  local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(b), ':t')
  if name == '' then name = '[No Name]' end
  if vim.bo[b].modified then
    return vim.notify(name .. ' has unsaved changes -- :w first (or :bd! to discard them)', vim.log.levels.WARN)
  end
  local wins = vim.fn.win_findbuf(b)
  for _, w in ipairs(wins) do
    if dv_is_diff_tab(vim.api.nvim_win_get_tabpage(w)) then
      return vim.notify(name .. ' is open in the diff view -- close the diff first (q there)', vim.log.levels.INFO)
    end
  end
  local list = listed_bufs()
  local idx = 1
  for i, x in ipairs(list) do if x == b then idx = i end end
  local next_buf = list[idx - 1] or list[idx + 1]
  for _, w in ipairs(wins) do
    if next_buf then
      vim.api.nvim_win_call(w, function() vim.cmd.buffer(next_buf) end)
    else
      show_home(w) -- the last tab: the home page, not an empty buffer
    end
  end
  pcall(vim.cmd.bdelete, b)
end

-- a click on a tab's × / ●
function _G.BufTablineClose(bufnr) close_buffer(bufnr) end

local function close_buf()
  -- inside a view, closing means closing the whole view: it's one atomic unit
  if dv_current() then return NeoCodeCloseReview() end
  if dv_is_home() then return dv_to_editor() end -- nothing to close in the empty Diff tab
  local b = vim.api.nvim_get_current_buf()
  if not vim.bo[b].buflisted then return end -- the tree, a panel, help: not a file tab
  close_buffer(b)
end

-- the + in the buffer line: a new empty buffer in the editor window
function _G.BufTablineNew()
  dv_to_editor()
  local w = main_win()
  if w then vim.api.nvim_set_current_win(w) end
  vim.cmd.enew()
end

---------------------------------------------------------------------------
-- 7b. Status line, tmux style: one global bar at the bottom, blocks with
--     angled (powerline) edges. Left: a mode block in the mode's colour, the
--     git branch (the project folder outside git) and its +added ~changed
--     -removed lines; middle: the file; right: diagnostics, filetype, the
--     percentage through the file (a setting, off by default) and line:char
--     in the mode colour. Replaces Neovim's own "-- INSERT --" (showmode off).
---------------------------------------------------------------------------
do
  local MODES = {
    n = { 'NORMAL', 'Normal' }, i = { 'INSERT', 'Insert' }, v = { 'VISUAL', 'Visual' },
    V = { 'V-LINE', 'Visual' }, ['\22'] = { 'V-BLOCK', 'Visual' }, s = { 'SELECT', 'Visual' },
    S = { 'S-LINE', 'Visual' }, ['\19'] = { 'S-BLOCK', 'Visual' }, R = { 'REPLACE', 'Replace' },
    c = { 'COMMAND', 'Command' }, r = { 'PROMPT', 'Command' }, ['!'] = { 'SHELL', 'Command' },
    t = { 'TERMINAL', 'Terminal' },
  }
  -- what special windows are called instead of their buffer name
  local SPECIAL = {
    NvimTree = 'File tree', DiffviewFiles = 'Changes', DiffviewFileHistory = 'History',
    help = 'Help', ['fzf'] = 'Picker', checkhealth = 'Health', mason = 'Mason',
    devopsdiffhome = 'Diff', devopshome = 'Home', gitcommit = 'Commit message',
  }

  local function hl_apply()
    local p = require('catppuccin.palettes').get_palette('frappe')
    local set = function(n, s) vim.api.nvim_set_hl(0, n, s) end
    local kinds = { Normal = p.blue, Insert = p.green, Visual = p.mauve, Replace = p.red,
      Command = p.peach, Terminal = p.teal }
    for kind, c in pairs(kinds) do
      set('DevopsSt' .. kind, { bg = c, fg = p.crust, bold = true })
      -- angled edges: the glyph in the block's colour on its neighbour's
      set('DevopsStSep' .. kind .. 'Blk', { fg = c, bg = p.surface0 })
      set('DevopsStSep' .. kind .. 'Fill', { fg = c, bg = p.mantle })
    end
    set('DevopsStSepBlkFill', { fg = p.surface0, bg = p.mantle })
    set('DevopsStFill', { bg = p.mantle, fg = p.subtext0 })
    set('StatusLine', { bg = p.mantle, fg = p.subtext0 })
    set('StatusLineNC', { bg = p.mantle, fg = p.overlay0 })
    set('DevopsStProj', { bg = p.surface0, fg = p.text, bold = true })
    set('DevopsStGit', { bg = p.mantle, fg = p.subtext1 })
    set('DevopsStAdd', { bg = p.mantle, fg = p.green })
    set('DevopsStChg', { bg = p.mantle, fg = p.yellow })
    set('DevopsStDel', { bg = p.mantle, fg = p.red })
    set('DevopsStFile', { bg = p.mantle, fg = p.text })
    set('DevopsStMod', { bg = p.mantle, fg = p.peach })
    set('DevopsStErr', { bg = p.mantle, fg = p.red })
    set('DevopsStWarn', { bg = p.mantle, fg = p.yellow })
    set('DevopsStInfo', { bg = p.mantle, fg = p.sky })
    set('DevopsStPos', { bg = p.surface0, fg = p.text })
  end
  hl_apply()
  vim.api.nvim_create_autocmd('ColorScheme', { callback = hl_apply })

  local function esc(s) return (s:gsub('%%', '%%%%')) end

  -- Nerd Font glyphs, written as escapes so editors and diffs can't drop them
  local GLYPH = {
    branch = '\u{E725}', -- nf-dev-git_branch
    lock = '\u{F023}',   -- nf-fa-lock
    err = '\u{F057}',    -- nf-fa-times_circle
    warn = '\u{F071}',   -- nf-fa-warning
    info = '\u{F05A}',   -- nf-fa-info_circle
    folder = '\u{F07B}', -- nf-fa-folder
    right = '\u{E0B0}',  -- powerline: block edge pointing right
    left = '\u{E0B2}',   -- powerline: block edge pointing left
  }

  -- Branch and file path share what the rest of the bar leaves. The branch
  -- shows at most BRANCH_MAX cells; when the two don't fit, the branch gives
  -- way first (cut at the end, '…') down to BRANCH_MIN, then the path (cut at
  -- the start, so the file name stays). Shorter branches are never padded.
  local BRANCH_MAX, BRANCH_MIN = 20, 10

  ---First `n` display cells of `s`, ending in '…' when cut.
  local function cut_end(s, n)
    if vim.api.nvim_strwidth(s) <= n then return s end
    if n <= 1 then return n == 1 and '…' or '' end
    local out = ''
    for i = 0, vim.fn.strchars(s) - 1 do
      local c = vim.fn.strcharpart(s, i, 1)
      if vim.api.nvim_strwidth(out .. c) > n - 1 then break end
      out = out .. c
    end
    return out .. '…'
  end

  ---Last `n` display cells of `s`, starting with '…' when cut.
  local function cut_start(s, n)
    if vim.api.nvim_strwidth(s) <= n then return s end
    if n <= 1 then return n == 1 and '…' or '' end
    local out = ''
    for i = vim.fn.strchars(s) - 1, 0, -1 do
      local c = vim.fn.strcharpart(s, i, 1)
      if vim.api.nvim_strwidth(c .. out) > n - 1 then break end
      out = c .. out
    end
    return '…' .. out
  end

  ---The repo name of buffer `buf`'s file, when the workspace has more than
  ---one repo (else nil). Cached per file name; new repo numbers clear it.
  local repo_names = {}
  vim.api.nvim_create_autocmd('User', {
    pattern = 'NeoCodeRepos',
    callback = function() repo_names = {}; vim.cmd.redrawstatus() end,
  })
  local function status_repo_name(buf)
    if #Repos.repos < 2 then return nil end
    local file = vim.api.nvim_buf_get_name(buf)
    if file == '' or file:find('^%a+://') then return nil end
    if repo_names[file] == nil then
      local r = Repos.find(file)
      repo_names[file] = r and r.name or false
    end
    return repo_names[file] or nil
  end

  function _G.DevopsStatusline()
    local win = vim.g.statusline_winid or vim.api.nvim_get_current_win()
    if not vim.api.nvim_win_is_valid(win) then win = vim.api.nvim_get_current_win() end
    local buf = vim.api.nvim_win_get_buf(win)
    local mode = MODES[vim.api.nvim_get_mode().mode:sub(1, 1)] or MODES.n
    local kind = 'DevopsSt' .. mode[2]

    -- the bar as { highlight, text } pieces; branch and path are filled in
    -- once the space for them is known
    local parts = {}
    local function add(hl, text) parts[#parts + 1] = { hl, text } end
    local BRANCH, PATH = {}, {}

    -- left: mode ▶ branch (or the project folder outside git) ▶ git counts
    local head = vim.b[buf].gitsigns_head
    if head == '' then head = nil end
    local label = head or vim.fn.fnamemodify(vim.fn.getcwd(), ':t')
    add(kind, ' ' .. mode[1] .. ' ')
    add('DevopsStSep' .. mode[2] .. 'Blk', GLYPH.right)
    -- several repos in the workspace: whose branch it is ("infra  main")
    local repo = head and status_repo_name(buf)
    if repo then add('DevopsStProj', ' ' .. repo) end
    add('DevopsStProj', ' ' .. (head and GLYPH.branch or GLYPH.folder) .. ' ')
    parts[#parts + 1] = BRANCH
    add('DevopsStProj', ' ')
    add('DevopsStSepBlkFill', GLYPH.right)
    if head then
      local d = vim.b[buf].gitsigns_status_dict or {}
      if (d.added or 0) > 0 then add('DevopsStAdd', ' +' .. d.added) end
      if (d.changed or 0) > 0 then add('DevopsStChg', ' ~' .. d.changed) end
      if (d.removed or 0) > 0 then add('DevopsStDel', ' -' .. d.removed) end
    end

    -- middle: the file (or what a special window is)
    local ft = vim.bo[buf].filetype
    local name = SPECIAL[ft]
    if not name then
      name = vim.api.nvim_buf_get_name(buf)
      if name:find('^diffview://null') then
        name = 'Review' -- an empty diff pane (nothing open in the review)
      else
        name = name == '' and '[No Name]' or vim.fn.fnamemodify(name, ':~:.')
      end
    end
    add('DevopsStFile', ' ')
    parts[#parts + 1] = PATH
    if vim.bo[buf].modified then add('DevopsStMod', ' ●') end
    if vim.bo[buf].readonly or not vim.bo[buf].modifiable then add('DevopsStFill', ' ' .. GLYPH.lock) end
    local right_from = #parts + 1

    -- right: diagnostics, filetype ◀ percentage (setting) ◀ line:char
    local n = vim.diagnostic.count(buf)
    local sev = vim.diagnostic.severity
    if (n[sev.ERROR] or 0) > 0 then add('DevopsStErr', ' ' .. GLYPH.err .. ' ' .. n[sev.ERROR] .. ' ') end
    if (n[sev.WARN] or 0) > 0 then add('DevopsStWarn', ' ' .. GLYPH.warn .. ' ' .. n[sev.WARN] .. ' ') end
    local info = (n[sev.INFO] or 0) + (n[sev.HINT] or 0)
    if info > 0 then add('DevopsStInfo', ' ' .. GLYPH.info .. ' ' .. info .. ' ') end
    if ft ~= '' and not SPECIAL[ft] then add('DevopsStFill', ' ' .. ft .. ' ') end
    local line = vim.api.nvim_win_get_cursor(win)[1]
    local char = vim.api.nvim_win_call(win, function() return vim.fn.charcol('.') end)
    if Settings.get('statusline_percent') then
      local total = vim.api.nvim_buf_line_count(buf)
      add('DevopsStSepBlkFill', GLYPH.left)
      add('DevopsStPos', (' %d%% '):format(math.floor(line * 100 / total)))
      add('DevopsStSep' .. mode[2] .. 'Blk', GLYPH.left)
    else
      add('DevopsStSep' .. mode[2] .. 'Fill', GLYPH.left)
    end
    add(kind, (' %d:%d '):format(line, char))

    -- share the leftover space: branch gives way first, then the path
    local fixed = 0
    for _, p in ipairs(parts) do
      if p[2] then fixed = fixed + vim.api.nvim_strwidth(p[2]) end
    end
    local room = math.max(vim.o.columns - fixed - 1, 0) -- 1: keep a gap before the right side
    local bw = math.min(vim.api.nvim_strwidth(label), BRANCH_MAX)
    local pw = vim.api.nvim_strwidth(name)
    if bw + pw > room then
      bw = math.max(math.min(bw, BRANCH_MIN), room - pw)
      pw = math.max(room - bw, 0)
    end
    BRANCH[1], BRANCH[2] = 'DevopsStProj', cut_end(label, bw)
    PATH[1], PATH[2] = 'DevopsStFile', cut_start(name, pw)

    local s = ''
    for i, p in ipairs(parts) do
      if i == right_from then s = s .. '%#DevopsStFill#%=' end
      s = s .. '%#' .. p[1] .. '#' .. esc(p[2])
    end
    return s
  end

  vim.o.laststatus = 3 -- one bar for all windows, like tmux's
  vim.o.showmode = false
  vim.o.statusline = '%!v:lua.DevopsStatusline()'

  -- mode, git and diagnostics changes don't always redraw the bar by themselves
  vim.api.nvim_create_autocmd({ 'ModeChanged', 'DiagnosticChanged' }, {
    callback = function() vim.cmd.redrawstatus() end,
  })
  vim.api.nvim_create_autocmd('User', {
    pattern = 'GitSignsUpdate',
    callback = function() vim.cmd.redrawstatus() end,
  })
  Settings.watch('statusline_percent', function() vim.cmd.redrawstatus() end)
end

---------------------------------------------------------------------------
-- 8. Sidebar (Cmd+B): file tree
---------------------------------------------------------------------------
-- Cmd+B: always move focus to the sidebar, opening it if needed; it only closes
-- when the focus is already on it (so you never lose the tree by accident).
-- Inside a diff view the same rule toggles the view's own file-list panel.
local function sidebar_toggle()
  dv_to_editor_if_home()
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
_G.DevopsSidebarToggle = sidebar_toggle -- the review's <Space>b (section 6)

-- Typed :q quits Neovim from any window -- file tree, diffview panels and
-- panes, help, editor splits -- instead of closing just that window. A
-- command-line abbreviation, so it applies only when the whole typed command is
-- q / quit / wq / x (with or without !); :close (Ctrl-w c) still closes one
-- window, :only (Ctrl-w o) all others. Unsaved buffers prompt ('confirm').
do
  local QUIT = { q = 'qa', quit = 'qa', wq = 'w | qa', x = 'up | qa' }
  for lhs, rhs in pairs(QUIT) do
    vim.keymap.set('ca', lhs, function()
      if vim.fn.getcmdtype() == ':' and vim.fn.getcmdline() == lhs then return rhs end
      return lhs
    end, { expr = true, desc = ':' .. lhs .. ' quits Neovim' })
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
-- 8c. Recent projects: `nvim <dir>` opens the dir as a workspace (it becomes
--     the cwd, the tree roots there, the dir is remembered); a bare `nvim`
--     starts on the home page (7a), which lists the recent dirs; Cmd+R and
--     :Recent are the full picker with the start dir pinned on top.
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

-- Tab selection on the leader key: <Space>1..9, in any view (goto_buf picks
-- the editor's file tabs, or inside the review its own tabs)
for i = 1, 9 do map('n', '<leader>' .. i, function() goto_buf(i) end, { desc = 'Go to buffer ' .. i }) end
dmap({ 'n', 'i', 'v' }, 's', '<Cmd>write<CR>', 'Save')
dmap('n', 'w', close_buf, 'Close buffer')
dmap('n', 'b', sidebar_toggle, 'Toggle sidebar')
-- <Space>b too, like diffview's own <leader>b for its file panel (inside a view
-- diffview's buffer-local mapping answers instead)
map('n', '<leader>b', sidebar_toggle, { desc = 'Toggle sidebar' })
-- in_editor(...): inside a diff view these first switch to the editor tab
-- (see "Diffview: two tabs") -- a file opened in a diff pane would tear the
-- review apart.
dmap('n', 'S-e', in_editor(function() require('nvim-tree.api').tree.open({ find_file = true }) end), 'Focus file tree')
dmap('n', 'p', in_editor(fzf.files), 'Find file')
dmap('n', 'r', in_editor(recent.pick), 'Recent projects')
dmap('n', 'S-p', fzf.commands, 'Command palette')
dmap('n', 'S-f', in_editor(fzf.live_grep), 'Search in files')
dmap('n', 'S-o', fzf.lsp_document_symbols, 'Go to symbol in file') -- stays in this file, also in a diff pane
dmap('n', 't', in_editor(fzf.lsp_live_workspace_symbols), 'Go to symbol in workspace')
dmap('n', 'S-m', in_editor(fzf.diagnostics_workspace), 'Problems')
dmap('n', 'e', in_editor(fzf.buffers), 'Open buffers')
dmap('n', '.', vim.lsp.buf.code_action, 'Code action')
dmap('n', 'S-v', '<Cmd>RenderMarkdown toggle<CR>', 'Toggle markdown preview')
map('n', '<D-/>', 'gcc', { remap = true, desc = 'Toggle comment' })
map('v', '<D-/>', 'gc', { remap = true, desc = 'Toggle comment' })
map('n', '<F2>', vim.lsp.buf.rename, { desc = 'Rename symbol' })
-- F12 inside a review: from the working-tree pane (your real file) the jump
-- happens in the editor tab, from the same spot; the index pane is a
-- read-only git copy without a language server.
map('n', '<F12>', function()
  if dv_current() then
    local b = vim.api.nvim_get_current_buf()
    if not (vim.bo[b].buflisted and vim.bo[b].buftype == '') then
      return vim.notify('Go to definition works from the working-tree side of the diff',
        vim.log.levels.INFO)
    end
    local pos = vim.api.nvim_win_get_cursor(0)
    show_buf(b)
    pcall(vim.api.nvim_win_set_cursor, 0, pos)
  end
  vim.lsp.buf.definition()
end, { desc = 'Go to definition' })
map('n', '<Esc>', '<Cmd>nohlsearch<CR>')
map('n', '<leader>ln', toggle_line_numbers, { desc = 'Toggle line numbers' })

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
map('n', '<leader>gr', repo_picker, { desc = 'Repos: pick one, review it' })
-- the commit window (lua/commit.lua): commits every repo with staged
-- changes; nothing staged -> the current repo's tracked changes
map('n', '<leader>gc', function()
  local view = dv_current()
  local root = view and dv_view_root(view)
  if not root then
    local name = vim.api.nvim_buf_get_name(0)
    root = (name ~= '' and not name:find('^%a+://')) and name or vim.fn.getcwd()
  end
  require('commit').open({
    root = root,
    on_done = function()
      -- the review shows what is left; other repos' reviews catch up when entered
      local v = dv_current()
      if v and dv_is_review(v) then pcall(vim.cmd, 'DiffviewRefresh') end
    end,
  })
end, { desc = 'Commit (conventional, :emoji:)' })

---------------------------------------------------------------------------
-- 10. Leader menu and settings menu: panels at the bottom of the screen.
--     Space opens a panel listing what can follow (from the actual leader
--     mappings, including a buffer's own, e.g. the diff view's); groups lead
--     to their own list. Keys typed quickly run straight through, the panel
--     only appears while it waits. A key that leads nowhere just closes the
--     panel -- nothing falls through into the buffer. Esc closes, Backspace
--     goes up a level. Space , (or :Settings) opens the settings in the same
--     style; a key flips its setting, changes are remembered.
---------------------------------------------------------------------------
do
  local NS = vim.api.nvim_create_namespace('devops-menu')
  local GROUPS = { g = 'Git', h = 'Hunks', l = 'Line numbers', c = 'Conflicts' }
  -- A run of keys listed in the panel as one entry (each key still works on
  -- its own): the buffer numbers 1..9 all go to buffer N, so the menu shows
  -- the range once instead of nine near-identical lines.
  local RANGES = { { keys = '123456789', label = 'Go to buffer N' } }
  local function range_of(k) -- the range covering key `k`, if any
    for _, r in ipairs(RANGES) do
      if r.keys:find(k, 1, true) then return r end
    end
  end
  local win, buf

  local function hl_apply()
    local p = require('catppuccin.palettes').get_palette('frappe')
    local set = function(n, s) vim.api.nvim_set_hl(0, n, s) end
    set('DevopsMenu', { bg = p.mantle, fg = p.text })
    set('DevopsMenuBorder', { bg = p.mantle, fg = p.blue })
    set('DevopsMenuTitle', { bg = p.blue, fg = p.crust, bold = true })
    set('DevopsMenuHint', { bg = p.mantle, fg = p.overlay1 })
    set('DevopsMenuKey', { bg = p.mantle, fg = p.blue, bold = true })
    set('DevopsMenuGroup', { bg = p.mantle, fg = p.mauve })
    set('DevopsMenuOn', { bg = p.mantle, fg = p.green, bold = true })
    set('DevopsMenuOff', { bg = p.mantle, fg = p.overlay1 })
  end
  hl_apply()
  vim.api.nvim_create_autocmd('ColorScheme', { callback = hl_apply })

  local function close()
    if win and vim.api.nvim_win_is_valid(win) then pcall(vim.api.nvim_win_close, win, true) end
    win = nil
  end

  ---Draw the panel: `items` = { key, label, kind = 'group'|'on'|'off'|nil }
  ---laid out in as many columns as fit, right above the status line.
  local function render(title, items)
    local cols = vim.o.columns
    local cellw = 0
    for _, it in ipairs(items) do
      cellw = math.max(cellw, vim.api.nvim_strwidth(it.key) + vim.api.nvim_strwidth(it.label) + 9)
    end
    cellw = math.min(math.max(cellw, 24), cols)
    local ncol = math.max(1, math.floor(cols / cellw))
    local nrow = math.max(1, math.ceil(#items / ncol))
    local lines, marks = {}, {}
    for r = 1, nrow do
      local line = ''
      for c = 1, ncol do
        local it = items[(c - 1) * nrow + r]
        if it then
          local prefix = '  '
          local mark = it.kind == 'on' and '● ' or it.kind == 'off' and '○ ' or ''
          local label = (it.kind == 'group' and '+' or '') .. it.label
          local cell = prefix .. it.key .. '  ' .. mark .. label
          local start = #line
          marks[#marks + 1] = { r - 1, start + #prefix, start + #prefix + #it.key, 'DevopsMenuKey' }
          local ls = start + #prefix + #it.key + 2
          if mark ~= '' then
            marks[#marks + 1] = { r - 1, ls, ls + #mark, it.kind == 'on' and 'DevopsMenuOn' or 'DevopsMenuOff' }
          end
          if it.kind == 'group' then
            marks[#marks + 1] = { r - 1, ls + #mark, ls + #mark + #label, 'DevopsMenuGroup' }
          end
          line = line .. cell .. (' '):rep(math.max(cellw - vim.api.nvim_strwidth(cell), 1))
        end
      end
      lines[r] = line
    end
    if not (buf and vim.api.nvim_buf_is_valid(buf)) then
      buf = vim.api.nvim_create_buf(false, true)
      vim.bo[buf].bufhidden = 'hide'
    end
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.api.nvim_buf_clear_namespace(buf, NS, 0, -1)
    for _, m in ipairs(marks) do
      vim.api.nvim_buf_set_extmark(buf, NS, m[1], m[2], { end_col = m[3], hl_group = m[4] })
    end
    local cfg = {
      relative = 'editor', anchor = 'SW', col = 0,
      row = vim.o.lines - vim.o.cmdheight - (vim.o.laststatus > 0 and 1 or 0),
      width = cols, height = nrow, style = 'minimal', focusable = false, zindex = 250,
      border = { '', { '─', 'DevopsMenuBorder' }, '', '', '', '', '', '' },
      title = { { ' ' .. title .. ' ', 'DevopsMenuTitle' }, { '  Esc close  ⌫ back ', 'DevopsMenuHint' } },
      title_pos = 'left',
    }
    if win and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_set_config(win, cfg)
    else
      cfg.noautocmd = true
      win = vim.api.nvim_open_win(buf, false, cfg)
      vim.wo[win].winhighlight = 'Normal:DevopsMenu,FloatBorder:DevopsMenuBorder,FloatTitle:DevopsMenuTitle'
    end
    vim.cmd('redraw')
  end

  local BS = { [vim.keycode('<BS>')] = true, [vim.keycode('<C-h>')] = true, ['\127'] = true }
  local ESC = vim.keycode('<Esc>')

  ---Leader mappings in normal mode as { [keys after the leader] = map },
  ---this buffer's own first (they win, as in Neovim).
  local function leader_maps()
    local leader = vim.g.mapleader or '\\'
    local out = {}
    local function collect(list)
      for _, m in ipairs(list) do
        local lhs = vim.api.nvim_replace_termcodes(m.lhs, true, true, true)
        if #lhs > #leader and lhs:sub(1, #leader) == leader then
          local rest = lhs:sub(#leader + 1)
          if not out[rest] then out[rest] = m end
        end
      end
    end
    collect(vim.api.nvim_buf_get_keymap(0, 'n'))
    collect(vim.api.nvim_get_keymap('n'))
    return out
  end

  local function run(m)
    if m.callback and m.expr ~= 1 then return m.callback() end
    local keys = m.rhs or ''
    if m.expr == 1 then keys = m.callback and m.callback() or vim.api.nvim_eval(keys) end
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, true, true),
      m.noremap == 1 and 'n' or 'm', false)
  end

  function _G.DevopsLeaderMenu()
    local maps = leader_maps()
    local prefix = ''
    while true do
      -- what can follow the prefix: one entry per next key
      local nexts, exact, longer = {}, maps[prefix] and prefix ~= '' and maps[prefix], false
      for rest, m in pairs(maps) do
        if #rest > #prefix and rest:sub(1, #prefix) == prefix then
          local k = rest:sub(#prefix + 1, #prefix + 1)
          longer = true
          local e = nexts[k] or { key = vim.fn.keytrans(k) }
          if #rest == #prefix + 1 then
            e.map, e.label = m, m.desc or m.rhs or ''
          else
            e.group = true
          end
          nexts[k] = e
        end
      end
      if exact and not longer then close(); return run(exact) end
      if vim.fn.getchar(1) == 0 then -- nothing typed ahead: show what can follow
        local items = {}
        for k, e in pairs(nexts) do
          if not (prefix == '' and range_of(k)) then -- a range's keys: listed as the range below
            local label = e.label
            if e.group then label = (prefix == '' and GROUPS[k]) or label or 'more' end
            items[#items + 1] = { key = e.key, label = label or '', kind = e.group and 'group' or nil, sort = k:lower() .. k }
          end
        end
        if prefix == '' then -- one entry per range with at least one key mapped
          for _, r in ipairs(RANGES) do
            local first
            for i = 1, #r.keys do
              local k = r.keys:sub(i, i)
              if nexts[k] and not first then first = k end
            end
            if first then
              items[#items + 1] = { key = r.keys:sub(1, 1) .. '–' .. r.keys:sub(-1), label = r.label, sort = first:lower() .. first }
            end
          end
        end
        table.sort(items, function(a, b) return a.sort < b.sort end)
        local crumbs = { 'Space' }
        for i = 1, #prefix do crumbs[#crumbs + 1] = vim.fn.keytrans(prefix:sub(i, i)) end
        render(table.concat(crumbs, ' › '), items)
      end
      local ok, ch = pcall(vim.fn.getcharstr)
      if not ok or ch == ESC then return close() end
      if BS[ch] then
        if prefix == '' then return close() end
        prefix = prefix:sub(1, -2)
      elseif nexts[ch] then
        prefix = prefix .. ch
      else
        return close() -- leads nowhere: swallow it, nothing reaches the buffer
      end
    end
  end

  -- Settings menu: a key per setting flips it; stays open until Esc / q.
  local SET_KEYS = { format_on_save = 'f', relative_numbers = 'r', statusline_percent = 'p', diff_list_flat = 'l',
    tree_repo_branches = 'b', repos_show_clean = 'c' }
  function _G.DevopsSettingsMenu()
    while true do
      local items, by_key = {}, {}
      for _, k in ipairs(Settings.order) do
        local key = SET_KEYS[k]
        by_key[key] = k
        items[#items + 1] = { key = key, label = Settings.labels[k], kind = Settings.get(k) and 'on' or 'off' }
      end
      render('Settings', items)
      local ok, ch = pcall(vim.fn.getcharstr)
      if not ok or ch == ESC or ch == 'q' or BS[ch] then return close() end
      local k = by_key[ch]
      if k then Settings.set(k, not Settings.get(k)) end
    end
  end
  vim.api.nvim_create_user_command('Settings', function() DevopsSettingsMenu() end,
    { desc = 'Settings menu' })
  map('n', '<leader>,', function() DevopsSettingsMenu() end, { desc = 'Settings' })

  -- Space opens the menu at once: a buffer-local <nowait> mapping in every
  -- buffer (a global one would wait for the longer <Space>… mappings).
  -- Buffers that map Space themselves keep theirs.
  local function attach(b)
    if not vim.api.nvim_buf_is_valid(b) or vim.b[b].devops_leader then return end
    for _, m in ipairs(vim.api.nvim_buf_get_keymap(b, 'n')) do
      if vim.api.nvim_replace_termcodes(m.lhs, true, true, true) == vim.g.mapleader then return end
    end
    vim.b[b].devops_leader = true
    vim.keymap.set('n', vim.g.mapleader, function() DevopsLeaderMenu() end,
      { buffer = b, nowait = true, desc = 'Leader menu' })
  end
  vim.api.nvim_create_autocmd({ 'BufEnter', 'BufWinEnter', 'FileType' }, {
    callback = function(args) attach(args.buf) end,
  })
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(b) then attach(b) end
  end
end
