#!/bin/bash
# Nightfall's icon in SteamVR's dashboard bar: keeps its helper running.
#   icon-service.sh on     set up and start the watcher (a systemd user service
#                          that starts with the headset's session)
#   icon-service.sh off    stop it and take the icon out of SteamVR
#                          (exits 0 if SteamVR was told, 1 if it wasn't running)
#   icon-service.sh watch  what the service runs
# SteamVR is asked to start the helper with itself, but after a SteamVR
# restart the icon may not come back. This watcher doesn't depend on
# SteamVR remembering: whenever SteamVR is running and the helper isn't, it
# starts the helper. The helper allows only one copy of itself.
set -u
OV="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"   # <install>/overlay
ROOT="$(dirname "$OV")"
HELPER="$OV/nightfall-overlay"
UNIT="nightfall-dashboard-icon-watch.service"
UNIT_FILE="$HOME/.config/systemd/user/$UNIT"
RT="/run/user/$(id -u)"
sysd() { XDG_RUNTIME_DIR="$RT" DBUS_SESSION_BUS_ADDRESS="unix:path=$RT/bus" systemctl --user "$@"; }
wanted() { [ "$(head -n 1 "$ROOT/dashboard-icon" 2>/dev/null)" = yes ]; }

case "${1:-}" in
watch)
    # SteamVR running when the watcher starts (an install, a "yes" in
    # dashboard-icon.sh): the helper at once. SteamVR seen starting later:
    # a few seconds first, to let it finish starting.
    first=true
    while wanted && [ -x "$HELPER" ]; do
        if pgrep -u "$(id -u)" -x vrserver >/dev/null 2>&1 \
                && ! pgrep -u "$(id -u)" -x nightfall-overl >/dev/null 2>&1; then
            $first || sleep 5
            "$HELPER"
            sleep 5
        fi
        first=false
        sleep 5
    done
    ;;
on)
    [ -x "$HELPER" ] || exit 1
    mkdir -p "$(dirname "$UNIT_FILE")"
    cat > "$UNIT_FILE" <<UNITEOF
[Unit]
Description=Nightfall's icon in SteamVR's dashboard bar

[Service]
ExecStart="$OV/icon-service.sh" watch
Restart=no

[Install]
WantedBy=default.target
UNITEOF
    sysd daemon-reload >/dev/null 2>&1
    sysd enable "$UNIT" >/dev/null 2>&1
    sysd restart "$UNIT" >/dev/null 2>&1
    ;;
off)
    if [ -f "$UNIT_FILE" ]; then
        sysd disable --now "$UNIT" >/dev/null 2>&1
        rm -f "$UNIT_FILE"
        sysd daemon-reload >/dev/null 2>&1
    fi
    pkill -u "$(id -u)" -x nightfall-overl >/dev/null 2>&1 && sleep 0.5
    if [ -x "$HELPER" ] && timeout 10 "$HELPER" --unregister >/dev/null 2>&1; then
        rm -f "$OV/nightfall.vrmanifest"
        exit 0
    fi
    exit 1
    ;;
*)
    echo "usage: $0 on|off|watch" >&2
    exit 2
    ;;
esac
