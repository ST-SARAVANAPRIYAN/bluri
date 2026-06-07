#!/usr/bin/env bash
# niri-blur-ctrl: Core logic and CLI
# Lightweight blur controller for Niri compositor

CONF_DIR="$HOME/.config/niri-blur-ctrl"
SETTINGS="$CONF_DIR/settings.json"
NIRI_BLUR_FILE="$HOME/.config/niri/config.d/00-blur.kdl"

# Ensure jq is installed
if ! command -v jq >/dev/null 2>&1; then
    echo "Error: jq is required."
    exit 1
fi

# Load settings
get_setting() {
    jq -r ".$1" "$SETTINGS"
}

# Sets a setting. Automatically handles strings vs numbers/booleans for jq.
set_setting() {
    local key="$1"
    local val="$2"
    local tmp=$(mktemp)
    
    # Check if value should be a string in JSON
    if [[ "$val" =~ ^[0-9.]+$ ]] || [[ "$val" == "true" ]] || [[ "$val" == "false" ]]; then
        jq ".$key = $val" "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
    else
        jq ".$key = \"$val\"" "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
    fi
}

get_ac_status() {
    for mains in /sys/class/power_supply/*; do
        [[ -f "$mains/type" ]] && [[ "$(cat "$mains/type")" == "Mains" ]] || continue
        if [[ -f "$mains/online" ]] && [[ "$(cat "$mains/online")" == "1" ]]; then
            echo "on"
            return
        fi
    done
    echo "off"
}

# --- Generation Logic ---
generate_config() {
    local mode=$(get_setting "mode")
    local active_opacity=$(get_setting "active_opacity")
    local inactive_opacity=$(get_setting "inactive_opacity")
    local xray=$(get_setting "xray")
    local ac=$(get_ac_status)
    
    local blur="true"
    
    # Handle OFF and AUTO modes
    if [[ "$mode" == "off" ]]; then
        blur="false"
        active_opacity=1.0
        inactive_opacity=1.0
    elif [[ "$mode" == "auto" ]] && [[ "$ac" == "off" ]]; then
        blur="false"
        active_opacity=1.0
        inactive_opacity=1.0
    fi

    # Read arrays safely
    local excluded=$(jq -r '.excluded_apps[]' "$SETTINGS")
    local included=$(jq -r '.included_apps[]' "$SETTINGS")

    # Build config in memory
    local config=""
    config="// niri-blur-ctrl auto-generated config"$'\n'
    config+="// Mode: $mode | Power: $ac"$'\n\n'

    # 1. Base Blur Rule (Global or Included)
    if [[ -z "$included" ]]; then
        # Global blur
        config+="window-rule {"$'\n'
        config+="    background-effect {"$'\n'
        config+="        blur $blur"$'\n'
        config+="        xray $xray"$'\n'
        config+="    }"$'\n'
        config+="}"$'\n\n'
    else
        # Specific apps only
        for app in $included; do
            config+="window-rule {"$'\n'
            config+="    match app-id=\"$app\""$'\n'
            config+="    background-effect {"$'\n'
            config+="        blur $blur"$'\n'
            config+="        xray $xray"$'\n'
            config+="    }"$'\n'
            config+="}"$'\n'
        done
        config+=$'\n'
    fi

    # 2. Exclude specific apps (Force solid)
    for app in $excluded; do
        config+="window-rule {"$'\n'
        config+="    match app-id=\"$app\""$'\n'
        config+="    opacity 1.0"$'\n'
        config+="    background-effect {"$'\n'
        config+="        blur false"$'\n'
        config+="    }"$'\n'
        config+="}"$'\n'
    done

    # 3. Global Opacity Transitions
    config+="window-rule {"$'\n'
    config+="    match is-active=true"$'\n'
    config+="    opacity $active_opacity"$'\n'
    config+="}"$'\n\n'
    
    config+="window-rule {"$'\n'
    config+="    match is-active=false"$'\n'
    config+="    opacity $inactive_opacity"$'\n'
    config+="}"$'\n\n'

    # 4. Layer rule for launcher
    config+="layer-rule {"$'\n'
    config+="    match namespace=\"^launcher$\""$'\n'
    config+="    background-effect {"$'\n'
    config+="        blur $blur"$'\n'
    config+="    }"$'\n'
    config+="}"$'\n'

    # Atomic write to Niri config
    echo "$config" > "$NIRI_BLUR_FILE"
}

# --- CLI Interface ---
usage() {
    echo "niri-blur-ctrl: Control Niri blur effects"
    echo ""
    echo "Usage: niri-blur-ctrl [command]"
    echo ""
    echo "Commands:"
    echo "  on              Enable blur"
    echo "  off             Disable blur"
    echo "  auto            Sync blur with charging status"
    echo "  status          Show current status"
    echo "  set [key] [val] Set a specific value (e.g., active_opacity 0.9)"
    echo "  exclude [app]   Disable blur for specific app"
    echo "  include [app]   Enable blur for specific app"
    echo "  clear           Clear app lists (back to global)"
    echo "  tui             Launch interactive TUI"
    echo "  sync            Trigger a refresh"
}

case "$1" in
    on|off|auto)
        set_setting "mode" "$1"
        generate_config
        echo "Mode set to ${1^^}"
        ;;
    status)
        echo "--- Niri Blur Status ---"
        echo "Configured Mode:  $(get_setting 'mode' | tr '[:lower:]' '[:upper:]')"
        echo "Active Opacity:   $(get_setting 'active_opacity')"
        echo "Inactive Opacity: $(get_setting 'inactive_opacity')"
        echo "Power Source:     $(get_ac_status | tr '[:lower:]' '[:upper:]')"
        ;;
    set)
        if [[ -z "$2" ]] || [[ -z "$3" ]]; then
            echo "Usage: niri-blur-ctrl set [key] [val]"
            exit 1
        fi
        set_setting "$2" "$3"
        generate_config
        echo "Set $2 to $3"
        ;;
    exclude)
        [[ -z "$2" ]] && echo "Usage: niri-blur-ctrl exclude [app-id]" && exit 1
        tmp=$(mktemp)
        jq ".excluded_apps += [\"$2\"] | .excluded_apps |= unique" "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
        generate_config
        echo "Excluded $2"
        ;;
    include)
        [[ -z "$2" ]] && echo "Usage: niri-blur-ctrl include [app-id]" && exit 1
        tmp=$(mktemp)
        jq ".included_apps += [\"$2\"] | .included_apps |= unique" "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
        generate_config
        echo "Included $2"
        ;;
    clear)
        tmp=$(mktemp)
        jq '.excluded_apps = [] | .included_apps = []' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
        generate_config
        echo "App lists cleared."
        ;;
    sync)
        generate_config
        echo "Synchronized."
        ;;
    tui)
        ~/projects/niri-blur-ctrl/tui.sh
        ;;
    *)
        usage
        ;;
esac
