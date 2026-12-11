function _tide_item_secrets
    if set -q _tide_secret_count[1]; and test "$_tide_secret_count" -gt 0 2>/dev/null
        _tide_print_item secrets $tide_secrets_icon' ' $_tide_secret_count
    end
    return 0
end

