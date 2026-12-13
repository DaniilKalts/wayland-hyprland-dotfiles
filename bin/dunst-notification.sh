#!/usr/bin/env bash
# Waybar's notification module: how many notifications wait while dunst is paused, and the pause state.
# Prints one line now and another whenever dunst reports a change on D-Bus, so Waybar never polls.

status() {
    local count paused text="" class="none"
    { read -r _ count; read -r _ paused; } < <(busctl --user get-property org.freedesktop.Notifications \
        /org/freedesktop/Notifications org.dunstproject.cmd0 waitingLength paused 2>/dev/null)

    if (( ${count:-0} > 0 )); then
        text="$count"
        class="notification"
    fi
    [[ "${paused:-}" == true ]] && class="dnd-$class"

    printf '{"text":"%s","class":"%s"}\n' "$text" "$class"
}

# dunst signals PropertiesChanged when "paused" or "waitingLength" change;
# NameOwnerChanged covers dunst starting or restarting.
exec {events}< <(exec dbus-monitor --session \
    "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',path='/org/freedesktop/Notifications'" \
    "type='signal',interface='org.freedesktop.DBus',member='NameOwnerChanged',arg0='org.freedesktop.Notifications'" \
    2>/dev/null)
monitor=$!
trap 'kill "$monitor" 2>/dev/null' EXIT

status
while IFS= read -r line <&"$events"; do
    case "$line" in
        *'string "paused"'* | *'string "waitingLength"'* | *member=NameOwnerChanged*) status ;;
    esac
done
