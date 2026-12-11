function secret_load --description 'Load a file into a session-global var (CR/LF stripped, one trailing / removed)'
    if test (count $argv) -lt 1; or contains -- $argv[1] -h --help
        echo 'usage: secret_load NAME [FILE]    (FILE defaults to ./NAME)' >&2
        return 1
    end
    set -l name $argv[1]
    set -l file $name
    set -q argv[2]; and set file $argv[2]

    if not string match -qr '^[A-Za-z_][A-Za-z0-9_]*$' -- $name
        echo "secret_load: invalid variable name: $name" >&2
        return 1
    end
    if not test -f $file -a -r $file
        echo "secret_load: cannot read file: $file" >&2
        return 1
    end

    # == tr -d '\r\n' < FILE ; ${VAR%/}
    set -l val (string replace -a \r '' < $file | string join '')
    set val (string replace -r '/$' '' -- "$val")

    # global, NOT exported: visible everywhere in this shell, invisible to child processes
    set -g $name "$val"

    contains -- $name $__secret_vars; or set -g __secret_vars $__secret_vars $name
    __secrets_sync
end
