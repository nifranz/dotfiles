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
o.number = true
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

vim.diagnostic.config({ virtual_text = true, severity_sort = true })

---------------------------------------------------------------------------
-- 2. Plugins (9 in total)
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
require('nvim-tree').setup({
  view = { width = 34, cursorline = true }, -- highlight the whole current row, not just the cursor
  sync_root_with_cwd = true,
  update_focused_file = { enable = true },
  renderer = { group_empty = true },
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

local function tree_selection_highlight()
  vim.api.nvim_set_hl(0, 'NvimTreeCursorLine', { bg = frappe.surface1 })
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

function _G.BufTablineClick(bufnr) vim.cmd.buffer(bufnr) end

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
  local b = listed_bufs()[i]
  if not b then return end
  if vim.fn.mode() == 'i' then vim.cmd.stopinsert() end
  local w = main_win()
  if w then vim.api.nvim_set_current_win(w) end
  vim.cmd.buffer(b)
end

local function close_buf()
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
local function sidebar_toggle()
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
dmap('n', 'S-e', function() require('nvim-tree.api').tree.open({ find_file = true }) end, 'Focus file tree')
dmap('n', 'S-g', git_overview, 'Git overview (pick repo)')
dmap('n', 'p', fzf.files, 'Find file')
dmap('n', 'r', recent.pick, 'Recent projects')
dmap('n', 'S-p', fzf.commands, 'Command palette')
dmap('n', 'S-f', fzf.live_grep, 'Search in files')
dmap('n', 'S-o', fzf.lsp_document_symbols, 'Go to symbol in file')
dmap('n', 't', fzf.lsp_live_workspace_symbols, 'Go to symbol in workspace')
dmap('n', 'S-m', fzf.diagnostics_workspace, 'Problems')
dmap('n', 'e', fzf.buffers, 'Open buffers')
dmap('n', '.', vim.lsp.buf.code_action, 'Code action')
dmap('n', 'S-v', '<Cmd>RenderMarkdown toggle<CR>', 'Toggle markdown preview')
map('n', '<D-/>', 'gcc', { remap = true, desc = 'Toggle comment' })
map('v', '<D-/>', 'gc', { remap = true, desc = 'Toggle comment' })
map('n', '<F2>', vim.lsp.buf.rename, { desc = 'Rename symbol' })
map('n', '<F12>', vim.lsp.buf.definition, { desc = 'Go to definition' })
map('n', '<Esc>', '<Cmd>nohlsearch<CR>')

-- Git hunks (rarely needed, so on the leader key)
map('n', ']h', '<Cmd>Gitsigns nav_hunk next<CR>', { desc = 'Next git hunk' })
map('n', '[h', '<Cmd>Gitsigns nav_hunk prev<CR>', { desc = 'Previous git hunk' })
map('n', '<leader>hp', '<Cmd>Gitsigns preview_hunk<CR>', { desc = 'Preview hunk' })
map('n', '<leader>hs', '<Cmd>Gitsigns stage_hunk<CR>', { desc = 'Stage hunk' })
map('n', '<leader>hr', '<Cmd>Gitsigns reset_hunk<CR>', { desc = 'Reset hunk' })
map('n', '<leader>hd', '<Cmd>Gitsigns diffthis HEAD<CR>', { desc = 'Diff file against HEAD' })
