#!/usr/bin/env bash
# Minimal weather fetcher for Quickshell
# Outputs: ICON|TEMP|CONDITION
# Catppuccin / Nerd Font icons

DATA=$(curl -s --connect-timeout 4 --max-time 6 "wttr.in/?format=%C|%t")

if [ -z "$DATA" ] || [[ "$DATA" =~ "Unknown" ]] || [[ "$DATA" =~ "500" ]] || [[ "$DATA" =~ "html" ]]; then
    # In case of network failure, keep previous or display offline
    echo "󰖐|--°C|Unavailable"
    exit 0
fi

CONDITION=$(echo "$DATA" | cut -d'|' -f1 | sed 's/^[ \t]*//;s/[ \t]*$//')
TEMP=$(echo "$DATA" | cut -d'|' -f2 | tr -d '+' | sed 's/^[ \t]*//;s/[ \t]*$//')

# Map condition to Nerd Font weather icon
LOWER=$(echo "$CONDITION" | tr '[:upper:]' '[:lower:]')

case "$LOWER" in
    *clear*|*sunny*)
        ICON="󰖙" ;;
    *partly*cloudy*)
        ICON="󰖕" ;;
    *cloudy*|*overcast*)
        ICON="󰖐" ;;
    *fog*|*mist*|*haze*)
        ICON="󰖑" ;;
    *rain*|*drizzle*|*shower*)
        ICON="󰖖" ;;
    *thunder*|*storm*)
        ICON="󰖓" ;;
    *snow*|*flurries*|*ice*|*sleet*)
        ICON="󰖘" ;;
    *)
        ICON="󰖐" ;;
esac

echo "${ICON}|${TEMP}|${CONDITION}"
