function secret_list --description 'List vars loaded with secret_load (masked; -d/--display to show values)'
    argparse d/display -- $argv; or return
    __secrets_sync
    for v in $__secret_vars
        set -l val $$v
        if not set -q _flag_display
            set val (string sub -l 4 -- "$val")'********'
        end
        printf '%s=%s\n' $v "$val"
    end
end
