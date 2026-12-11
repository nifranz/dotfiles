# Keep the tide count correct if a secret var is erased with `set -e`
function __secrets_on_prompt --on-event fish_prompt
    set -q __secret_vars[1]; and __secrets_sync
end

