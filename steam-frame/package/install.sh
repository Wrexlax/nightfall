#!/bin/bash
# Nightfall for Steam Frame installer.
# Copies this folder to ~/Games/NightfallFrame and adds (or updates) the Steam
# library shortcut "Nightfall (Unofficial Port)" through Steam's local CEF debugging
# port, the same way Moonlight XR for Frame's installer does (steam_cef.py is
# from that project, GPLv3). Run it from a terminal on the Frame with Steam running.
set -u
# --leave-shortcut: don't touch an existing Steam shortcut or its artwork
# (for testing the volume buttons after reinstalling).
# --steam: go through Steam again even when the library entry is already
# there (an update otherwise makes no contact with Steam at all).
LEAVE=false
FORCE_STEAM=false
for a in "$@"; do [ "$a" = "--leave-shortcut" ] && LEAVE=true; done
# Kept for set_resolution (inside a function "$@" is the function's own).
SCRIPT_ARGS=("$@")
for a in "$@"; do [ "$a" = "--steam" ] && FORCE_STEAM=true; done
# --only=icon, --only=speech (dashboard-icon.sh and speech-models.sh in
# Nightfall's folder), --only=resolution and --only=idle (from the last window's list) ask
# just that one question, change just that, and end with a short window.
# Nothing is copied and Steam is left alone.
ONLY=""
for a in "$@"; do case "$a" in --only=icon|--only=speech|--only=resolution|--only=idle) ONLY="${a#--only=}" ;; esac; done
HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
DEST="$HOME/Games/NightfallFrame"
NAME="Nightfall (Unofficial Port)"
# The library entry's name in older builds. An entry by that name is renamed
# in place (same app id, so SteamVR's per-app settings and the controller
# bindings stay with it).
OLD_NAME="Nightfall (Steam Frame)"
LOG="$HOME/Games/nightfall-install.log"
[ -n "$ONLY" ] && LOG="$HOME/Games/nightfall-$ONLY-change.log"
mkdir -p "$HOME/Games"
exec > >(tee "$LOG") 2>&1
# The package keeps everything but this installer, the uninstaller and the
# readme in a folder called "files". The installed copy in ~/Games has no
# such folder (it is run from there to fetch a speech model again), and
# neither had older packages.
SRC="$HERE/files"
[ -d "$SRC" ] || SRC="$HERE"
BUILD="$(cat "$SRC/VERSION" 2>/dev/null || echo "?")"
if [ -n "$ONLY" ]; then
    echo "== $(date -Is) changing only: $ONLY (build $BUILD in $DEST)"
else
echo "== $(date -Is) installing Nightfall build $BUILD from $HERE to $DEST"
fi
VOICE_MSG=""
STEAM_MSG=""
DIALOG_TITLE="Installing Nightfall (Unofficial Steam Frame Port)"
[ -n "$ONLY" ] && DIALOG_TITLE="Nightfall (Unofficial Steam Frame Port)"
[ -z "$ONLY" ] && command -v notify-send >/dev/null 2>&1 && notify-send "Installing Nightfall build $BUILD..." "This takes a few seconds. The first time it also downloads a voice typing model (466 MB if you keep the preselected choice), which can take several minutes: a window shows how far it is." >/dev/null 2>&1
# The installer's windows without the icons KDE puts on buttons (a
# checkmark, the red "no" sign, an X, by the button's place), which would put
# "Speech models" on the "no" sign. kdialog can't choose a button's icon, but
# KDE's own setting ShowIconsOnPushButtons can leave them off. It is set for
# these windows only: kdialog is pointed at a copy of the desktop's own
# settings (colors and all) with that one line added. The desktop itself is
# not changed. If anything goes wrong, kdialog runs as it always did.
KD_CONF="$HOME/.cache/nightfall-installer/config"
kd_setup() {
    mkdir -p "$KD_CONF" 2>/dev/null || return 1
    { cat "${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals" 2>/dev/null
      printf '\n[KDE]\nShowIconsOnPushButtons=false\n'; } > "$KD_CONF/kdeglobals" 2>/dev/null || return 1
}
kd_setup && KD_OK=true || KD_OK=false
kd() {
    if $KD_OK; then XDG_CONFIG_HOME="$KD_CONF" kdialog "$@"; else kdialog "$@"; fi
}
# KDE's list windows (--radiolist, --menu) centre their text and
# don't wrap it, which reads badly over several lines; the message windows
# don't. Given as rich text in a left-aligned paragraph, the lines read
# left-aligned. Our own line breaks do the wrapping.
kd_text() {
    python3 -I -c 'import html, sys; print("<p align=\"left\">" + html.escape(sys.argv[1], quote=False).replace("\n", "<br>") + "</p>", end="")' "$1"
}
# Copying over a running Nightfall changes files it has open, and it crashes
# ("Bus error").
# The questions-only modes copy nothing, so they don't need this.
if [ -z "$ONLY" ] && pgrep -u "$(id -u)" -x Nightfall.arm64 >/dev/null 2>&1; then
    RUNNING_MSG="Nightfall is running. Close it first (Exit in its menu), then run the installer again.
Nothing was changed."
    echo "Nightfall is running: install stopped, nothing changed"
    if command -v kdialog >/dev/null 2>&1; then
        kd --title "$DIALOG_TITLE" --sorry "$RUNNING_MSG" >/dev/null 2>&1
    elif command -v zenity >/dev/null 2>&1; then
        zenity --warning --title="$DIALOG_TITLE" --width=480 --text="$RUNNING_MSG" >/dev/null 2>&1
    fi
    exit 1
fi
# The dashboard icon's helper may be running (SteamVR starts it), and a
# running program can't be copied over.
{ [ -z "$ONLY" ] || [ "$ONLY" = icon ]; } && pkill -u "$(id -u)" -x nightfall-overl >/dev/null 2>&1 && sleep 0.5
if [ -z "$ONLY" ]; then
if [ "$(readlink -f "$HERE")" != "$(readlink -f "$DEST")" ]; then
    mkdir -p "$DEST"
    # Earlier builds' icon panels (each build's has its own name).
    rm -f "$DEST"/overlay/panel.png "$DEST"/overlay/panel-*.png
    # Licences and notices now sit in licenses/: an older build left them loose.
    [ -d "$SRC/licenses" ] && rm -f "$DEST"/LICENSE-*.txt "$DEST"/NOTICE-*.txt
    cp -a "$SRC/." "$DEST/" || { echo "copy failed"; exit 1; }
    # The stream library is named after the kind of engine it goes with
    # (debug or release). An install over a build with the other kind would
    # keep the old library (41 MB) for nothing.
    for kind in debug release; do
        lib="addons/nightfall-stream/bin/linux/libnightfall-stream.linux.template_$kind.arm64.so"
        [ -f "$SRC/$lib" ] || rm -f "$DEST/$lib"
    done
    if [ "$SRC" != "$HERE" ]; then
        cp -a "$HERE/install.sh" "$HERE/uninstall.sh" "$HERE/README.txt" "$DEST/" || { echo "copy failed"; exit 1; }
    fi
fi
chmod +x "$DEST/nightfall.sh" "$DEST/Nightfall.arm64" "$DEST/install.sh" "$DEST/uninstall.sh" "$DEST/collect-steamos-logs.sh" "$DEST/wifi-power-permission.sh"
chmod +x "$DEST/dashboard-icon.sh" "$DEST/speech-models.sh" "$DEST/overlay/icon-service.sh" 2>/dev/null
# "Folders", beside WHERE-THINGS-ARE.txt: a shortcut to each place
# Nightfall keeps files outside its own folder, to open in the file manager
# without typing the path (the text file can't be clicked through).
mkdir -p "$DEST/Folders"
for pair in "Speech models|$HOME/.local/share/nightfall/whisper" \
            "Settings and pairings|$HOME/.local/share/NightfallFrame" \
            "Logs to share|$HOME/Downloads/Nightfall-logs" \
            "Logs|$DEST/logs" \
            "Depth models|$DEST/depth_models"; do
    name="${pair%%|*}"; target="${pair#*|}"
    [ -L "$DEST/Folders/$name" ] || [ ! -e "$DEST/Folders/$name" ] && ln -sfn "$target" "$DEST/Folders/$name"
done
# No longer in the package (it would only confuse); an
# older install still has it. install.sh --leave-shortcut does the same.
rm -f "$DEST/install-files-only.sh"
# What an older test build left behind (its helper, and its count of launches).
rm -f "$DEST/window_test.py" "$HOME/.local/share/NightfallFrame/window-test-count"
# Left behind by older test builds (tries at foveated rendering); an
# install copies over the old one, so they would stay otherwise.
rm -f "$DEST/probe-vulkan-layers.sh" "$DEST/logs/vulkan-layer-probe.txt" "$DEST/logs/vulkan-layer-try" "$DEST/logs/vulkan-layer-run" "$DEST/logs/foveation-run"
if [ -d "$DEST/vulkan-layers" ]; then
    rm -f "$DEST/vulkan-layers/VkLayer_VALVE_fdm_injection.json" "$DEST/vulkan-layers/VkLayer_VALVE_rpo.json" "$DEST/vulkan-layers"/fdm-switch-*
    rmdir "$DEST/vulkan-layers" 2>/dev/null
fi
if head -n 1 "$DEST/override.cfg" 2>/dev/null | grep -q -F '; Nightfall foveation test'; then
    rm -f "$DEST/override.cfg"   # written by older test builds
fi
echo "files installed in $DEST"
fi   # not --only

# --- Nightfall's icon in SteamVR's dashboard bar -----------------------
# Like Recline's: choosing it in the bar starts Nightfall. A small helper
# (overlay/nightfall-overlay) does it; overlay/icon-service.sh keeps it
# running while SteamVR runs. The answer is kept in "dashboard-icon".
# Asked at every install, and by dashboard-icon.sh, with the current choice
# selected, so the icon can be taken away as easily as it was added.
ICON_MSG=""
ICON_ASKED=false
ICON_ANSWER=""
# A question can be gone back to ("Back: the previous question" in the
# next one), so asking and doing are apart: apply_icon runs once all the
# questions are answered.
ask_icon() {
    # Nothing preselected until there is an answer (an earlier install,
    # or this one before "Back"), so the first time it is a real choice and
    # not a Next pressed past; OK with nothing chosen asks again, and closing
    # the window is no icon.
    ICON_ON_YES=off; ICON_ON_NO=off
    case "${ICON_ANSWER:-$ICON_LAST}" in yes) ICON_ON_YES=on ;; no) ICON_ON_NO=on ;; esac
    if [ "$ICON_LAST" = yes ]; then
        ICON_YES_TEXT="Keep the icon"; ICON_NO_TEXT="Remove the icon"
    else
        ICON_YES_TEXT="Add the icon"; ICON_NO_TEXT="No icon"
    fi
    # Kept short and on two lines; the window is as wide as its longest line.
    ICON_Q="Keep Nightfall's icon in SteamVR's dashboard, even when Nightfall isn't running?
You can turn it off later in Nightfall: Advanced Settings > Dashboard Icon."
    local was="$ICON_ANSWER" tries=0 q
    if command -v kdialog >/dev/null 2>&1; then
        q="$ICON_Q"
        while true; do
            ICON_ANSWER="$(kd --title "$DIALOG_TITLE" --radiolist "$(kd_text "$q")" yes "$ICON_YES_TEXT" $ICON_ON_YES no "$ICON_NO_TEXT" $ICON_ON_NO 2>/dev/null)" || { ICON_ANSWER="${was:-${ICON_LAST:-no}}"; break; }
            [ -n "$ICON_ANSWER" ] && break
            tries=$((tries + 1)); [ $tries -ge 5 ] && { ICON_ANSWER="${was:-${ICON_LAST:-no}}"; break; }
            q="$ICON_Q

Please choose one."
        done
    elif command -v zenity >/dev/null 2>&1; then
        q="$ICON_Q"
        while true; do
            ICON_ANSWER="$(zenity --list --radiolist --title="$DIALOG_TITLE" --text="$q" --width=560 --height=260 \
                --column="" --column="choice" --column="Dashboard icon" --hide-column=2 --print-column=2 \
                "$([ $ICON_ON_YES = on ] && echo TRUE || echo FALSE)" yes "$ICON_YES_TEXT" \
                "$([ $ICON_ON_NO = on ] && echo TRUE || echo FALSE)" no "$ICON_NO_TEXT" 2>/dev/null)" || { ICON_ANSWER="${was:-${ICON_LAST:-no}}"; break; }
            [ -n "$ICON_ANSWER" ] && break
            tries=$((tries + 1)); [ $tries -ge 5 ] && { ICON_ANSWER="${was:-${ICON_LAST:-no}}"; break; }
            q="$ICON_Q

Please choose one."
        done
    elif [ -t 0 ]; then
        read -r -p "$ICON_Q [y/N] " ICON_ANSWER
        case "$ICON_ANSWER" in y|Y|yes) ICON_ANSWER=yes ;; *) ICON_ANSWER=no ;; esac
    else
        ICON_ANSWER="${ICON_LAST:-no}"
    fi
    case "$ICON_ANSWER" in yes|no) ;; *) ICON_ANSWER="${was:-${ICON_LAST:-no}}" ;; esac
    ICON_ASKED=true
}
apply_icon() {
    $ICON_ASKED || return 0
    ICON_ASKED=false   # once
    printf '%s\n' "$ICON_ANSWER" > "$DEST/dashboard-icon"
    echo "dashboard icon: $ICON_ANSWER (was: ${ICON_LAST:-not asked})"
    if [ "$ICON_ANSWER" = yes ]; then
        bash "$DEST/overlay/icon-service.sh" on
        echo "icon watcher: $(XDG_RUNTIME_DIR="/run/user/$(id -u)" systemctl --user is-enabled nightfall-dashboard-icon-watch.service 2>&1), $(XDG_RUNTIME_DIR="/run/user/$(id -u)" systemctl --user is-active nightfall-dashboard-icon-watch.service 2>&1)"
        if pgrep -u "$(id -u)" -x vrserver >/dev/null 2>&1; then
            ICON_MSG="Nightfall's icon is in SteamVR's dashboard bar (it may take a few seconds to appear). To turn it off or on: Advanced Settings > Dashboard Icon in Nightfall."
        else
            ICON_MSG="Nightfall's icon appears in SteamVR's dashboard bar once SteamVR is running. To turn it off or on: Advanced Settings > Dashboard Icon in Nightfall."
        fi
    else
        if bash "$DEST/overlay/icon-service.sh" off; then
            echo "dashboard icon taken out of SteamVR"
        else
            echo "dashboard icon: SteamVR not reachable; the helper takes itself out when SteamVR next starts it"
        fi
        if [ "$ICON_LAST" = yes ]; then
            ICON_MSG="Nightfall's icon was taken out of SteamVR's dashboard bar. To bring it back: Advanced Settings > Dashboard Icon in Nightfall."
        elif [ "$ONLY" = icon ]; then
            ICON_MSG="Nightfall's icon stays out of SteamVR's dashboard bar. To add it: Advanced Settings > Dashboard Icon in Nightfall."
        fi
    fi
}
ICON_CAN_ASK=false
if [ -x "$DEST/overlay/nightfall-overlay" ] && { [ -z "$ONLY" ] || [ "$ONLY" = icon ]; }; then
    ICON_CAN_ASK=true
    ICON_LAST="$(head -n 1 "$DEST/dashboard-icon" 2>/dev/null)"
    ask_icon
elif [ "$ONLY" = icon ]; then
    ICON_MSG="This build of Nightfall has no dashboard icon helper (overlay/nightfall-overlay is missing)."
fi

# --- Speech models for voice typing -----------------------------------------
if [ "$ONLY" != icon ] && [ "$ONLY" != resolution ] && [ "$ONLY" != idle ]; then
# The only downloads of the install. They finish (or fail) before the last
# window appears.

# A window with a progress bar while a model downloads (KDE's kdialog, driven
# over D-Bus). A download of several minutes used to show one notification
# and then nothing, which looks like a hang. Without kdialog or qdbus there is
# no window and the notification stands in; the download is the same.
PROGRESS_REF=""
PROGRESS_BUS=""
progress_start() {   # progress_start <text> [steps: 100; 0 for a bar that only shows the installer is busy]
    progress_stop   # one window at a time
    PROGRESS_REF=""
    for PROGRESS_BUS in qdbus6 qdbus qdbus-qt6 qdbus-qt5; do
        command -v "$PROGRESS_BUS" >/dev/null 2>&1 && break
        PROGRESS_BUS=""
    done
    if [ -n "$PROGRESS_BUS" ] && command -v kdialog >/dev/null 2>&1; then
        PROGRESS_REF="$(kd --title "$DIALOG_TITLE" --progressbar "$1" "${2:-100}" 2>/dev/null)"
    fi
    if [ -z "$PROGRESS_REF" ]; then
        command -v notify-send >/dev/null 2>&1 && notify-send "Installing Nightfall" "$1" >/dev/null 2>&1
    fi
    return 0
}
progress_set() {
    # $PROGRESS_REF is two words on purpose: the service and the object.
    [ -n "$PROGRESS_REF" ] && "$PROGRESS_BUS" $PROGRESS_REF Set "" value "$1" >/dev/null 2>&1
    return 0
}
progress_stop() {
    [ -n "$PROGRESS_REF" ] && "$PROGRESS_BUS" $PROGRESS_REF close >/dev/null 2>&1
    PROGRESS_REF=""
    return 0
}

# fetch_model <what it is, for the window> <file> <sha1> <url> <size in MB>
# Downloads to <file>.partial and moves it into place only after it matches
# the SHA-1 that whisper.cpp publishes (models/README.md); a file that doesn't
# match is deleted, never used. An interrupted download keeps its partial
# file, and the next run carries on from there instead of starting over.
# Returns 0: installed; 1: couldn't download (partial kept); 2: failed its
# check (deleted).
fetch_model() {
    local label="$1" file="$2" sha1="$3" url="$4" mb="$5"
    local part="$2.partial" total have watcher rc resumed=0
    rm -f "$file"
    if [ -s "$part" ] && [ "$(sha1sum "$part" | cut -d' ' -f1)" = "$sha1" ]; then
        # All of it arrived last time and only the last step was cut off.
        mv "$part" "$file"
        chmod 644 "$file"
        echo "$label: the earlier download was complete; verified and installed"
        return 0
    fi
    if [ -s "$part" ]; then
        resumed=1
        echo "carrying on an earlier download of $label ($(( $(stat -c %s "$part") / 1048576 )) MB already here)"
    fi
    total="$(curl -sIL --max-time 20 "$url" 2>/dev/null | tr -d '\r' | awk 'tolower($1)=="content-length:" {n=$2} END {print n+0}')"
    [ "${total:-0}" -gt 1000000 ] 2>/dev/null || total=$((mb * 1048576))
    progress_start "Downloading $label ($mb MB, once). Please wait."
    (
        while :; do
            sleep 1
            have="$(stat -c %s "$part" 2>/dev/null || echo 0)"
            progress_set $((have * 100 / total))
        done
    ) &
    watcher=$!
    curl -fL --retry 3 --retry-delay 2 -C - -o "$part" "$url"
    rc=$?
    if [ $rc -ne 0 ] && [ $resumed -eq 1 ]; then
        # The partial couldn't be continued (it was already whole or damaged,
        # or the server wouldn't): once more from the start.
        echo "the earlier partial download couldn't be continued (curl $rc); starting over"
        rm -f "$part"
        curl -fL --retry 3 --retry-delay 2 -o "$part" "$url"
        rc=$?
    fi
    kill "$watcher" 2>/dev/null
    wait "$watcher" 2>/dev/null
    progress_stop
    if [ $rc -ne 0 ]; then
        echo "couldn't download $label (curl $rc); what arrived is kept for the next run"
        return 1
    fi
    if [ "$(sha1sum "$part" | cut -d' ' -f1)" != "$sha1" ]; then
        rm -f "$part"
        echo "$label failed its check and was deleted"
        return 2
    fi
    mv "$part" "$file"
    chmod 644 "$file"
    model_remember "$file" "$sha1"
    echo "$label installed and verified"
    return 0
}

# The two models, both from whisper.cpp's official model page:
# base.en (English, 142 MB): quick. small.en (466 MB): hears words more
# correctly, takes longer per sentence (Advanced Settings > Speech Model).
VOICE_PROBLEM=""   # goes at the very top of the final window
WDIR="$HOME/.local/share/nightfall/whisper"
WMODEL="$WDIR/ggml-base.en.bin"
WSHA1="137c40403d78fd54d454da0f9bd998f78703390c"
WURL="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin"
WSMALL="$WDIR/ggml-small.en.bin"
WSMALL_SHA1="db8a495a91d927739e50b3fc1cc4c6b8f6c2d022"
WSMALL_URL="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.en.bin"
mkdir -p "$WDIR"
# A model that passed its check is remembered by its size and time: checking
# both (142 and 466 MB) at every install would take several seconds on the
# headset, right after the questions, with nothing on screen.
WVERIFIED="$WDIR/.verified"
model_ok() {   # model_ok <file> <sha1>
    local f="$1" sum="$2" stamp
    [ -f "$f" ] || return 1
    stamp="$(basename "$f") $(stat -c '%s %Y' "$f") $sum"
    grep -qxF "$stamp" "$WVERIFIED" 2>/dev/null && return 0
    [ "$(sha1sum "$f" | cut -d' ' -f1)" = "$sum" ] || return 1
    model_remember "$f" "$sum"
    return 0
}
model_remember() {   # model_remember <file> <sha1>: it has just passed its check
    local stamp
    stamp="$(basename "$1") $(stat -c '%s %Y' "$1") $2"
    { grep -v "^$(basename "$1") " "$WVERIFIED" 2>/dev/null; echo "$stamp"; } > "$WVERIFIED.new" && mv "$WVERIFIED.new" "$WVERIFIED"
}

# Which kind of speech model: Nightfall listens in the language its menu is
# set to. The English-only models hear English best; the multilingual
# ones are the same sizes and know the menu's other languages (and English).
# SHA-1 of each from whisper.cpp's models/README.md.
has_model() { [ -f "$WDIR/$1" ] && [ "$(sha1sum "$WDIR/$1" | cut -d' ' -f1)" = "$2" ]; }
installed_models() {
    local list=""
    has_model ggml-base.en.bin 137c40403d78fd54d454da0f9bd998f78703390c && list="$list, English Base"
    has_model ggml-small.en.bin db8a495a91d927739e50b3fc1cc4c6b8f6c2d022 && list="$list, English Small"
    has_model ggml-base.bin 465707469ff3a37a2b9b8d8f89f2f99de7299dac && list="$list, multilingual Base"
    has_model ggml-small.bin 55356645c2b361a969dfd0ef2c5a50d530afd8d5 && list="$list, multilingual Small"
    echo "${list#, }"
}
# "Back: the previous question", as one more choice in a question
# (kdialog's lists have no third button). set_back true|false.
BACK_TEXT="Back: return to the previous question"
CAN_BACK=false; BACK_KD=(); BACK_ZE=()
set_back() {
    CAN_BACK=$1; BACK_KD=(); BACK_ZE=()
    if $CAN_BACK; then BACK_KD=(back "$BACK_TEXT" off); BACK_ZE=(FALSE back "$BACK_TEXT"); fi
}
language_choice() {   # prints english, other, none or back
    local last="$1" last_models="$2" answer="" on_en=off on_other=off on_none=off
    if [ "$last_models" = none ]; then on_none=on; elif [ "$last" = other ]; then on_other=on; else on_en=on; fi
    local have; have="$(installed_models)"
    local text="Which language will you speak to Nightfall?
It listens in the language its menu is set to (Advanced Settings > Language).
Installed now: ${have:-no speech model}.
You can change this later by running speech-models.sh in Nightfall's folder."
    local en="English: the English-only models, which hear English best"
    local other="Another language: the multilingual models (they hear English too)"
    # No speech model, chosen here rather than one question later.
    local none="No speech model: the Y button and Mic key use Windows Dictation"
    [ -n "$have" ] && none="No speech model: the installed ones can be removed next"
    if command -v kdialog >/dev/null 2>&1; then
        answer="$(kd --title "$DIALOG_TITLE" --radiolist "$(kd_text "$text")" english "$en" $on_en other "$other" $on_other none "$none" $on_none "${BACK_KD[@]}" 2>/dev/null)" || answer="$last"
    elif command -v zenity >/dev/null 2>&1; then
        answer="$(zenity --list --radiolist --title="$DIALOG_TITLE" --text="$text" --width=600 --height=300 \
            --column="" --column="choice" --column="Language" --hide-column=2 --print-column=2 \
            "$([ $on_en = on ] && echo TRUE || echo FALSE)" english "$en" \
            "$([ $on_other = on ] && echo TRUE || echo FALSE)" other "$other" \
            "$([ $on_none = on ] && echo TRUE || echo FALSE)" none "$none" "${BACK_ZE[@]}" 2>/dev/null)" || answer="$last"
    elif [ -t 0 ]; then
        echo "$text" >&2
        echo "  1) $en" >&2; echo "  2) $other" >&2; echo "  3) $none" >&2
        $CAN_BACK && echo "  b) $BACK_TEXT" >&2
        read -r -p "1, 2 or 3 [Enter: as last time]: " answer
        case "$answer" in 1) answer=english ;; 2) answer=other ;; 3) answer=none ;; b) $CAN_BACK && answer=back ;; *) answer="$last" ;; esac
    else
        answer="$last"   # nobody to ask
    fi
    case "$answer" in english|other|none|back) echo "$answer" ;; *) echo "$last" ;; esac
}
WKIND_FILE="$WDIR/language"
WKIND="$(cat "$WKIND_FILE" 2>/dev/null)"
WKIND_ASK=false
# The language Nightfall's menu is set to, if it has been set ("" otherwise).
MENU_LANGUAGE=""
for cfg in "${XDG_DATA_HOME:-$HOME/.local/share}/NightfallFrame/app_state.cfg" \
           "${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/Nightfall/app_state.cfg"; do
    [ -f "$cfg" ] && MENU_LANGUAGE="$(sed -n 's/^language="\([A-Za-z_]*\)".*/\1/p' "$cfg" | head -n 1)" && break
done
if [ "$WKIND" != english ] && [ "$WKIND" != other ]; then
    # Never asked: go by the menu's language, or the headset's own.
    case "${MENU_LANGUAGE:-${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}}" in en*|C|C.*|POSIX|""|auto|system) WKIND=english ;; *) WKIND=other ;; esac
fi
# Asked again when the models of the kind chosen last time aren't all here
# (the next question is about them), or when the menu has since been put
# into another language than English with only English models chosen.
if [ "$WKIND" = english ]; then
    { has_model ggml-base.en.bin 137c40403d78fd54d454da0f9bd998f78703390c && has_model ggml-small.en.bin db8a495a91d927739e50b3fc1cc4c6b8f6c2d022; } || WKIND_ASK=true
    case "$MENU_LANGUAGE" in ""|en*|auto|system) : ;; *) WKIND=other; WKIND_ASK=true ;; esac
else
    { has_model ggml-base.bin 465707469ff3a37a2b9b8d8f89f2f99de7299dac && has_model ggml-small.bin 55356645c2b361a969dfd0ef2c5a50d530afd8d5; } || WKIND_ASK=true
fi
# --speech-models (the "Speech models" button of the last window): ask again
# whatever is installed, so the models for another language can be added once
# the English ones are complete.
case " $* " in *" --speech-models "*) WKIND_ASK=true ;; esac
[ "$ONLY" = speech ] && WKIND_ASK=true
for a in "$@"; do case "$a" in --voice-language=english|--voice-language=other) WKIND="${a#--voice-language=}"; WKIND_ASK=false ;; esac; done
case " $* " in *" --models="*) WKIND_ASK=false ;; esac
WCHOICE_FILE="$WDIR/choice"
WLAST="$(cat "$WCHOICE_FILE" 2>/dev/null)"
# Which to download is the user's choice, none included: both, either alone, or
# none. Asked whenever one is missing, with the last answer already selected,
# so an update is one press of Enter for someone who chose one alone or
# none. --models=both|small|base|none answers it ahead of time. Closing the
# question downloads nothing this time and keeps what is installed.
model_choice() {
    local last="$1" on_both=off on_small=off on_base=off on_none=off answer
    case "$last" in small) on_small=on ;; base) on_base=on ;; none) on_none=on ;; both) on_both=on ;; *) on_small=on ;; esac
    # What is on the headset already is checked first (each file against its
    # SHA-1) and said in the question; nothing that is there is downloaded
    # again, and nothing is ever deleted by a choice.
    local have="neither is installed yet"
    $HAVE_BASE && have="Base is already installed; Small is not"
    $HAVE_SMALL && ! $HAVE_BASE && have="Small is already installed; Base is not"
    local kind="English-only"; [ "$WKIND" = other ] && kind="multilingual"
    have="$have, of the $kind models"
    # On short lines; the window is as wide as its longest line.
    local text="On-headset voice typing turns what you say into text on the headset itself.
It needs a speech model, downloaded once.
Now: $have.
Which do you want?"
    local both="Base and Small (610 MB): Small is more accurate, Base is quicker"
    local small="Small only (466 MB)"
    local base="Base only (142 MB)"
    local none="None (the keyboard's Mic key uses Windows dictation)"
    $HAVE_BASE && both="Base and Small: adds Small (466 MB), which is more accurate" && base="Base only: nothing to download"
    $HAVE_SMALL && ! $HAVE_BASE && both="Base and Small: adds Base (142 MB), which is quicker"
    $HAVE_SMALL && small="Small only: nothing to download"
    { $HAVE_BASE || $HAVE_SMALL; } && none="Nothing more: keep what is installed"
    if command -v kdialog >/dev/null 2>&1; then
        answer="$(kd --title "$DIALOG_TITLE" --radiolist "$(kd_text "$text")" both "$both" $on_both small "$small" $on_small base "$base" $on_base none "$none" $on_none "${BACK_KD[@]}" 2>/dev/null)" || answer="skip"
    elif command -v zenity >/dev/null 2>&1; then
        answer="$(zenity --list --radiolist --title="$DIALOG_TITLE" --text="$text" --width=600 --height=300 \
            --column="" --column="choice" --column="Speech models" --hide-column=2 --print-column=2 \
            "$([ $on_both = on ] && echo TRUE || echo FALSE)" both "$both" \
            "$([ $on_small = on ] && echo TRUE || echo FALSE)" small "$small" \
            "$([ $on_base = on ] && echo TRUE || echo FALSE)" base "$base" \
            "$([ $on_none = on ] && echo TRUE || echo FALSE)" none "$none" "${BACK_ZE[@]}" 2>/dev/null)" || answer="skip"
    elif [ -t 0 ]; then
        echo "$text" >&2
        echo "  1) $both" >&2; echo "  2) $small" >&2; echo "  3) $base" >&2; echo "  4) $none" >&2
        $CAN_BACK && echo "  b) $BACK_TEXT" >&2
        read -r -p "1, 2, 3 or 4 [Enter: as last time]: " answer
        case "$answer" in 1) answer=both ;; 2) answer=small ;; 3) answer=base ;; 4) answer=none ;; b) $CAN_BACK && answer=back ;; *) answer="${last:-small}" ;; esac
    else
        answer="${last:-small}"   # nobody to ask
    fi
    case "$answer" in both|small|base|none|skip|back) echo "$answer" ;; *) echo skip ;; esac
}
MODELS_ARG=""
for a in "$@"; do case "$a" in --models=both|--models=small|--models=base|--models=none) MODELS_ARG="${a#--models=}" ;; esac; done
REMOVED_MODELS=""
LANG_ASKED=false
SKIP_LANG=false
while :; do
    WANT="$MODELS_ARG"
    if $WKIND_ASK && ! $SKIP_LANG; then
        set_back $ICON_CAN_ASK
        WASKED="$(language_choice "$WKIND" "$WLAST")"
        if [ "$WASKED" = back ]; then ask_icon; continue; fi
        LANG_ASKED=true
        # "No speech model": nothing to download, and the next question is not
        # asked; the kind of model last chosen is kept for another time.
        if [ "$WASKED" = none ]; then WANT=none; else WKIND="$WASKED"; fi
    fi
    SKIP_LANG=false
    # "No speech model" with models on the headset offers to delete them
    # (asked; closing the window keeps them).
    if [ "$WANT" = none ] && [ -n "$(installed_models)" ]; then
        WHAVE="$(installed_models)"
        WMB="$(du -cm "$WDIR"/ggml-*.bin 2>/dev/null | tail -n 1 | cut -f1)"
        WDEL_Q="Delete the speech models on the headset?
Installed: $WHAVE (about ${WMB:-?} MB)."
        WDEL=no
        if command -v kdialog >/dev/null 2>&1; then
            kd --title "$DIALOG_TITLE" --yes-label "Delete them" --no-label "Keep them" --yesno "$WDEL_Q" >/dev/null 2>&1 && WDEL=yes
        elif command -v zenity >/dev/null 2>&1; then
            zenity --question --title="$DIALOG_TITLE" --ok-label="Delete them" --cancel-label="Keep them" --text="$WDEL_Q" >/dev/null 2>&1 && WDEL=yes
        elif [ -t 0 ]; then
            read -r -p "$WDEL_Q Delete them? [y/N] " WDEL
            case "$WDEL" in y|Y|yes) WDEL=yes ;; *) WDEL=no ;; esac
        fi
        if [ "$WDEL" = yes ]; then
            rm -f "$WDIR"/ggml-*.bin "$WDIR"/ggml-*.bin.partial
            REMOVED_MODELS="$WHAVE"
            echo "speech models deleted: $WHAVE"
        else
            echo "speech models kept: $WHAVE"
        fi
    fi
    if [ "$WKIND" = other ]; then
        WMODEL="$WDIR/ggml-base.bin"
        WSHA1="465707469ff3a37a2b9b8d8f89f2f99de7299dac"
        WURL="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin"
        WSMALL="$WDIR/ggml-small.bin"
        WSMALL_SHA1="55356645c2b361a969dfd0ef2c5a50d530afd8d5"
        WSMALL_URL="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.bin"
    else
        WMODEL="$WDIR/ggml-base.en.bin"
        WSHA1="137c40403d78fd54d454da0f9bd998f78703390c"
        WURL="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin"
        WSMALL="$WDIR/ggml-small.en.bin"
        WSMALL_SHA1="db8a495a91d927739e50b3fc1cc4c6b8f6c2d022"
        WSMALL_URL="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.en.bin"
    fi
    HAVE_BASE=false; HAVE_SMALL=false
    model_ok "$WMODEL" "$WSHA1" && HAVE_BASE=true
    model_ok "$WSMALL" "$WSMALL_SHA1" && HAVE_SMALL=true
    if [ "$WANT" != none ] && $HAVE_BASE && $HAVE_SMALL; then
        WANT="${WANT:-both}"
        echo "both voice typing models already installed"
    elif [ -z "$WANT" ]; then
        if $LANG_ASKED; then set_back true; else set_back $ICON_CAN_ASK; fi
        WANT="$(model_choice "$WLAST")"
        if [ "$WANT" = back ]; then
            # Back to the language question if it was asked, otherwise the icon's.
            if ! $LANG_ASKED; then ask_icon; SKIP_LANG=true; fi
            continue
        fi
    fi
    break
done
# The steps after the questions take a few seconds: a window says so. Its bar
# only shows that the installer is busy (0 steps): a bar stuck part of the
# way looks like a hang.
progress_start "Finishing the install. Please wait." 0
printf '%s\n' "$WKIND" > "$WKIND_FILE"
echo "speech model kind: $WKIND (installed: $(installed_models))"
# All questions answered: the icon's answer is acted on now.
apply_icon
echo "speech models: $WANT (last time: ${WLAST:-not asked}; installed: base $HAVE_BASE, small $HAVE_SMALL)"
[ "$WANT" != skip ] && printf '%s\n' "$WANT" > "$WCHOICE_FILE"

voice_failed() {   # voice_failed <fetch_model's code>: the only model asked for didn't arrive
    case $1 in
        2) VOICE_PROBLEM="VOICE TYPING IS OFF: its speech model failed its check after downloading and was deleted. Everything else works. Run the installer again to fetch it." ;;
        *) VOICE_PROBLEM="VOICE TYPING IS OFF: its speech model couldn't be downloaded (is the headset online?). Everything else works. Run the installer again: it carries on from where the download stopped." ;;
    esac
}
if { [ "$WANT" = both ] || [ "$WANT" = base ]; } && ! $HAVE_BASE; then
    echo "downloading the voice typing model (142 MB) to $WDIR ..."
    fetch_model "the voice typing model" "$WMODEL" "$WSHA1" "$WURL" 142
    WCODE=$?
    if [ $WCODE = 0 ]; then HAVE_BASE=true; VOICE_MSG="Voice typing model downloaded and verified."; else voice_failed $WCODE; fi
fi
# Free space where the models are kept, in MB. The larger model is only
# fetched with 1 GB to spare: a full disk would stop the download part-way,
# and a nearly full one is no place for it.
WFREE_MB="$(df -Pm "$WDIR" 2>/dev/null | awk 'NR==2 {print $4}')"
if [ "$WANT" = small ] && ! $HAVE_SMALL; then
    if [ -n "$WFREE_MB" ] && [ "$WFREE_MB" -lt 1024 ]; then
        echo "only $WFREE_MB MB free in $WDIR: the Small voice typing model (466 MB) was not downloaded"
        VOICE_PROBLEM="VOICE TYPING IS OFF: its speech model wasn't downloaded, because only $WFREE_MB MB of space is free and Small needs 1 GB. Everything else works. Free some space or choose Base (142 MB), then run the installer again."
    else
        echo "downloading the Small voice typing model (466 MB) to $WDIR ..."
        fetch_model "the voice typing model" "$WSMALL" "$WSMALL_SHA1" "$WSMALL_URL" 466
        WCODE=$?
        if [ $WCODE = 0 ]; then HAVE_SMALL=true; VOICE_MSG="Voice typing model downloaded and verified."; else voice_failed $WCODE; fi
    fi
fi
if [ "$WANT" = both ] && ! $HAVE_SMALL; then
    if [ -n "$VOICE_PROBLEM" ]; then
        echo "the larger voice typing model is left for the next run, with the one that failed"
    elif [ -n "$WFREE_MB" ] && [ "$WFREE_MB" -lt 1024 ]; then
        echo "only $WFREE_MB MB free in $WDIR: the larger voice typing model (466 MB) was not downloaded; Base stays in use"
        VOICE_MSG="${VOICE_MSG:+$VOICE_MSG }Only $WFREE_MB MB of space is free, so the larger voice typing model (466 MB) was not downloaded."
    else
        echo "downloading the larger voice typing model (466 MB) to $WDIR ..."
        if fetch_model "the larger voice typing model" "$WSMALL" "$WSMALL_SHA1" "$WSMALL_URL" 466; then
            HAVE_SMALL=true
            VOICE_MSG="${VOICE_MSG:+$VOICE_MSG }Larger voice typing model downloaded and verified (Advanced Settings > Speech Model)."
        else
            echo "the larger voice typing model was not installed; Base stays in use"
            VOICE_MSG="${VOICE_MSG:+$VOICE_MSG }The larger voice typing model could not be downloaded; run the installer again later and it carries on from where it stopped."
        fi
    fi
fi
# A model of the kind asked for this time that didn't arrive is no reason to
# say voice typing is off while models of the other kind are installed.
if [ -n "$VOICE_PROBLEM" ] && [ -n "$(installed_models)" ]; then
    VOICE_PROBLEM="${VOICE_PROBLEM/VOICE TYPING IS OFF: its speech model/A SPEECH MODEL WAS NOT INSTALLED: it}"
    VOICE_PROBLEM="${VOICE_PROBLEM/Everything else works./Voice typing goes on with what is installed ($(installed_models)).}"
fi
if [ -z "$(installed_models)" ] && [ -z "$VOICE_PROBLEM" ]; then
    # None by choice, or the question was closed with nothing installed.
    VOICE_MSG="On-headset voice typing was not installed (no speech model). Run speech-models.sh in Nightfall's folder whenever you want to add it; the keyboard's Mic key opens Windows dictation meanwhile."
fi
[ -n "$REMOVED_MODELS" ] && VOICE_MSG="Speech models deleted: $REMOVED_MODELS. Run speech-models.sh in Nightfall's folder whenever you want them back; the keyboard's Mic key opens Windows dictation meanwhile."
INSTALLED_NOW="$(installed_models)"
# Wi-Fi power saving (wifi-power-permission.sh says why): asked once, yes or
# no (the answer is remembered; the script in Nightfall's folder asks again
# whenever it is run). Where sudo has a password, SteamOS asks for it too.
if [ -z "$ONLY" ] && [ -f "$DEST/wifi-power-permission.sh" ]; then
    # Its question and SteamOS's password window must not open behind the
    # installer's progress window (the password window was hidden,
    # and the next requests were refused while it waited). The finishing
    # window comes back below.
    progress_stop
    WIFI_PERM_MSG="$(bash "$DEST/wifi-power-permission.sh" --ask 2>/dev/null | tail -n 1)"
    [ -n "$WIFI_PERM_MSG" ] && echo "$WIFI_PERM_MSG"
fi
# A download's window replaced the one for finishing: back to that one.
[ -z "$PROGRESS_REF" ] && [ -z "$ONLY" ] && progress_start "Finishing the install. Please wait." 0
fi   # not --only=icon
apply_icon   # --only=icon (in a full install it was done before the downloads)

VRCMD=/opt/steamvr/bin/linuxarm64/vrcmd
VRSET="$HOME/.config/openvr/config/steamvr.vrsettings"
vr_line() { VR_PARTS="${VR_PARTS:+$VR_PARTS
}  - $1"; }
steamvr_setting() {   # steamvr_setting <key> <value> <words when set> <name> ; adds a line to VR_PARTS
    local have
    have="$(python3 -I -c '
import json, sys
try:
    block = json.load(open(sys.argv[1])).get("steam.app." + sys.argv[2], {})
    value = block.get(sys.argv[3])
    print("" if value is None else int(value))
except Exception:
    print("")' "$VRSET" "$APPNUM" "$1" 2>/dev/null)"
    if [ "$have" = "$2" ]; then
        vr_line "$4: $3"
    elif [ -n "$have" ]; then
        vr_line "$4: $have (your own setting, kept)"
    elif env -u LD_LIBRARY_PATH timeout 20 "$VRCMD" --set-settings-int "steam.app.$APPNUM.$1" "$2" >/dev/null 2>&1; then
        vr_line "$4: $3"
    else
        vr_line "$4: not set (SteamVR refused)"
    fi
}
steamvr_value() {   # steamvr_value <key> ; prints the app's own value, or nothing
    python3 -I -c '
import json, sys
try:
    value = json.load(open(sys.argv[1])).get("steam.app." + sys.argv[2], {}).get(sys.argv[3])
    print("" if value is None else int(value))
except Exception:
    print("")' "$VRSET" "$APPNUM" "$1" 2>/dev/null
}
# The 3D scene's resolution is no longer asked. The flat screen, the
# menu and the keyboard are layers SteamVR draws at the display's sharpness
# whatever this is; it sets only what Nightfall draws itself (backgrounds,
# controllers, and a screen drawn in the scene, as before SteamVR 2.19).
# A first install sets 1728 (cooler); a setting already there is kept, so
# someone who raised it (Advanced Settings > Legacy says when to) keeps it.
# --resolution=1728|2640|3024|3408|keep still sets it ahead of time.
# Sets the 3D scene's resolution (both for a new library
# entry and for an update that leaves the entry alone). Needs APPNUM.
set_resolution() {
    RES_NOW="$(steamvr_value resolutionOverride)"
    RES_WANT=""
    for a in "${SCRIPT_ARGS[@]}"; do case "$a" in --resolution=1728|--resolution=2640|--resolution=3024|--resolution=3408|--resolution=keep) RES_WANT="${a#--resolution=}" ;; esac; done
    [ -z "$RES_WANT" ] && RES_WANT=keep
    [ "$RES_WANT" = keep ] && [ -z "$RES_NOW" ] && RES_WANT=1728
    if [ "$RES_WANT" = keep ] || [ "$RES_WANT" = "$RES_NOW" ]; then
        vr_line "Resolution: ${RES_NOW} per eye$([ "$RES_WANT" = keep ] && echo " (your own setting, kept)")"
    elif env -u LD_LIBRARY_PATH timeout 20 "$VRCMD" --set-settings-int "steam.app.$APPNUM.resolutionOverride" "$RES_WANT" >/dev/null 2>&1; then
        vr_line "Resolution: $RES_WANT per eye"
    else
        vr_line "Resolution: not set (SteamVR refused)"
    fi
}
# The number Nightfall last ran under (it writes it down), which is
# what SteamVR keeps its settings under; .steam_entry otherwise.
app_number() {
    local n
    n="$(head -n 1 "${XDG_DATA_HOME:-$HOME/.local/share}/NightfallFrame/steam_app_id" 2>/dev/null | tr -cd '0-9')"
    [ -z "$n" ] && n="$(head -n 1 "$DEST/.steam_entry" 2>/dev/null | tr -cd '0-9')"
    echo "$n"
}
# SteamVR's "Pause VR when headset is idle" (section "power", key
# pauseCompositorOnStandby; one setting for all of SteamVR, not per app).
# With it on, SteamVR hides the running app whenever the headset's proximity
# sensor says it isn't worn, even for a split second while it is, and the
# picture goes black. Asked only when it is on, and not again after "Leave it
# on" (the answer is in idle-pause-answer). The last window's list has it either way,
# and turns it off or back on.
IDLE_DEFAULTS=/opt/steamvr/resources/settings/default.vrsettings
IDLE_ANSWER_FILE="$DEST/idle-pause-answer"
IDLE_MSG=""
idle_pause() {   # prints on, off, or nothing when it can't be read
    python3 -I -c '
import json, sys
for path in sys.argv[1:]:
    try:
        value = json.load(open(path, encoding="utf-8")).get("power", {}).get("pauseCompositorOnStandby")
    except Exception:
        value = None
    if value is not None:
        print("on" if value else "off")
        break' "$VRSET" "$IDLE_DEFAULTS" 2>/dev/null
}
idle_ask() {   # idle_ask off|on ; result 0: do that
    local yes="Turn it off" no="Leave it on" q="SteamVR's setting \"Pause VR when headset is idle\" is on. If the
headset's sensor thinks you've taken it off, even for a split second, the
picture goes black. It can happen while you're still wearing it.

Turn it off? It applies to all of SteamVR, not only to Nightfall. The headset
may then use more battery while it is set down.
You can change it any time in SteamVR's settings, under Startup / Shutdown."
    if [ "$1" = on ]; then
        yes="Turn it on"; no="Leave it off"
        q="SteamVR's setting \"Pause VR when headset is idle\" is off, so the
picture stays on if the headset's sensor thinks for a moment that you've taken
it off.

Turn it back on? The picture can then go black for a moment, even while you're
wearing the headset. It applies to all of SteamVR, not only to Nightfall."
    fi
    if command -v kdialog >/dev/null 2>&1; then
        kd --title "$DIALOG_TITLE" --yes-label "$yes" --no-label "$no" --yesno "$(kd_text "$q")" >/dev/null 2>&1
    elif command -v zenity >/dev/null 2>&1; then
        zenity --question --title="$DIALOG_TITLE" --width=520 --ok-label="$yes" --cancel-label="$no" --text="$q" >/dev/null 2>&1
    elif [ -t 0 ]; then
        local a; read -r -p "$q [y/N] " a; case "$a" in y|Y|yes) return 0 ;; *) return 1 ;; esac
    else
        return 1
    fi
}
idle_check() {   # idle_check [again: from the last window's list, ask whichever way it is]
    local name="SteamVR's \"Pause VR when headset is idle\"" now to=off flag=false i
    now="$(idle_pause)"
    [ -n "$now" ] || { IDLE_MSG="$name couldn't be read, so it was left alone."; return; }
    if [ "${1:-}" != again ]; then
        [ "$now" = off ] && { IDLE_MSG="$name is off."; return; }
        [ "$(head -n 1 "$IDLE_ANSWER_FILE" 2>/dev/null)" = keep ] && { IDLE_MSG="$name is on (you chose to leave it on)."; return; }
    fi
    if [ ! -x "$VRCMD" ] || ! pgrep -x vrserver >/dev/null; then
        IDLE_MSG="$name is $now. SteamVR isn't running, so it can't be changed from here."; return
    fi
    [ "$now" = off ] && { to=on; flag=true; }
    if ! idle_ask "$to"; then
        [ "$now" = on ] && echo keep > "$IDLE_ANSWER_FILE"
        IDLE_MSG="$name was left $now."; return
    fi
    if [ "$to" = on ]; then echo keep > "$IDLE_ANSWER_FILE"; else rm -f "$IDLE_ANSWER_FILE"; fi
    env -u LD_LIBRARY_PATH timeout 20 "$VRCMD" --set-settings-bool power.pauseCompositorOnStandby "$flag" 2>&1 | head -n 5
    # Believed only once SteamVR's settings file says so (it is written a
    # moment later).
    for i in 1 2 3 4 5 6 7 8 9 10; do
        [ "$(idle_pause)" = "$to" ] && { IDLE_MSG="$name is now $to."; return; }
        sleep 0.5
    done
    IDLE_MSG="$name couldn't be turned $to from here. You can do it in SteamVR's settings, under Startup / Shutdown."
}
if [ -z "$ONLY" ]; then
    # Its question must not open behind the installer's progress window.
    if [ "$(idle_pause)" = on ] && [ "$(head -n 1 "$IDLE_ANSWER_FILE" 2>/dev/null)" != keep ]; then
        progress_stop
        idle_check
        progress_start "Finishing the install. Please wait." 0
    else
        idle_check
    fi
    echo "$IDLE_MSG"
elif [ "$ONLY" = idle ]; then
    idle_check again
fi
# --only: a short window with what changed, and nothing else is done.
if [ -n "$ONLY" ]; then
    progress_stop
    if [ "$ONLY" = icon ]; then DONE_MSG="${ICON_MSG:-Nothing changed.}"
    elif [ "$ONLY" = idle ]; then DONE_MSG="$IDLE_MSG"
    elif [ "$ONLY" = resolution ]; then
        APPNUM="$(app_number)"
        echo "SteamVR settings looked up for app $APPNUM"
        VR_PARTS=""
        if [ -z "$APPNUM" ]; then
            DONE_MSG="Nightfall's Steam library entry wasn't found, so its resolution can't be set from here. You can set it in SteamVR's settings."
        elif [ ! -x "$VRCMD" ] || ! pgrep -x vrserver >/dev/null; then
            DONE_MSG="SteamVR isn't running, so its settings can't be changed now. Nothing changed."
        else
            set_resolution
            DONE_MSG="SteamVR settings for Nightfall:
$VR_PARTS"
        fi
    else DONE_MSG="${VOICE_PROBLEM:+$VOICE_PROBLEM

}${VOICE_MSG:-Speech models now: ${INSTALLED_NOW:-none}.}"
    fi
    echo "$DONE_MSG"
    if command -v kdialog >/dev/null 2>&1; then
        kd --title "$DIALOG_TITLE" --msgbox "$DONE_MSG" >/dev/null 2>&1
    elif command -v zenity >/dev/null 2>&1; then
        zenity --info --title="$DIALOG_TITLE" --width=480 --text="$DONE_MSG" >/dev/null 2>&1
    fi
    exit 0
fi
EXE="\"$DEST/nightfall.sh\""
DIR="\"$DEST\""
# SteamOS starts Steam with its debugging port open (127.0.0.1:8080;
# -cef-enable-debugging in /usr/share/deckard/RUNSTEAM.sh, read on a Steam
# Frame in December 2026), with Developer Mode off too. Should another version keep
# it closed, Steam is handed the entry the way SteamOS's own "Add to
# Steam" does it (steam_add.py). Called when the port failed, with its exit code.
# 0: APPID is the entry's id and STEAM_WAY=add. Otherwise STEAM_RC is the port's
# code and STEAM_ADD says how far it got: "waiting" the first time Steam took it
# without writing it down, "no" when it didn't work.
STEAM_WAY=port
steam_add_try() {
    local id rc
    STEAM_RC=$1; STEAM_ADD=no
    [ "$STEAM_RC" = 3 ] || return 1   # 3: nothing answers on the port
    pgrep -x steam >/dev/null 2>&1 || pgrep -x steamwebhelper >/dev/null 2>&1 || return 1
    echo "Steam's debugging port is closed: adding the entry the way SteamOS's \"Add to Steam\" does."
    if [ -e "$DEST/steam-add-asked" ]; then
        # Handed over by an earlier run: look, but don't add it twice.
        id="$(python3 -I "$DEST/steam_add.py" find "$DEST" "$NAME" "$OLD_NAME")"; rc=$?
    else
        id="$(python3 -I "$DEST/steam_add.py" add "$DEST" "$NAME" "$OLD_NAME")"; rc=$?
        [ $rc = 5 ] && { : > "$DEST/steam-add-asked"; STEAM_ADD=waiting; }
    fi
    if [ $rc != 0 ]; then echo "Add to Steam: not done (code $rc)"; return 1; fi
    rm -f "$DEST/steam-add-asked"
    APPID="${id%%$'\t'*}"; STEAM_WAY=add
    STEAM_TITLE="${id#*$'\t'}"   # what Steam really called it
}
# An update makes no contact with Steam: the headset's volume buttons could
# run away after an install until Steam was restarted (each press taken as a
# button held for a second, only with Nightfall in front), even after an
# install that only connected to Steam's debugging port to look the entry
# up. So once the entry
# is known to be there, and its artwork is the artwork in this package,
# Steam is left alone. .steam_entry is written when the entry is added;
# .art_set is there from every earlier install that set the artwork.
ART_NOW="$(cat "$DEST"/art/*.png 2>/dev/null | md5sum | cut -d' ' -f1)"
SKIP_STEAM=false
if [ "$FORCE_STEAM" != true ] && { [ -f "$DEST/.steam_entry" ] || [ -f "$DEST/.art_set" ]; } \
        && [ "$(cat "$DEST/.art_set" 2>/dev/null)" = "$ART_NOW" ] \
        && [ "$(cat "$DEST/.steam_name" 2>/dev/null)" = "$NAME" ]; then
    SKIP_STEAM=true
fi
if [ "$SKIP_STEAM" = true ]; then
    echo "Library entry unchanged: \"$NAME\" is already in the Steam library with this artwork, so only the app's files were updated (install.sh --steam sets the entry and artwork again)."
    STEAM_MSG="Nightfall is updated. Find \"$NAME\" in your Steam library, under Non-Steam games."
    VR_MSG=""
    # The resolution on an update too, kept if set (the library entry's app
    # number is the one the launcher wrote down).
    APPNUM="$(app_number)"
    echo "SteamVR settings looked up for app $APPNUM"
    VR_PARTS=""
    if [ -n "$APPNUM" ] && [ -x "$VRCMD" ] && pgrep -x vrserver >/dev/null; then
        set_resolution
        VR_MSG="SteamVR settings for Nightfall:
$VR_PARTS"
    fi
    : # the advice is the same after an update that leaves Steam alone.
elif { APPID=$(python3 -I "$DEST/steam_cef.py" "(async()=>{
  const name='$NAME';
  const shortcuts=[...appStore.allApps].filter(a=>a.app_type===1073741824);
  const have=shortcuts.find(a=>a.display_name===name) || shortcuts.find(a=>a.display_name==='$OLD_NAME');
  // An existing shortcut is left exactly as it is: touching it on every
  // reinstall can leave the headset volume buttons running away until a
  // restart, so only a new shortcut gets its settings.
  if (have && $LEAVE && have.display_name===name) return have.appid;
  const id = have ? have.appid : await SteamClient.Apps.AddShortcut(name, '$DEST/nightfall.sh', '$DEST', '');
  SteamClient.Apps.SetShortcutName(id, name);
  SteamClient.Apps.SetShortcutExe(id, '$EXE'.replace(/'/g,''));
  SteamClient.Apps.SetShortcutStartDir(id, '$DIR'.replace(/'/g,''));
  return id;
})()" 2>&1) || steam_add_try $?; }; then
    echo "Steam shortcut \"$NAME\" added/updated (appid $APPID)."
    OLD_APPID="$(head -n 1 "$DEST/.steam_entry" 2>/dev/null)"
    echo "$APPID" > "$DEST/.steam_entry"
    printf '%s\n' "$NAME" > "$DEST/.steam_name"
    # The icon's helper tells SteamVR about the entry by its id; started
    # again if the id is new, so the game page keeps its picture.
    if [ -n "$OLD_APPID" ] && [ "$OLD_APPID" != "$APPID" ] && [ "$(head -n 1 "$DEST/dashboard-icon" 2>/dev/null)" = yes ]; then
        echo "library entry id changed ($OLD_APPID -> $APPID): restarting the icon's helper"
        pkill -u "$(id -u)" -x nightfall-overl >/dev/null 2>&1
        bash "$DEST/overlay/icon-service.sh" on
    fi
    # Library artwork (capsule, header, hero, logo) and icon. Types follow
    # SteamClient.Apps.SetCustomArtworkForApp: 0 capsule, 1 hero, 2 logo, 3 header.
    ART_SUM="$(cat "$DEST"/art/*.png 2>/dev/null | md5sum | cut -d' ' -f1)"
    if [ "$LEAVE" = true ]; then
        echo "Library artwork left as it is (files-only install)."
    elif [ "$STEAM_WAY" = add ]; then
        if python3 -I "$DEST/steam_add.py" art "$DEST" "$APPID"; then
            echo "Library artwork copied into Steam's grid folder."
            echo "$ART_SUM" > "$DEST/.art_set"
        else
            echo "Could not copy the library artwork (the shortcut still works)."
        fi
    elif [ -d "$DEST/art" ]; then
        if python3 -I - "$APPID" "$DEST/art" <<'PY' | python3 -I "$DEST/steam_cef.py" - >/dev/null 2>&1; then
import base64, json, sys
appid, art = int(json.loads(sys.argv[1])), sys.argv[2]
parts = []
for name, kind in (("capsule", 0), ("hero", 1), ("logo", 2), ("header", 3)):
    data = base64.b64encode(open(f"{art}/{name}.png", "rb").read()).decode()
    parts.append(f"try{{await SteamClient.Apps.SetCustomArtworkForApp({appid}, '{data}', 'png', {kind});}}catch(e){{}}")
parts.append(f"try{{SteamClient.Apps.SetShortcutIcon({appid}, {json.dumps(art + '/icon.png')});}}catch(e){{}}")
print("(async()=>{" + "".join(parts) + "return true;})()")
PY
            echo "Library artwork set."
            echo "$ART_SUM" > "$DEST/.art_set"
        else
            echo "Could not set the library artwork (the shortcut still works)."
        fi
    fi
    # SteamVR's video settings for Nightfall alone (SteamVR keeps them per
    # app, under steam.app.<appid> in steamvr.vrsettings):
    #   resolution                1728 unless already set (see set_resolution)
    #   refresh rate 72 Hz        what Nightfall streams at and is tuned for
    # A setting that is already there is left alone, so a choice made in
    # SteamVR's own menu survives reinstalling. They are set through the
    # running SteamVR (vrcmd), as Moonlight XR for Frame's installer does.
    #
    #   motion smoothing off      with it on, SteamVR holds the app at half
    #                             rate whenever a frame runs a little late
    #   frame throttling none     (below)
    # motionSmoothingOverride: 0 is "Use global setting" and 2 is Off (as
    # SteamVR's per-app screen writes them). An older install wrote 0 for
    # off, so a 0 found here is replaced like no setting.
    # Any other number is the user's own choice and is kept.
    # vrpreferences.json in this folder asks for the same three settings the
    # documented way; whether SteamVR reads it for a non-Steam shortcut isn't
    # confirmed.
    APPNUM="$(python3 -I -c 'import json,sys; print(int(json.loads(sys.argv[1])))' "$APPID" 2>/dev/null)"
    VR_PARTS=""
    if [ -n "$APPNUM" ] && [ -x "$VRCMD" ] && pgrep -x vrserver >/dev/null; then
        set_resolution
        steamvr_setting preferredRefreshRate 72 "72 Hz" "Refresh rate"
        case "$(steamvr_value motionSmoothingOverride)" in
            2)    vr_line "Motion smoothing: Off" ;;
            ""|0) if env -u LD_LIBRARY_PATH timeout 20 "$VRCMD" --set-settings-int "steam.app.$APPNUM.motionSmoothingOverride" 2 >/dev/null 2>&1; then
                      vr_line "Motion smoothing: Off"
                  else
                      vr_line "Motion smoothing: not set (SteamVR refused)"
                  fi ;;
            *)    vr_line "Motion smoothing: your own setting, kept" ;;
        esac
        # Frame throttling (SteamVR: Frame Limit > Throttling Behavior). No
        # setting stored is SteamVR's Auto, which can hold Nightfall to 72
        # frames a second on a 144 Hz display; 0 is no throttling (what
        # 144 Hz needed in testing), so an unset one becomes 0. A number
        # already there is the user's own choice and is kept.
        case "$(steamvr_value framesToThrottle)" in
            "") if env -u LD_LIBRARY_PATH timeout 20 "$VRCMD" --set-settings-int "steam.app.$APPNUM.framesToThrottle" 0 >/dev/null 2>&1; then
                    vr_line "Frame throttling: none"
                else
                    vr_line "Frame throttling: Auto, not changed (SteamVR refused; at 144 Hz it can keep Nightfall to 72 a second)"
                fi ;;
            0)  vr_line "Frame throttling: none" ;;
            *)  vr_line "Frame throttling: your own setting, kept" ;;
        esac
        VR_MSG="SteamVR settings for Nightfall:
$VR_PARTS"
    else
        VR_MSG="SteamVR wasn't running, so its settings for Nightfall were left as they are. Run this installer again with SteamVR up to set them."
    fi
    echo "$VR_MSG"
    echo "Launch \"$NAME\" from your Steam library in the headset (under Non-Steam games)."
    STEAM_MSG="Find \"$NAME\" in your Steam library, under Non-Steam games."
    if [ "$STEAM_WAY" = add ]; then
        # Another name than ours can't be changed without the port.
        if [ "$STEAM_TITLE" != "$NAME" ]; then
            echo "Steam calls the entry \"$STEAM_TITLE\""
            printf '%s\n' "$STEAM_TITLE" > "$DEST/.steam_name"
        fi
        STEAM_MSG="Find \"$STEAM_TITLE\" in your Steam library, under Non-Steam games.
Its picture may only show there after the headset's next restart."
    fi
elif [ "$STEAM_ADD" = waiting ]; then
    echo "Handed to Steam, which hasn't written it down yet."
    STEAM_MSG="Nightfall was handed to Steam, but Steam hasn't confirmed it yet. Restart the
headset, wait until Steam is ready, then run install.sh again to finish."
else
    echo "Could not reach Steam to add the shortcut: $APPID"
    STEAM_MSG="Couldn't reach Steam to add the library shortcut. Make sure Steam is running, then run the installer again."
    echo "Make sure Steam is running, then run this installer again."
fi
echo "log: $LOG"

# Tell the user it's done (the installer is usually started by double-click,
# with no terminal to read).
# What the PC needs, for someone installing for the first time.
PC_MSG="On your PC, have a streaming host running: Sunshine, or its variants Apollo or Vibepollo.

Nightfall Frame Meteor on the PC is optional but highly recommended. It adds: AI 3D made on the PC, the headset's microphone and Stream Connection over the wireless adapter. It also includes its own streaming host, a build of Vibepollo made to work with Meteor and Nightfall."
SUMMARY="${VOICE_PROBLEM:+$VOICE_PROBLEM

}Nightfall (Unofficial Steam Frame Port), build $BUILD, is installed.

$STEAM_MSG

$PC_MSG
${VOICE_MSG:+
$VOICE_MSG
}${VR_MSG:+
$VR_MSG
}${ICON_MSG:+
$ICON_MSG
}${IDLE_MSG:+
$IDLE_MSG
}
Details: $LOG"

# The window stays up in the background so that the installer itself can
# finish.
# No "Close desktop" button: the volume buttons work with the desktop open,
# and a desktop slow to log out could restart Steam, ending Nightfall if it
# had been opened in the meantime. Instead a list: Done, or
# one of the questions again (the installed copy of this script asks just
# that one, with its own short window saying what changed), and then the
# list again. Closing the window, Escape or Cancel is Done.
LAST_TITLE="Nightfall (Unofficial Steam Frame Port) installed"
# The window says only that it's installed, where to find it, and any
# problem; the full summary is in the log (in the window it would make it as
# wide as the desktop, with the list's last item scrolled out of sight).
echo "$SUMMARY"
progress_stop
# The PC's part stays on the page: what to run there.
LAST_TEXT="${VOICE_PROBLEM:+$VOICE_PROBLEM

}Nightfall (Unofficial Steam Frame Port), build $BUILD, is installed.
$STEAM_MSG

On your PC, have a streaming host running: Sunshine, Apollo or Vibepollo.
Nightfall Frame Meteor on the PC is optional but highly recommended. It adds:
AI 3D made on the PC, the headset's microphone, Stream Connection over the
wireless adapter, and more. It also includes its own streaming host.

To change an answer, choose it and press OK."
last_window() {
    local text="$LAST_TEXT"
    local pick items
    while true; do
        items=(done "Done")
        items+=(speech "Speech models")
        $ICON_CAN_ASK && items+=(icon "Dashboard icon")
        [ -f "$DEST/wifi-power-permission.sh" ] && items+=(wifi "Wi-Fi power saving")
        [ -n "$(idle_pause)" ] && items+=(idle "Pause VR when headset is idle")
        pick=""
        if command -v kdialog >/dev/null 2>&1; then
            pick="$(kd --title "$LAST_TITLE" --default done --menu "$(kd_text "$text")" "${items[@]}" 2>/dev/null)"
        elif command -v zenity >/dev/null 2>&1; then
            local ze=() i
            for ((i = 0; i < ${#items[@]}; i += 2)); do ze+=("${items[i]}" "${items[i+1]}"); done
            pick="$(zenity --list --title="$LAST_TITLE" --text="$text" --width=640 --height=520 \
                --column=choice --column="" --hide-column=1 --print-column=1 "${ze[@]}" 2>/dev/null)"
        fi
        case "$pick" in
            resolution|speech|icon|idle) bash "$DEST/install.sh" --only="$pick" ;;
            wifi) bash "$DEST/wifi-power-permission.sh" ;;
            *) return 0 ;;
        esac
        text="Nightfall (Unofficial Steam Frame Port), build $BUILD, is installed.

To change another answer, choose it and press OK."
    done
}
last_window >/dev/null 2>&1 &
command -v notify-send >/dev/null 2>&1 && notify-send "Nightfall build $BUILD installed" "$STEAM_MSG" >/dev/null 2>&1
