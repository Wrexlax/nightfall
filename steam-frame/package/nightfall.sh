#!/bin/bash
# Nightfall native launcher for the Steam Frame (add this file as a non-Steam game).
# Based on Moonlight XR for Frame's launcher (GPLv3).
HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
mkdir -p "$HERE/logs"
# Run outside Steam's launch tree. Steam treats any window from
# the process tree of a game it started as a flat game: it mirrors Nightfall's
# ordinary window as a "desktopgame" overlay in its flat-game room, and with
# the SteamOS desktop open behind such a window the headset's volume buttons
# run on. The original Nightfall's Steam Frame launcher
# (tB0nE/nightfall, tools/steam_frame/launch-from-steam.sh) avoids the
# overlay by starting the app as its own systemd user unit; this does the
# same with this launcher: it starts itself again inside a unit, with the
# environment it was given, waits for it so Steam shows the game as running,
# and stops the unit when Steam stops the game. A file named
# "launch-inside-steam" in this folder switches it off; if the unit cannot be
# started, Nightfall runs as before.
UNIT="nightfall-frame"
if [ -z "$NIGHTFALL_IN_UNIT" ] && [ ! -e "$HERE/launch-inside-steam" ] && command -v systemd-run >/dev/null 2>&1; then
    RT="/run/user/$(id -u)"
    sd() { XDG_RUNTIME_DIR="$RT" DBUS_SESSION_BUS_ADDRESS="unix:path=$RT/bus" "$@"; }
    ENVF="$HERE/logs/launch-env.sh"
    MARK="$HERE/logs/unit-started"
    rm -f "$MARK"
    ( umask 077; export -p >"$ENVF" )
    sd systemctl --user stop "$UNIT" 2>/dev/null
    sd systemctl --user reset-failed "$UNIT" 2>/dev/null
    trap 'sd systemctl --user stop "$UNIT" 2>/dev/null' INT TERM HUP EXIT
    # KillMode=mixed: when Steam stops the game, only this script
    # inside the unit is told to stop (not Nightfall and the log writer
    # with it), so it can stop Nightfall itself and write how the run ended;
    # whatever is left after 15 s is stopped outright.
    sd systemd-run --user --unit="$UNIT" --collect --wait --quiet -p WorkingDirectory="$HERE" \
        -p KillMode=mixed -p TimeoutStopSec=20 \
        -E NIGHTFALL_IN_UNIT=1 -E NIGHTFALL_LAUNCHER_PID=$$ -E NIGHTFALL_ENV_FILE="$ENVF" \
        /bin/bash "$HERE/nightfall.sh" "$@" 2>"$HERE/logs/unit-error.txt"
    CODE=$?
    rm -f "$ENVF"
    if [ -e "$MARK" ]; then
        trap - INT TERM HUP EXIT
        exit "$CODE"
    fi
    # The unit never ran: carry on below, inside Steam's tree, as before.
    trap - INT TERM HUP EXIT
    LAUNCH_NOTE="inside Steam's launch tree: the unit could not be started ($(head -c 300 "$HERE/logs/unit-error.txt" 2>/dev/null | tr '\n' ' '))"
elif [ -n "$NIGHTFALL_IN_UNIT" ]; then
    # Inside the unit: take the environment Steam gave the launcher, then
    # watch for the launcher going away (Steam stopping the game).
    if [ -n "$NIGHTFALL_ENV_FILE" ] && [ -f "$NIGHTFALL_ENV_FILE" ]; then
        KEEP_PID="$NIGHTFALL_LAUNCHER_PID"
        . "$NIGHTFALL_ENV_FILE"
        rm -f "$NIGHTFALL_ENV_FILE"
        export NIGHTFALL_IN_UNIT=1 NIGHTFALL_LAUNCHER_PID="$KEEP_PID"
        unset NIGHTFALL_ENV_FILE
    fi
    : >"$HERE/logs/unit-started"
    if [ -n "$NIGHTFALL_LAUNCHER_PID" ] && [ -z "$NIGHTFALL_WATCHED" ]; then
        export NIGHTFALL_WATCHED=1
        ( while kill -0 "$NIGHTFALL_LAUNCHER_PID" 2>/dev/null; do sleep 1; done
          XDG_RUNTIME_DIR="/run/user/$(id -u)" systemctl --user stop "$UNIT" 2>/dev/null ) &
    fi
    LAUNCH_NOTE="outside Steam's launch tree (systemd user unit $UNIT)"
else
    LAUNCH_NOTE="inside Steam's launch tree (switched off by the launch-inside-steam file, or no systemd-run)"
fi
# The library entry's app id, as Steam started us with it. The dashboard icon
# starts Nightfall by it; .steam_entry is otherwise only written when the
# installer adds the entry, so an install that found the entry already there
# (from an earlier build) wouldn't have it.
case "${SteamAppId:-}" in
    ""|*[!0-9]*|0) ;;
    *) [ "$(head -n 1 "$HERE/.steam_entry" 2>/dev/null)" = "$SteamAppId" ] || printf '%s\n' "$SteamAppId" > "$HERE/.steam_entry" ;;
esac
# Nightfall's icon in SteamVR's dashboard bar (the installer's question, kept
# in the file "dashboard-icon"). overlay/icon-service.sh keeps its helper
# running whenever SteamVR runs, as a user service; set up here too if it
# isn't (an older install, or a removed service). Switched
# off, the icon is taken out of SteamVR again, once.
ICON_SERVICE="$HERE/overlay/icon-service.sh"
if [ -x "$HERE/overlay/nightfall-overlay" ] && [ -f "$ICON_SERVICE" ]; then
    if [ "$(head -n 1 "$HERE/dashboard-icon" 2>/dev/null)" = yes ]; then
        XDG_RUNTIME_DIR="/run/user/$(id -u)" systemctl --user is-active --quiet nightfall-dashboard-icon-watch.service 2>/dev/null \
            || ( bash "$ICON_SERVICE" on >/dev/null 2>&1 & )
    elif [ -f "$HERE/overlay/nightfall.vrmanifest" ]; then
        ( sleep 5; bash "$ICON_SERVICE" off >/dev/null 2>&1 ) &
    fi
fi
# Nightfall's settings folder: this port's own (override.cfg says why); older
# builds used the one the original Nightfall's Steam Frame build uses too. The first start after updating carries the
# earlier settings over, once, and only if this port wrote them: its own
# options all begin with "frame_", and the original's build writes none. The
# old folder is left as it is.
DATA="${XDG_DATA_HOME:-$HOME/.local/share}/NightfallFrame"
OLD_DATA="${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/Nightfall"
CARRIED=""
if [ ! -e "$DATA" ] && [ -f "$OLD_DATA/app_state.cfg" ] && grep -q '^frame_' "$OLD_DATA/app_state.cfg"; then
    rm -rf "$DATA.partial"
    if mkdir -p "$DATA.partial" && cp -a "$OLD_DATA/." "$DATA.partial/" \
            && rm -rf "$DATA.partial/logs" "$DATA.partial/shader_cache" "$DATA.partial/vulkan" \
            && mv "$DATA.partial" "$DATA"; then
        CARRIED="settings carried over from $OLD_DATA"
    else
        rm -rf "$DATA.partial"
        CARRIED="could not carry the settings over from $OLD_DATA; starting with new ones"
    fi
fi
# Godot's own log copies, written there by builds before Godot's file
# logging was turned off (override.cfg): removed, so Logging Off keeps
# nothing of a run.
rm -f "$DATA"/logs/godot*.log 2>/dev/null
rmdir "$DATA/logs" 2>/dev/null
# The launcher needs two of the saved settings before Nightfall runs.
CFG=""
[ -f "$DATA/app_state.cfg" ] && CFG="$DATA/app_state.cfg"
# Advanced Settings > Logging, as saved. Off: no log of the run, no copy in
# Downloads, no audio snapshot, and Nightfall is told to write none of its
# own (NIGHTFALL_LOGGING). Off on a new install (nothing saved yet); on for
# an install from before the option existed, which has no line for it. A
# file named "logging-on" in this folder turns it on whatever is saved, for
# when Nightfall doesn't get far enough to show its menu.
LOGGING=1
if [ -z "$CFG" ]; then
    LOGGING=0
elif [ "$(sed -n 's/^frame_logging=\(true\|false\).*/\1/p' "$CFG" | head -n 1)" = "false" ]; then
    LOGGING=0
fi
[ -e "$HERE/logging-on" ] && LOGGING=1
export NIGHTFALL_LOGGING=$LOGGING
rm -f "$HERE/logs/last-exit"
STARTED="$(date -Is)"
LOG="$HERE/logs/nightfall-$(date +%Y%m%d-%H%M%S).log"
if [ "$LOGGING" = 1 ]; then
    # keep the newest 10 run logs
    ls -1t "$HERE"/logs/nightfall-*.log 2>/dev/null | tail -n +10 | xargs -r rm -f
    ln -sfn "$LOG" "$HERE/nightfall-console.log"
fi
# Steam injects GL overrides meant for games; they break Mesa for native apps.
unset MESA_GL_VERSION_OVERRIDE MESA_GLSL_VERSION_OVERRIDE
# Use the host's libraries, not Steam's runtime.
unset LD_LIBRARY_PATH
# The Gamescope WSI layer pops an error for the (unused) desktop window; the
# VR view goes through OpenXR swapchains, so keep the layer out of this app.
export ENABLE_GAMESCOPE_WSI=0
# Point at SteamVR's OpenXR runtime only if the default lookup would fail.
if [ ! -e "$HOME/.config/openxr/1/active_runtime.json" ] && [ -e /opt/steamvr/steamxr_linuxarm64.json ]; then
    export XR_RUNTIME_JSON=/opt/steamvr/steamxr_linuxarm64.json
fi
cd "$HERE" || exit 1
# Audio routing snapshot (diagnostics): which PipeWire nodes exist while
# Nightfall runs, so we can see whether SteamOS's spatializer is in the path.
AUDLOG="$HERE/logs/audio-nodes-$(date +%Y%m%d-%H%M%S).txt"
ls -1t "$HERE"/logs/audio-nodes-*.txt 2>/dev/null | tail -n +5 | xargs -r rm -f
[ "$LOGGING" = 1 ] && (
    for t in 45 90 150; do
        sleep $((t - ${prev:-0})); prev=$t
        {
            echo "===== $(date -Is) (+${t}s)"
            command -v wpctl >/dev/null && wpctl status 2>&1 | sed -n '/Audio/,/Video/p'
            command -v pw-cli >/dev/null && pw-cli ls Node 2>&1 | grep -E "^\s*id |node.name|node.description|media.class|application.name|application.process.id|target.object"
            command -v pactl >/dev/null && pactl list sink-inputs 2>&1 | grep -E "Sink Input|Sink:|application.name|node.name|application.process.id"
        } >>"$AUDLOG" 2>&1
    done
) &
chmod +x ./Nightfall.arm64 2>/dev/null
# A copy of this run's log in Downloads, easy to attach, and cleaned for
# sharing: network addresses, device ids, keys and names are masked on the
# way (share_log.py says exactly what). The log in logs/ stays as written.
# The copy is kept up to date every 20 seconds while Nightfall runs: made
# only at exit, it would be the previous run's whenever a log was fetched
# with Nightfall still open. It is a separate
# file because the ones in logs/ can fail to upload while still being written.
SHARE="$HOME/Downloads/Nightfall-logs"
COPIER=""
if [ "$LOGGING" != 1 ]; then
    : # nothing is put in Downloads; what is there from earlier runs stays
elif ! mkdir -p "$SHARE"; then
    :
elif command -v python3 >/dev/null 2>&1; then
    # The copy under the run's own name is written as the run goes too; made
    # only at exit, it would be lost when a run is ended from outside.
    python3 -I "$HERE/share_log.py" follow "$LOG" "$SHARE/nightfall-latest.log" "$SHARE/$(basename "$LOG")" &
    COPIER=$!
else
    # Nothing is put in Downloads rather than an uncleaned log.
    echo "No log copy for sharing this run: python3 is missing (share_log.py needs it). The log itself is in $HERE/logs/." >"$SHARE/nightfall-latest.log"
fi
# How the graphics driver (Mesa Turnip) draws the 3D scene. It has a tiled
# mode and a direct one. Foveated rendering only works tiled; without
# foveation, tiled costs Nightfall's scene about twice the time. So unless Advanced > Foveation is on, ask for direct
# drawing. (Godot's official engine ended up there by accident; the package's
# engine, steam-frame/engine/, lets the driver choose.)
# The driver takes its debug switches from a file it keeps re-reading
# (TU_DEBUG_FILE; "sysmem" is the switch for direct drawing), so the choice
# can follow the Foveation option while Nightfall runs: written here from the
# saved setting, rewritten by Nightfall when the option changes. SteamVR
# points every app at one shared file; Nightfall gets its own.
FOVEATION=0
SETTINGS_READ="no saved settings found"
if [ -n "$CFG" ]; then
    FOVEATION="$(sed -n 's/^frame_foveation=\([0-9]\).*/\1/p' "$CFG" | head -n 1)"
    # Foveation is a Legacy option: while Advanced > Legacy Options is Hidden
    # it acts as Off, whatever was saved.
    if [ "$(sed -n 's/^frame_legacy_shown=\(true\).*/\1/p' "$CFG" | head -n 1)" != "true" ]; then
        FOVEATION=0
    fi
    SETTINGS_READ="read from $CFG"
fi
STEAM_TU_DEBUG_FILE="${TU_DEBUG_FILE:-}"
# For [STALL]: what SteamVR's own switch file says when frames are lost.
export NIGHTFALL_STEAMVR_TU_DEBUG_FILE="$STEAM_TU_DEBUG_FILE"
export NIGHTFALL_TU_DEBUG_FILE="$HERE/logs/turnip-debug.txt"
export TU_DEBUG_FILE="$NIGHTFALL_TU_DEBUG_FILE"
case "$FOVEATION" in
    1|2|3) : >"$TU_DEBUG_FILE"
           DRAW_MODE="foveation level $FOVEATION saved: the driver chooses how to draw (tiled, which foveation needs)" ;;
    *)     printf 'sysmem' >"$TU_DEBUG_FILE"
           DRAW_MODE="foveation off: direct drawing asked for (sysmem)" ;;
esac
# Wi-Fi power saving. With it on, the headset's Wi-Fi stopped carrying
# any traffic for 75-95 s a second or so after each stream ended: still
# connected, strong signal, yet even the router went unanswered. With it
# off, ten disconnects and reconnects in a row all worked in tests.
# It is switched off on the Wi-Fi chip while Nightfall runs and put back
# afterwards, with sudo: first "sudo -n" (never asks; works where the
# user gave the permission, wifi-power-permission.sh), then, only where
# the user has no password (SteamOS's default), sudo with no terminal. Where neither works it is left alone, and
# Nightfall says so once (NIGHTFALL_WIFI_POWER).
WIFI_IF=wlan0
WIFI_PS_HOW=""
WIFI_PS_NOTE=""
wifi_ps() { iw dev "$WIFI_IF" get power_save 2>/dev/null | awk '{print $3}'; }
wifi_ps_set() {   # wifi_ps_set on|off <how: n|plain>
    if [ "$2" = n ]; then
        timeout 5 sudo -n /usr/bin/iw dev "$WIFI_IF" set power_save "$1" </dev/null >/dev/null 2>&1
    else
        timeout 5 setsid -w sudo /usr/bin/iw dev "$WIFI_IF" set power_save "$1" </dev/null >/dev/null 2>&1
    fi
}
wifi_power_off() {
    export NIGHTFALL_WIFI_POWER=unknown
    # For Nightfall's own root command (taking an out-of-reach adapter off the
    # adapter network, see main.gd _adapter_drop): plain sudo where no password
    # is set, sudo -n (a permission rule) where one is.
    case "$(passwd -S 2>/dev/null | awk '{print $2}')" in
        P|PS|L|LK) export NIGHTFALL_SUDO_HOW=n ;;
        *) export NIGHTFALL_SUDO_HOW=plain ;;
    esac
    if ! command -v iw >/dev/null 2>&1; then
        WIFI_PS_NOTE="iw not found; Wi-Fi power saving left as it is"; return
    fi
    local was how; was="$(wifi_ps)"
    if [ "$was" != on ]; then
        NIGHTFALL_WIFI_POWER=already_off
        WIFI_PS_NOTE="Wi-Fi power saving was already ${was:-unknown (no $WIFI_IF)}; left as it is"; return
    fi
    # Which sudo first, from the password state (any user can read their own
    # with passwd -S). No password ("NP"): plain sudo, which works there, so
    # sudo -n (which would only log "a password is required") is not tried
    # unless it fails. A password set: only sudo -n, which works with the
    # permission from wifi-power-permission.sh; plain sudo could only fail
    # there, after a 2.5 s pause, as a failed sign-in. Unknown: both.
    # The answer from the installer or the menu (no answer: as yes).
    if [ "$(head -n 1 "$HERE/wifi-power-answer" 2>/dev/null)" = no ]; then
        NIGHTFALL_WIFI_POWER=declined
        WIFI_PS_NOTE="Wi-Fi power saving is on and left alone, as chosen (Advanced Settings > Wi-Fi Power Saving). Connecting right after a stream ends may fail for a minute or two"; return
    fi
    local hows="n plain"
    case "$(passwd -S 2>/dev/null | awk '{print $2}')" in
        NP)
            hows="plain n"
            ;;
        P|PS|L|LK) hows="n" ;;
    esac
    for how in $hows; do
        wifi_ps_set off "$how"
        if [ "$(wifi_ps)" = off ]; then
            WIFI_PS_HOW="$how"; NIGHTFALL_WIFI_POWER=off
            WIFI_PS_NOTE="Wi-Fi power saving turned off while Nightfall runs (it was on; $([ "$how" = n ] && echo "with the permission from wifi-power-permission.sh" || echo "sudo has no password"))"; return
        fi
    done
    NIGHTFALL_WIFI_POWER=left_on
    WIFI_PS_NOTE="Wi-Fi power saving is on and left alone: sudo has a password here and Nightfall has no permission (wifi-power-permission.sh in its folder gives it). Connecting right after a stream ends may fail for a minute or two"
}
wifi_power_back() {
    # Switched off in Nightfall's menu during the run.
    if [ -f "$HERE/wifi-power-switched" ]; then
        [ -n "$WIFI_PS_HOW" ] || WIFI_PS_HOW="$(head -n 1 "$HERE/wifi-power-switched")"
        rm -f "$HERE/wifi-power-switched"
    fi
    # Off before Nightfall started (Steam's own switch for it, which shows the
    # chip's state): it stays off, even if Nightfall had to switch it off again
    # after a move to another Wi-Fi node had switched it on.
    if [ "${NIGHTFALL_WIFI_POWER:-}" = already_off ]; then
        echo "[WIFI-POWER] $(date +%T) Nightfall closed: Wi-Fi power saving was off before it started; left as it is (now: $(wifi_ps))"
        return 0
    fi
    [ -n "$WIFI_PS_HOW" ] || return 0
    wifi_ps_set on "$WIFI_PS_HOW"
    echo "[WIFI-POWER] $(date +%T) Nightfall closed: Wi-Fi power saving put back on (now: $(wifi_ps))"
}
run_nightfall() {
    echo "== $(date -Is) launching Nightfall.arm64 (SteamAppId=${SteamAppId:-none})"
    echo "XR_RUNTIME_JSON=${XR_RUNTIME_JSON:-default}"
    echo "[LAUNCH] $LAUNCH_NOTE"
    echo "[WIFI-POWER] $(date +%T) $WIFI_PS_NOTE"
    echo "[SETTINGS] folder $DATA${CARRIED:+ ($CARRIED)}"
    echo "[DRIVER] $DRAW_MODE ($SETTINGS_READ); switches file $TU_DEBUG_FILE (SteamVR's: ${STEAM_TU_DEBUG_FILE:-none}); SteamVR's own setting TU_AUTOTUNE_FLAGS=${TU_AUTOTUNE_FLAGS:-(none)}"
    ./Nightfall.arm64 --xr-mode on --audio-driver Dummy --verbose "$@" &
    NF_PID=$!
    echo $NF_PID >"$HERE/logs/nightfall.pid"
    rm -f "$HERE/logs/surroundings-want" "$HERE/logs/surroundings-state"
    # SteamVR's room view on and off, into this log (with or without the
    # dashboard icon; the helper leaves when Nightfall does).
    [ -x "$HERE/overlay/nightfall-overlay" ] && "$HERE/overlay/nightfall-overlay" --room-view "$NF_PID" &
    # The Background "SteamVR": idle until it is chosen.
    [ -x "$HERE/overlay/nightfall-overlay" ] && "$HERE/overlay/nightfall-overlay" --surroundings "$NF_PID" &
    wait $NF_PID
    CODE=$?   # taken first: the date command below would replace it with its own
    rm -f "$HERE/logs/nightfall.pid"
    echo "$CODE" >"$HERE/logs/last-exit"
    if [ -e "$HERE/logs/steamvr-gone" ]; then
        rm -f "$HERE/logs/steamvr-gone" "$HERE/logs/stopped-by-steam"
        echo "== $(date -Is) SteamVR went away (its server ended), so the launcher stopped Nightfall; Nightfall exited with $CODE"
    elif [ -e "$HERE/logs/stopped-by-steam" ]; then
        rm -f "$HERE/logs/stopped-by-steam"
        echo "== $(date -Is) Steam or SteamVR stopped the game (Exit Game); Nightfall exited with $CODE"
    else
        echo "== $(date -Is) Nightfall exited with $CODE"
    fi
}
# Steam or SteamVR stopping the game (Exit Game) stops this script, not the
# whole unit at once, so the log still gets its last lines and how the run
# ended. Nightfall is first asked to close itself (logs/please-close, which
# it looks for four times a second), as its own Exit does; stopped by signal
# only if still running 5 s later, and outright 8 s after that.
stop_nightfall() {
    : >"$HERE/logs/stopped-by-steam"
    local p
    p="$(cat "$HERE/logs/nightfall.pid" 2>/dev/null)"
    if [ -n "$p" ]; then
        : >"$HERE/logs/please-close"
        ( for i in 1 2 3 4 5 6 7 8 9 10; do
              kill -0 "$p" 2>/dev/null || exit 0
              sleep 0.5
          done
          kill -TERM "$p" 2>/dev/null
          sleep 8
          kill -KILL "$p" 2>/dev/null ) &
    fi
}
# When SteamVR goes away under Nightfall (its compositor crashes and its server
# quits everything), Nightfall loses its display and would hang ("X connection
# to :1 broken"): its sound playing on, the dashboard icon hidden, and the next
# start having to force it closed. Once SteamVR's server has
# been seen, its going away for about 4 s stops Nightfall the way Exit Game
# does. Nothing is done where the server can't be seen at all.
watch_steamvr() {
    command -v pgrep >/dev/null 2>&1 || return 0
    local p had=0 seen=0 gone=0
    while sleep 2; do
        p="$(cat "$HERE/logs/nightfall.pid" 2>/dev/null)"
        if [ -z "$p" ]; then
            [ "$had" = 1 ] && return 0
            continue
        fi
        had=1
        kill -0 "$p" 2>/dev/null || return 0
        if pgrep -x vrserver >/dev/null 2>&1; then
            seen=1; gone=0
        elif [ "$seen" = 1 ]; then
            gone=$((gone + 1))
            if [ "$gone" -ge 2 ]; then
                : >"$HERE/logs/steamvr-gone"
                : >"$HERE/logs/please-close"
                sleep 3
                kill -0 "$p" 2>/dev/null && kill -TERM "$p" 2>/dev/null
                sleep 5
                kill -KILL "$p" 2>/dev/null
                return 0
            fi
        fi
    done
}
# Waits for a job started with & to end, through any signals handled meanwhile.
wait_through() {
    while :; do
        wait "$1"
        local c=$?
        if [ "$c" -gt 128 ] && kill -0 "$1" 2>/dev/null; then
            continue
        fi
        return "$c"
    done
}
wifi_power_off
# The log goes through cap_log.py, which writes a block of lines that keeps
# repeating once and stops at 256 MB: a log once grew by a thousand lines a
# second while the headset wasn't worn. Without python3 it is written as it comes.
if [ "$LOGGING" != 1 ]; then
    # Logging is off: only when the run began and how it ended, in one small
    # file that the next run replaces.
    rm -f "$HERE/logs/stopped-by-steam" "$HERE/logs/please-close" "$HERE/logs/steamvr-gone"
    watch_steamvr &
    WATCHER=$!
    ./Nightfall.arm64 --xr-mode on --audio-driver Dummy "$@" >/dev/null 2>&1 &
    NF_PID=$!
    echo "$NF_PID" >"$HERE/logs/nightfall.pid"
    rm -f "$HERE/logs/surroundings-want" "$HERE/logs/surroundings-state"
    if [ -x "$HERE/overlay/nightfall-overlay" ]; then
        "$HERE/overlay/nightfall-overlay" --room-view "$NF_PID" >/dev/null 2>&1 &
        "$HERE/overlay/nightfall-overlay" --surroundings "$NF_PID" >/dev/null 2>&1 &
    fi
    trap stop_nightfall TERM INT HUP
    wait_through "$NF_PID"
    CODE=$?
    trap - TERM INT HUP
    rm -f "$HERE/logs/nightfall.pid"
    echo "$CODE" >"$HERE/logs/last-exit"
    printf 'Started %s\nEnded %s, exit code %s\nLogging is off: Advanced Settings > Logging turns it on from the next start.\n' \
        "$STARTED" "$(date -Is)" "$CODE" >"$HERE/logs/last-run.txt"
elif command -v python3 >/dev/null 2>&1 && [ -f "$HERE/cap_log.py" ]; then
    rm -f "$HERE/logs/stopped-by-steam" "$HERE/logs/please-close" "$HERE/logs/steamvr-gone"
    watch_steamvr &
    WATCHER=$!
    run_nightfall "$@" 2>&1 | python3 -I "$HERE/cap_log.py" "$LOG" &
    RUN_PID=$!
    trap stop_nightfall TERM INT HUP
    wait_through "$RUN_PID"
    trap - TERM INT HUP
else
    rm -f "$HERE/logs/stopped-by-steam" "$HERE/logs/please-close" "$HERE/logs/steamvr-gone"
    watch_steamvr &
    WATCHER=$!
    run_nightfall "$@" >"$LOG" 2>&1 &
    RUN_PID=$!
    trap stop_nightfall TERM INT HUP
    wait_through "$RUN_PID"
    trap - TERM INT HUP
fi
if [ "$LOGGING" = 1 ]; then
    wifi_power_back >>"$LOG" 2>&1
else
    wifi_power_back >/dev/null 2>&1
fi
kill "$WATCHER" 2>/dev/null
rm -f "$HERE/logs/steamvr-gone"
# The copier adds the last lines when told to stop; then the finished copy
# also goes under the run's own name.
if [ -n "$COPIER" ]; then
    kill "$COPIER" 2>/dev/null
    wait "$COPIER" 2>/dev/null
    cp -f "$SHARE/nightfall-latest.log" "$SHARE/$(basename "$LOG")" 2>/dev/null
fi
ls -1t "$SHARE"/nightfall-2*.log 2>/dev/null | tail -n +6 | xargs -r rm -f
# Exit code 75 is Nightfall asking to be started again (Reset Settings, so
# that nobody has to find it in Steam after resetting). The launcher runs
# itself afresh: the new run gets its own log and reads the settings as they
# now are. At most three times in a row, in case something keeps asking.
if [ "$(cat "$HERE/logs/last-exit" 2>/dev/null)" = 75 ] && [ "${NIGHTFALL_RESTARTS:-0}" -lt 3 ]; then
    export NIGHTFALL_RESTARTS=$(( ${NIGHTFALL_RESTARTS:-0} + 1 ))
    exec "$HERE/nightfall.sh" "$@"
fi
