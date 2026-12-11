function __secrets_sync --description 'Drop erased secret vars and refresh the prompt count'
    set -l keep
    for v in $__secret_vars
        set -q $v; and set -a keep $v
    end
    set -g __secret_vars $keep
    # Only the COUNT is exported: tide renders the prompt in a child fish process,
    # which cannot see non-exported globals.
    set -gx _tide_secret_count (count $keep)
end
