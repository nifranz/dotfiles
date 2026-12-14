# NeoCode

A minimal DevOps Neovim config.

Two files, 11 plugins, Neovim 0.12+ (uses the built-in `vim.pack`, so there's no plugin manager to install).

```
~/.config/nvim/
├── init.lua          everything except the recent-projects picker
└── lua/recent.lua    recent projects picker + directory workspaces
```

(`lua/gitpanel.lua` is a leftover from before the git overview moved into init.lua — not loaded.)

## Setup (macOS)

```sh
brew install neovim git ripgrep fd fzf tree-sitter-cli node
pipx install ansible-lint            # optional, used by the Ansible server
mkdir -p ~/.config/nvim/lua
cp init.lua ~/.config/nvim/ && cp lua/recent.lua ~/.config/nvim/lua/
nvim          # first start: confirm installing plugins; parsers then compile in the background
:NeoCodeInstall  # installs all language servers via Mason, then :restart
```

`tree-sitter-cli` and a C compiler (Xcode CLT) are needed because the parsers are compiled locally.
Servers that aren't installed are just skipped, so you can drop any you don't need from `:NeoCodeInstall` (the old name `:DevopsInstall` still works).

**Bars.** The top bar lists your open files as flat tabs, the current one in blue (herdr style); while the file tree or a panel has focus it keeps marking the file you were in. Each tab has a `×` to close it (`●` while it has unsaved changes — clicking it then tells you to save first). Tabs that don't fit scroll: the mouse wheel over the bar moves them a tab per notch (anywhere else the wheel scrolls as always), a click on `‹` / `›` moves one tab, and switching to a tab out of view brings it in; the editor and the Diff tab keep their own position. On the right, `Editor` and `Diff` switch between the editor and the review. The bar's rule sits below it, in a row of its own (blue, yellow in the Diff tab), with room before the windows' first lines. The Diff tab's accent is yellow, the colour of the tree's modified `M` (the editor's is blue), and it has its own tabs: every change you open in the review gets one — `name`, `name (staged)`, `name (conflict)`, or `name @abc1234` in a file history. Like VS Code's preview tab, a change opened in passing (`Tab` in the file list) replaces the previous passing one and shows in italics; it stays once you go into the diff (`Enter`, a click into a pane) or click its tab. `<Space>1…9` pick these tabs while you're in the review, `×` removes one; after the last one the review stays open with a home page over the panes and the file list active (`q` closes the review). Opening a change never adds a tab to the editor: only files you open in the editor show there. The bottom bar is one tmux-style status line for all windows, blocks with angled edges: mode, git branch (after the repo's name when the folder holds several repos; the project folder outside git) with `+added ~changed -removed` lines, the file, diagnostics, filetype, and `line:char` in the mode colour (the percentage through the file is a setting). The branch shows at most 20 characters; when branch and file path don't both fit, the branch shrinks first (down to 10), then the path is shortened from the left so the file name stays.

**Home page.** A bare `nvim` starts on a home page, and the editor comes back to it whenever no file is open (after closing the last tab): the name in block letters, the project and branch, Neovim version, plugins and startup time, your recent projects (`1`–`5` on the page open one) and the keys to get going. The file tree stays and works as usual; opening a file replaces the page. The Diff tab has the same page (in yellow, with the number of changes) while no change is open.

A file saved for the first time (`:w name`) shows up in the tree right away.

**Closing things.** A file tab: its `×`, or `Cmd+W` for the current one. The review: `q` or `Cmd+W` inside it. A split: `Ctrl-w c`. Neovim: `:q` from anywhere.

**Space menu and settings.** `Space` opens a panel at the bottom listing what can follow — groups like Git and Hunks lead to their own list, the diff view adds its own keys. Typed quickly, combinations run straight through; a key that leads nowhere just closes the panel and never reaches your file. `Esc` closes, `Backspace` goes up a level. `Space ,` (or `:Settings`) opens the settings: format on save, relative line numbers, the status-line percentage, the diff view's file list as folders or flat (path muted after the name), branch labels on repo folders in the tree, repos without changes in the review's Repositories section — a key flips one, choices are remembered across restarts (`:FormatToggle` and `Space ln` change and remember them too).

File icons come from `mini.icons`: Nerd Font glyphs coloured from the Catppuccin palette, close to VS Code's Catppuccin icon theme. It stands in for `nvim-web-devicons`, so the tree, the diff view and the pickers use it. Coming from an older version of this config, `:lua vim.pack.del({ 'nvim-web-devicons' })` removes the old icon plugin.

## Ghostty

Make Ghostty pass these Cmd keys to Neovim instead of handling them itself:
`cmd+b, cmd+p, cmd+r, cmd+shift+p, cmd+shift+f, cmd+shift+e, cmd+shift+g, cmd+shift+o,
cmd+shift+m, cmd+shift+v, cmd+s, cmd+w, cmd+e, cmd+t, cmd+., cmd+/`.
Leave `cmd+c` / `cmd+v` to Ghostty; the clipboard is shared with Neovim anyway.

## Shortcuts

| Key | Action |
|---|---|
| `<Space>1…9` | Go to buffer N (numbers shown in the top bar; click a tab to switch, `+` for a new buffer) |
| Cmd+W / Cmd+S | Close buffer / save |
| Cmd+B / `<Space>b` | Sidebar: opens + focuses the file tree; closes it only when focus is already there (in a diff view the same rule applies to its file list) |
| Cmd+Shift+E | Focus file tree |
| Cmd+P | Find file |
| Cmd+R | Recent projects picker (a bare `nvim` starts on the home page, which lists them: `1`–`5` open one) |
| Cmd+Shift+F | Search in files (ripgrep) |
| Cmd+Shift+P | Command palette |
| Cmd+E | Open buffers |
| Cmd+Shift+O / Cmd+T | Symbol in file / in workspace |
| Cmd+Shift+M | Problems (diagnostics) |
| Cmd+. | Code action (quick fix) |
| Cmd+/ | Toggle comment |
| Cmd+Shift+V | Toggle rendered markdown |
| F2 / F12 / K | Rename / go to definition / hover docs |
| `]h` `[h` | Next / previous changed hunk |
| `<Space>` | Menu of everything that can follow Space (see below) |
| `<Space>,` / `:Settings` | Settings |
| `<Space>ln` / `:Ln` | Toggle line numbers in all windows — relative by default (cursor line `0`, neighbours `1,2,3,…`), toggle to absolute; remembered |
| `<Space>hp` `hs` `hr` `hd` | Preview / stage / reset hunk, diff file vs HEAD |
| `<Space>gd` / `<Space>gf` | Diff all changes side by side / commit history of the current file (Diffview) — one view per repo; `q` closes it all. From a changed file, `gd` opens on that file's working-tree pane at the line you were on |
| `<Space>gr` | Pick one of the folder's repos (branch, number of changes) and review it |
| `<Space>gc` | Commit window — conventional commits, `:emoji:` shortcodes, every repo with staged changes (below) |

Built-in Neovim LSP keys also work: `grr` references, `gri` implementation, `]d` `[d` next/previous diagnostic.

**Several repos.** Open a folder that holds several repos (`~/work` with `infra/`, `apps/prod/`, …): NeoCode finds the folder's own repo and every repo up to 4 levels below it (skipping `node_modules`, `.terraform`, …), each with its branch, ahead/behind (`↑2 ↓1`) and number of changes, refreshed in the background (on focus, after a write). They show up:
- **in the review** — still one `Diff` tab: the file list starts with a *Repositories* section (this review's repo marked `›`, branch muted, changes at the edge); `Enter` on a repo, `]r` / `[r` (next / previous repo with changes) or `<Space>gr` switch to that repo's review, and each repo keeps its place while you're elsewhere. The review's tabs span repos, so a feature's changes across repos line up side by side; the same file name from two repos names its repo (`values.yaml · infra`), and picking a tab switches to its repo. `<Space>gd` without a file opens the first repo with changes; `q` closes the whole Diff tab, every repo's review with it. Repos without changes are listed muted, or left out (setting *Review: list repos without changes*);
- **in the file tree** — a repo's folder shows its branch, muted (setting *File tree: branch next to repo folders*);
- **on the home page** — a table of the repos with branch and changes;
- **in the status line** — the repo's name before the branch (`infra  feat/x`).

**Commit window** (`<Space>gc`, `lua/commit.lua`): a floating window for the message, titled with the repos and branches it commits to. It commits **every repo with staged changes**, one message for all — stage what belongs to the feature in each repo (`s` in the review), then commit once. Nothing staged anywhere: it commits the current repo's tracked changes (`git commit -a`; new files stay out, the window says so). The window lists the staged files per repo in `#` lines, which are left out of the message like in git's own template.
- **Conventional Commits:** the first line starts with a menu of the types (`feat`, `fix`, `docs`, … with what each means); after `type(` the scopes your repos used before (and the repo names); a hint at the end of the line says `✓ conventional` or shows the expected shape, and warns past 72 characters.
- **Emoji:** `:spar` offers the gitmoji list (`✨ :sparkles:  Introduce new features`, …); a complete `:bug:` turns into 🐛 as you type it.
- **Keys:** `Tab` / `Enter` take the highlighted suggestion, `Ctrl-S` / `Cmd+S` commit, `q` / `Esc` (normal mode) cancel — the message is kept as a draft for next time. If a repo refuses (a hook, say), the others are committed, the window stays open with the error in it and only that repo left to commit.

**Diff view** (Diffview, `<Space>gd`/`<Space>gf`): the review has its own tab next to your
editor; the top bar shows both on the right as `Editor` and `Diff` (`History` while it shows a
file's history), the one you're in highlighted, click to switch. The `Diff` tab is there from
startup but stays empty until you first enter it: only then does Diffview load and open the
review in its place, so it costs nothing at startup. Closing the review (`q`) leaves the empty
`Diff` tab again. At most one view per repo — from the editor the key
opens or focuses it, inside it the same key takes you back to the editor, and asking for the
other kind (history vs working diff) replaces it instead of spawning more tabs. The file list is laid out like VS Code's: indented exactly like the file tree (both side panels line up), icon and file name, with the `+added -removed` counts and the status letter (`M`, `A`, `D`, `U` untracked …) at the right edge — redrawn when the panel or the terminal is resized, so names get more or less room while the counts and letter stay at the edge; a new file counts its length as `+lines`, a deleted one as `-lines`; like the tree it has no caret and no `~` below its last entry, and Vim's editing keys (insert, change, delete, put, undo, visual mode) do nothing there — diffview's own keys (`s` stage, `X` discard, `i` list style …) keep working. A new (added, untracked) or deleted file opens in a single pane — the new file, or the deleted file's last version — instead of a split beside an empty side; its review tab is green (new) or red (deleted, labelled `name (deleted)`). A modified file's tab is yellow, the colour of its `M`. Each tab has the full colour while shown and a muted tint otherwise. The panel lists Staged changes above Changes,
and navigation follows that order — `j`/`k`, the arrow keys and `<Tab>` all move staged-first,
so crossing the section border goes the way the list reads. Files are always shown in full —
unchanged regions are never folded. Where a line exists on only one side, Neovim's
`---------` filler is drawn as a muted diagonal hatch (╲) instead (`fillchars` `diff:╲`,
dimmed in the diff view). Changed characters carry a per-side background tint — removed characters red, added characters green, VS Code style — instead of Neovim's default blue; the tint is pinned to the Frappe palette and re-applied when the colorscheme changes. Scrolling keeps the pair locked together in both directions: a wheel scroll on either pane — vertical or horizontal — drags the other with it (Neovim's own scroll-bind only follows the focused window), and scrolling onto a short or empty line keeps the horizontal position (the diff panes use `virtualedit=all`, so the cursor may sit past the end of a line, and `scrolloff=0`, which keeps long added/deleted blocks from throwing the view back while scrolling past them). Inside a block taller than the window the panes can briefly disagree — Neovim shows at most one screenful of filler — and line up again once you are past it. A one-column scroll map on the right pane's edge shows where the changes are in the whole file — red left half removed, green right half added, both for changed lines — with a lighter thumb over the visible part; a file that fits on screen maps line for line, longer files are scaled. Plain file windows get the same strip outside the diff view, fed by gitsigns' hunks, so uncommitted changes in a long file are easy to find; it hides itself when a file is clean and fits on screen. Review is read-only:
HEAD and INDEX panes are forced non-writable (upstream lets `:w` on the index pane re-stage
the file), while the worktree side of an unstaged file stays editable because it is the live
file. Nothing that opens a file runs inside the review (it would replace a diff pane's file and
tear the review apart): the pickers (`Cmd+E/P/R/T`, `Cmd+Shift+E/F/M`) switch to the editor
tab and do their work there, the review stays open in its tab (`<Space>1…9` pick the review's own
tabs while you're in it). `F12` in the working-tree pane jumps to the definition in the editor tab, from the same spot. `Cmd+B` toggles the view's
own file-list panel — hidden → shown + focused, focused → hidden, exactly like the tree
(width-matched at 34; a single click expands / collapses a folder or shows a change in passing with focus staying in the list, like the file tree; `Enter`/`o`/`l`/double-click open the diff and move focus to it, `<Tab>`/`<S-Tab>` open the next/previous file and keep focus in the panel). In the diff panes `<Tab>`/`<S-Tab>` jump to the next/previous change in the current file instead, centred. Closing any piece of the view
— `q`, `Cmd+W`, `:close` — closes the whole view, never a half of it; `:q` quits Neovim (see below).

**`:q` quits Neovim from any window** — file tree, diffview panels and panes, help, editor splits — instead of closing just that window (`:q!`, `:quit`, `:wq` and `:x` likewise; unsaved buffers still prompt). To close a single split use `Ctrl-w c` (`:close`); `Ctrl-w o` (`:only`) closes all other windows.

**Preview files** (VS Code's preview editor): a file opened from the tree (a click, `Enter`, `l`, `o`) opens as a preview — its tab in italics — and the next file opened from the tree replaces it while it is untouched. Editing or saving it keeps it, so does a double-click on the file in the tree or on its tab. A file already open for good stays that way.

**File tree** (nvim-tree): a single click expands / collapses a folder or previews a file (focus stays in the tree), a double click opens a file for good and moves there; `l` open/expand, `h` collapse/close, `a` new file/folder, `r` rename, `d` delete, `c`/`p` copy/paste, `g?` help; `q` does nothing (close the tree with `<Space>b` / Cmd+B). The selected row gets a VS Code style background highlight and no caret cursor. Git changes show as VS Code style badges right-aligned at the end of the row — `U` untracked, `M` modified, `A` added, `R` renamed, `D` deleted, `!` conflict — with a dot on folders that contain changes (coloured like their most urgent change inside) and a dim dot on git-ignored files. File and folder names carry the same status colour as their badge.

## Workspaces & recent projects

- `nvim .` / `nvim ~/infra` — opens the dir as a workspace: it becomes the cwd (so Cmd+P,
  search and the git overview all target it), nvim-tree roots there, and the dir is remembered.
- Bare `nvim` — the home page, listing the recent dirs (`1`–`5` open one); `Cmd+R` / `:Recent` is the full picker with the start dir pinned as a special top entry
  marked `(current)`. Esc keeps you in an empty buffer.
- `:Recent` / `Cmd+R` — same picker any time; picking a dir switches the workspace.
- Opening a plain file remembers its project (nearest ancestor with `.git`).
- The list lives in `~/.local/state/nvim/recent-dirs.json` — delete it to start over;
  dirs that no longer exist drop out of the picker automatically.

## Filetype detection

| File | Detected as | Gets |
|---|---|---|
| `.gitlab-ci.yml`, `.gitlab/ci/*.yml` | `yaml.gitlab` | schema validation + gitlab-ci-ls (job refs, includes) |
| `templates/*.yaml` inside a chart | `helm` | helm_ls (template-aware) |
| `values*.yaml` inside a chart | `yaml.helm-values` | helm_ls |
| `playbooks/`, `roles/*/tasks/`, `group_vars/`… | `yaml.ansible` | ansiblels + ansible-lint |
| `compose.yaml`, `docker-compose.yml` | `yaml.docker-compose` | compose server |
| `k8s/`, `manifests/`, `kubernetes/` folders | yaml | Kubernetes schema |

Anything else: put a modeline on the first line, e.g. `# vim: ft=yaml.ansible`.

ArgoCD and other CRDs don't have a schema the YAML server can guess. Add this at the top of the file:

```yaml
# yaml-language-server: $schema=https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/argoproj.io/application_v1alpha1.json
```

(Same pattern for `applicationset_v1alpha1.json`, cert-manager, external-secrets, etc. from that catalog.)

## Commands

`:Recent` recent projects picker · `:NeoCodeInstall` install servers · `:FormatToggle` format on save on/off, remembered (YAML and markdown are never auto-formatted) · `:Settings` settings · `:Ln` toggle line-number style ·
`:DiffviewOpen` all changes side by side · `:DiffviewFileHistory %` file history ·
`:lua vim.pack.update()` update plugins · `:Mason` manage servers · `:checkhealth` diagnose.
