#!/bin/bash
# Copies SteamOS's own logs (Steam, gamescope, PipeWire/WirePlumber, SteamVR)
# into ~/Downloads/Nightfall-logs/steamos-<time>/ so they can be uploaded.
# Read-only: it changes nothing. Double-click to run (or run it in Konsole).
# Best run right after the problem happens, before restarting the headset.
# The copies go through share_log.py, which masks network addresses, ids and
# names. These are other programs' logs, though, and long: look through them
# before posting them anywhere public.
HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"

OUT="$HOME/Downloads/Nightfall-logs/steamos-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
STEAM="$HOME/.local/share/Steam"

# --volume-test: for the volume buttons that run on by themselves.
# Records, for two minutes, what the headset's volume buttons really send
# (pressed, released, and when) and how the volume moves, then collects the
# logs as usual. Start it, go into Nightfall, press volume down once, wait
# five seconds, three times over; then the same with volume up. Only the
# three volume keys are recorded, never any other key.
if [ "$1" = "--volume-test" ]; then
    SECONDS_TO_RECORD=120
    MSG="Recording the volume buttons for $SECONDS_TO_RECORD seconds, starting now.

Go into Nightfall. Press volume down ONCE, wait five seconds; do that three times. Then volume up, three times, the same way.

The archive is made by itself when the time is over."
    echo "$MSG"
    command -v kdialog >/dev/null 2>&1 && ( kdialog --title "Nightfall: volume test" --passivepopup "$MSG" 20 >/dev/null 2>&1 & )
    python3 -I - "$OUT/volume-test.txt" "$SECONDS_TO_RECORD" <<'PY'
import os, select, struct, subprocess, sys, time
out, seconds = sys.argv[1], float(sys.argv[2])
KEYS = {113: "mute", 114: "volume down", 115: "volume up"}
WHAT = {0: "released", 1: "pressed", 2: "repeat (sent by the system while held)"}
EVENT = struct.Struct("llHHi")   # seconds, microseconds, type, code, value
names, devices, refused = {}, [], []
try:
    block = {}
    for line in open("/proc/bus/input/devices"):
        line = line.strip()
        if line.startswith("N: Name="):
            block = {"name": line[8:].strip('"')}
        elif line.startswith("H: Handlers=") and block:
            for word in line[12:].split():
                if word.startswith("event"):
                    names["/dev/input/" + word] = block["name"]
except OSError:
    pass
for path in sorted(names):
    try:
        devices.append((os.open(path, os.O_RDONLY | os.O_NONBLOCK), path))
    except OSError as e:
        refused.append("%s (%s): %s" % (path, names[path], e.strerror))
def volume():
    try:
        r = subprocess.run(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"], capture_output=True, text=True, timeout=1)
        return r.stdout.strip()
    except Exception:
        return ""
with open(out, "w") as log:
    def say(text):
        log.write("%8.3f s  %s\n" % (time.monotonic() - start, text)); log.flush()
    start = time.monotonic()
    say("recording for %d s; reading %d input devices, %d refused" % (seconds, len(devices), len(refused)))
    for r in refused:
        say("could not open " + r)
    last = volume(); say("volume at the start: " + (last or "not readable"))
    next_look = 0.0
    while time.monotonic() - start < seconds:
        ready, _, _ = select.select([fd for fd, _ in devices], [], [], 0.05)
        for fd in ready:
            try:
                data = os.read(fd, EVENT.size * 64)
            except OSError:
                continue
            path = dict(devices)[fd]
            for i in range(0, len(data) - EVENT.size + 1, EVENT.size):
                _, _, kind, code, value = EVENT.unpack_from(data, i)
                if kind == 1 and code in KEYS:   # EV_KEY, and one of the three
                    say("%s %s  [%s]" % (KEYS[code], WHAT.get(value, value), names.get(path, path)))
        now = time.monotonic() - start
        if now >= next_look:
            next_look = now + 0.1
            v = volume()
            if v and v != last:
                say("volume now: " + v); last = v
    say("done")
PY
    command -v kdialog >/dev/null 2>&1 && ( kdialog --title "Nightfall: volume test" --passivepopup "Recording finished. Collecting the logs now." 8 >/dev/null 2>&1 & )
    # What is running (names only), and the last minutes of the whole journal.
    ps -eo pid,ppid,etimes,comm --sort=pid > "$OUT/processes.txt" 2>/dev/null
    command -v journalctl >/dev/null && journalctl -b --since "-20 min" --no-pager > "$OUT/journal-system-recent.txt" 2>/dev/null
fi

# Steam client logs (the volume buttons are handled by Steam / gamescope).
for f in console_log.txt console_log.previous.txt controller.txt controller.previous.txt \
         steamui_html.txt webhelper.txt bootstrap_log.txt systemaudio.txt; do
    [ -f "$STEAM/logs/$f" ] && tail -c 4000000 "$STEAM/logs/$f" > "$OUT/$f"
done
# Any other recent Steam logs that mention audio or volume.
find "$STEAM/logs" -maxdepth 1 -name '*.txt' -mmin -240 2>/dev/null | while read -r f; do
    b="$(basename "$f")"; [ -f "$OUT/$b" ] || tail -c 2000000 "$f" > "$OUT/$b"
done

# SteamVR logs.
VRLOGS="$STEAM/logs"
for f in vrserver.txt vrcompositor.txt vrmonitor.txt vrclient_*.txt; do
    for g in $VRLOGS/$f; do [ -f "$g" ] && tail -c 2000000 "$g" > "$OUT/$(basename "$g")"; done
done
# Which overlay apps SteamVR knows and starts with itself (manifest
# paths and app keys only), for the dashboard icon.
for f in "$STEAM/config/appconfig.json" "$HOME/.config/openvr/appconfig.json"; do
    [ -f "$f" ] && cp "$f" "$OUT/appconfig-$(basename "$(dirname "$(dirname "$f")")").json"
done
ls -la "$HOME/.config/openvr" > "$OUT/openvr-config-list.txt" 2>&1
# The app manifests Steam gives SteamVR (what the dashboard's game page
# shows, picture included), the names of the library pictures (file names
# only: app ids), and the icon's own log and watcher.
for f in "$STEAM"/config/*.vrmanifest; do [ -f "$f" ] && cp "$f" "$OUT/"; done
find "$STEAM/userdata" -path '*/config/grid/*' -printf '%f\n' 2>/dev/null | sort > "$OUT/library-picture-names.txt"
[ -f "$HOME/Games/NightfallFrame/logs/dashboard-icon.log" ] && cp "$HOME/Games/NightfallFrame/logs/dashboard-icon.log" "$OUT/"
# Nightfall's own: how its last run ended, and its newest logs
# (written only while Advanced Settings > Logging is On).
[ -f "$HOME/Games/NightfallFrame/logs/last-run.txt" ] && cp "$HOME/Games/NightfallFrame/logs/last-run.txt" "$OUT/nightfall-last-run.txt"
# Nightfall keeps one cleaned copy (of the newest run) there; the five
# newest runs are cleaned here from the untouched logs instead, with the
# same cleaner, so an earlier run (a crash before a restart) comes too.
ls -t "$HOME/Games/NightfallFrame/logs"/nightfall-*.log 2>/dev/null | head -n 5 | while read -r f; do
    python3 -I "$HOME/Games/NightfallFrame/share_log.py" clean "$f" "$OUT/$(basename "$f")" 2>/dev/null || rm -f "$OUT/$(basename "$f")"
done
XDG_RUNTIME_DIR="/run/user/$(id -u)" systemctl --user status nightfall-dashboard-icon-watch.service --no-pager > "$OUT/dashboard-icon-watch.txt" 2>&1

# This boot's system journal for the user session (gamescope, PipeWire,
# WirePlumber, Steam) and the key-related kernel lines.
if command -v journalctl >/dev/null; then
    journalctl --user -b --no-pager 2>/dev/null | tail -n 200000 > "$OUT/journal-user.txt"
    journalctl --user -b -u wireplumber -u pipewire -u pipewire-pulse --no-pager 2>/dev/null > "$OUT/journal-audio.txt"
    journalctl -b --no-pager 2>/dev/null | grep -i -E "gamescope|volume|keyboard|input|audio|softapmanager|NetworkManager|wpa_supplicant|iwd|cfg80211|ath1[12]k|wlan|power_save" | tail -n 50000 > "$OUT/journal-system-filtered.txt"
    # The last lines before the headset last started up: a crash that
    # restarted the whole headset (one in the Wi-Fi driver, for instance) is
    # only recorded there.
    journalctl -b -1 --no-pager 2>/dev/null | tail -n 3000 > "$OUT/journal-previous-start.txt"
    # The three boots before this one in full (system and user session), for
    # crashes that were followed by a restart. Steam's and SteamVR's own logs
    # only go back one start; the journal keeps the earlier boots.
    journalctl --list-boots --no-pager > "$OUT/boots.txt" 2>/dev/null
    for n in 1 2 3; do
        journalctl -b -$n --no-pager 2>/dev/null | tail -n 150000 > "$OUT/journal-boot-minus-$n.txt"
        journalctl --user -b -$n --no-pager 2>/dev/null | tail -n 150000 > "$OUT/journal-user-boot-minus-$n.txt"
        [ -s "$OUT/journal-boot-minus-$n.txt" ] || rm -f "$OUT/journal-boot-minus-$n.txt"
        [ -s "$OUT/journal-user-boot-minus-$n.txt" ] || rm -f "$OUT/journal-user-boot-minus-$n.txt"
    done
fi
# Crash reports SteamOS kept for Nightfall (where it stopped: the stack of
# each thread), the newest first; nothing if it never crashed.
if command -v coredumpctl >/dev/null; then
    coredumpctl list Nightfall.arm64 --no-pager 2>/dev/null | tail -n 20 > "$OUT/nightfall-crash-list.txt"
    coredumpctl info Nightfall.arm64 --no-pager 2>/dev/null | head -n 1500 > "$OUT/nightfall-crash-report.txt"
fi

# Current audio state.
command -v wpctl >/dev/null && wpctl status > "$OUT/wpctl-status.txt" 2>&1
command -v pactl >/dev/null && { pactl info; pactl list sinks; pactl list sink-inputs; } > "$OUT/pactl.txt" 2>&1
[ -d "$HOME/.local/state/wireplumber" ] && ls -la "$HOME/.local/state/wireplumber" > "$OUT/wireplumber-state-list.txt" 2>&1 \
    && cp "$HOME/.local/state/wireplumber/"* "$OUT/" 2>/dev/null

# Input devices (which one sends the volume keys).
[ -r /proc/bus/input/devices ] && cat /proc/bus/input/devices > "$OUT/input-devices.txt"

# Mask addresses, ids and names in every copy; one that can't be cleaned is
# left out rather than passed on as it is.
for f in "$OUT"/*; do
    [ -f "$f" ] || continue
    if python3 -I "$HERE/share_log.py" clean "$f" "$f.cleaned" 2>/dev/null; then
        mv -f "$f.cleaned" "$f"
    else
        rm -f "$f" "$f.cleaned"
    fi
done

cd "$(dirname "$OUT")" && tar czf "$(basename "$OUT").tar.gz" "$(basename "$OUT")" && rm -rf "$OUT"
echo "Saved: $OUT.tar.gz (addresses, ids and names masked; still worth a look before posting it publicly)"
command -v notify-send >/dev/null && notify-send "SteamOS logs saved" "$OUT.tar.gz - addresses, ids and names are masked."
