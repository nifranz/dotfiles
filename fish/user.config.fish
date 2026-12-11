source ~/.dotfiles/fish/aliases.fish
source ~/.dotfiles/fish/paths.fish
source ~/.dotfiles/fish/exports.fish
source ~/.dotfiles/fish/keybinds.fish

# Source functions folder
set function_dir "$HOME/.dotfiles/fish/functions"

if test -d $function_dir
    for f in (ls $function_dir/*.fish)
        source $f
    end
end

# -------------
#    TIDE
# -------------
export tide_git_icon=''
set -U tide_secrets_icon \uf023     # Nerd Font lock icon
set -U tide_secrets_color yellow
set -U tide_secrets_bg_color normal # pick a color if you use the rainbow style

if status is-interactive
    and not set -q VSCODE
    and not set -q TMUX
    and type -q tmux

    if tmux has-session 2>/dev/null
	    #        exec tmux attach
    else
	    #    exec tmux new
    end
end
set -U fish_greeting
set -U fish_greeting 'Hello, Worlds!'

# set ctrl-del and cmd-del to backward-kill
bind ctrl-_ backward-kill-path-component # hex code: 0x1f
bind ctrl-\] backward-kill-line # hex code: 0x1d

