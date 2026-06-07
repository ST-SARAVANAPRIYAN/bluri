#!/usr/bin/env bash
# niri-blur-ctrl: Interactive TUI
# Powered by gum

CORE_SCRIPT="$HOME/projects/niri-blur-ctrl/niri-blur-ctrl.sh"
SETTINGS="$HOME/.config/niri-blur-ctrl/settings.json"

get_val() { jq -r ".$1" "$SETTINGS"; }

while true; do
    clear
    MODE=$(get_val "mode")
    ACTIVE=$(get_val "active_opacity")
    INACTIVE=$(get_val "inactive_opacity")
    
    gum style \
        --foreground 212 --border-foreground 212 --border double \
        --align center --width 50 --margin "1 2" --padding "1 2" \
        "NIRI BLUR CONTROLLER" "Status: ${MODE^^} | ${ACTIVE}/${INACTIVE}"

    CHOICE=$(gum choose \
        "Toggle: ON" \
        "Toggle: OFF" \
        "Toggle: AUTO" \
        "Set Active Opacity" \
        "Set Inactive Opacity" \
        "App Management" \
        "Sync & Refresh" \
        "Quit")

    case "$CHOICE" in
        "Toggle: ON")  $CORE_SCRIPT on ;;
        "Toggle: OFF") $CORE_SCRIPT off ;;
        "Toggle: AUTO") $CORE_SCRIPT auto ;;
        
        "Set Active Opacity")
            VAL=$(gum input --placeholder "Value (0.1 - 1.0)" --value "$ACTIVE")
            [[ -n "$VAL" ]] && $CORE_SCRIPT set active_opacity "$VAL"
            ;;
            
        "Set Inactive Opacity")
            VAL=$(gum input --placeholder "Value (0.1 - 1.0)" --value "$INACTIVE")
            [[ -n "$VAL" ]] && $CORE_SCRIPT set inactive_opacity "$VAL"
            ;;

        "App Management")
            APP_CHOICE=$(gum choose "Exclude an App" "Include an App" "Clear All Lists" "Back")
            case "$APP_CHOICE" in
                "Exclude an App")
                    APP=$(gum input --placeholder "app-id (e.g. firefox)")
                    [[ -n "$APP" ]] && $CORE_SCRIPT exclude "$APP"
                    ;;
                "Include an App")
                    APP=$(gum input --placeholder "app-id (e.g. kitty)")
                    [[ -n "$APP" ]] && jq ".included_apps += [\"$APP\"]" "$SETTINGS" > "$SETTINGS.tmp" && mv "$SETTINGS.tmp" "$SETTINGS" && $CORE_SCRIPT sync
                    ;;
                "Clear All Lists")
                    jq '.excluded_apps = [] | .included_apps = []' "$SETTINGS" > "$SETTINGS.tmp" && mv "$SETTINGS.tmp" "$SETTINGS" && $CORE_SCRIPT sync
                    ;;
            esac
            ;;

        "Sync & Refresh") $CORE_SCRIPT sync ;;
        "Quit") exit 0 ;;
    esac
done
