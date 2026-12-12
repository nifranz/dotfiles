# Minimal DevOps Neovim config

Two files, 9 plugins, Neovim 0.12+ (uses the built-in `vim.pack`, so there's no plugin manager to install).

```
~/.config/nvim/
├── init.lua          everything except the git panel
└── lua/gitpanel.lua  the multi-repo "Source Control" panel
```

## Setup (macOS)

```sh
brew install neovim git ripgrep fd fzf tree-sitter-cli node
pipx install ansible-lint            # optional, used by the Ansible server
mkdir -p ~/.config/nvim/lua
cp init.lua ~/.config/nvim/ && cp gitpanel.lua ~/.config/nvim/lua/
nvim          # first start: confirm installing plugins; parsers then compile in the background
:DevopsInstall   # installs all language servers via Mason, then :restart
```

`tree-sitter-cli` and a C compiler (Xcode CLT) are needed because the parsers are compiled locally.
Servers that aren't installed are just skipped, so you can drop any you don't need from `:DevopsInstall`.

## Ghostty

Make Ghostty pass these Cmd keys to Neovim instead of handling them itself:
`cmd+1…9, cmd+b, cmd+p, cmd+shift+p, cmd+shift+f, cmd+shift+e, cmd+shift+g, cmd+shift+o,
cmd+shift+m, cmd+shift+v, cmd+s, cmd+w, cmd+e, cmd+t, cmd+., cmd+/`.
Leave `cmd+c` / `cmd+v` to Ghostty; the clipboard is shared with Neovim anyway.

## Shortcuts

| Key | Action |
|---|---|
| Cmd+1…9 | Go to buffer N (numbers shown in the top bar) |
| Cmd+W / Cmd+S | Close buffer / save |
| Cmd+B | Sidebar: opens + focuses the file tree; closes it only when focus is already there |
| Cmd+Shift+E / Cmd+Shift+G | Focus file tree / git changes |
| Cmd+P | Find file |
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
| `<Space>hp` `hs` `hr` `hd` | Preview / stage / reset hunk, diff file vs HEAD |

Built-in Neovim LSP keys also work: `grr` references, `gri` implementation, `]d` `[d` next/previous diagnostic.

**Git changes panel** (lists every repo under the folder you started `nvim` in, up to 4 levels deep):
`Enter` open with side-by-side diff vs HEAD, `o` open only, `s` stage, `u` unstage, `r` refresh, `q` close.

**File tree** (nvim-tree): `l` open/expand, `h` collapse/close, `a` new file/folder, `r` rename, `d` delete, `c`/`p` copy/paste, `g?` help. The selected row gets a VS Code style background highlight and no caret cursor.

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

`:DevopsInstall` install servers · `:FormatToggle` format on save on/off (YAML and markdown are never auto-formatted) ·
`:lua vim.pack.update()` update plugins · `:Mason` manage servers · `:checkhealth` diagnose.
