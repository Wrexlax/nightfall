#!/bin/bash
# Lets Nightfall switch the headset's Wi-Fi power saving off while it runs
# (and back on afterwards) on a headset where sudo asks for a password.
# With power saving on, the Wi-Fi can stop carrying any traffic for a minute
# or more right after a stream ends; Nightfall's launcher switches it off for
# the time Nightfall runs. On a headset without a sudo password (SteamOS's
# default) no permission is needed: there your answer, kept in
# wifi-power-answer beside this script, decides.
#
# The permission is one file, /etc/sudoers.d/zz-nightfall-wifi-power, with
# one line that allows exactly these two commands without a password:
#     /usr/bin/iw dev wlan0 set power_save on
#     /usr/bin/iw dev wlan0 set power_save off
# Nothing else. SteamOS's own password window asks before it is added or
# removed; this script never sees the password.
#
# Double-click it (or: bash wifi-power-permission.sh, or the installer's last
# window) to answer the question again, and to add or remove the permission.
#   --switch off|on   (Nightfall's menu) keep that answer and do it now
#   --ask     (the installer) ask only if it is needed and not asked before
#   --remove  (the uninstaller) offer to remove it if it is there
#   add USER / remove   the part SteamOS runs as administrator (via pkexec)
set -u
RULE_FILE=/etc/sudoers.d/zz-nightfall-wifi-power
IW=/usr/bin/iw
TITLE="Nightfall: Wi-Fi power saving"
HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
ANSWER_FILE="$HERE/wifi-power-answer"

# ---- the administrator part (run by pkexec) ----
if [ "${1:-}" = add ] || [ "${1:-}" = remove ]; then
    [ "$(id -u)" = 0 ] || { echo "this part runs as administrator (through pkexec)"; exit 1; }
    if [ "$1" = remove ]; then
        rm -f "$RULE_FILE" "/etc/sudoers.d/.zz-nightfall-wifi-power.new"
        echo "removed"; exit 0
    fi
    user="${2:-}"
    case "$user" in ""|*[!a-z0-9_-]*|-*) echo "not a user name: $user"; exit 1 ;; esac
    id "$user" >/dev/null 2>&1 || { echo "no such user: $user"; exit 1; }
    # A name with a dot is skipped by sudo, so the half-written file is never read.
    tmp="/etc/sudoers.d/.zz-nightfall-wifi-power.new"
    printf '# Added by Nightfall (Unofficial Steam Frame Port): lets it switch Wi-Fi power\n# saving off while it runs. Remove with wifi-power-permission.sh in its folder.\n%s ALL=(root) NOPASSWD: %s dev wlan0 set power_save on, %s dev wlan0 set power_save off\n' \
        "$user" "$IW" "$IW" > "$tmp" || exit 1
    if visudo -cf "$tmp" >/dev/null 2>&1; then
        install -m 0440 -o root -g root "$tmp" "$RULE_FILE" && rm -f "$tmp" && { echo "added"; exit 0; }
    fi
    rm -f "$tmp"; echo "not added (sudo's check refused the line)"; exit 1
fi

# ---- the user's part ----
# What this headset needs: free (sudo has no password), allowed (the
# permission is there), or needed (password, no permission).
state() {
    if timeout 5 sudo -n -l "$IW" dev wlan0 set power_save off >/dev/null 2>&1; then
        echo allowed; return
    fi
    # Password set: needed. Without a terminal sudo can't ask, so with no
    # password it goes through.
    case "$(passwd -S 2>/dev/null | awk '{print $2}')" in P|PS|L|LK) echo needed; return ;; esac
    if timeout 5 setsid -w sudo -k -- true </dev/null >/dev/null 2>&1; then
        echo free; return
    fi
    echo needed
}
gui() { [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v kdialog >/dev/null 2>&1; }
say() { echo "$1"; gui && kdialog --title "$TITLE" --msgbox "$1" >/dev/null 2>&1; }
ask() {   # ask <text> <yes label> <no label>
    if gui; then kdialog --title "$TITLE" --yes-label "$2" --no-label "$3" --yesno "$1" >/dev/null 2>&1; return; fi
    [ -t 0 ] || return 1
    local a; read -r -p "$1 [y/N] " a; case "$a" in y|Y|yes) return 0 ;; *) return 1 ;; esac
}
run_admin() {   # run_admin add|remove
    command -v pkexec >/dev/null 2>&1 || { say "pkexec is missing, so nothing was changed."; return 1; }
    local out rc
    out="$(pkexec "$HERE/wifi-power-permission.sh" "$1" "$(id -un)" 2>&1)"; rc=$?
    # pkexec's own words when it refuses (126: window closed, 127: refused,
    # for example while another password window is still waiting).
    [ $rc = 0 ] || PKEXEC_ERR="pkexec result $rc: $(echo "$out" | head -n 1)"
    return $rc
}
PKEXEC_ERR=""
WHAT="Wi-Fi power saving: with it on, the headset's Wi-Fi can stop working for
a minute or more right after a stream ends. To prevent this, Nightfall switches
it off while it runs and back on when it closes.

This is optional. It uses sudo to run one command for that, and on this headset
sudo has a password, so Nightfall needs your permission. SteamOS will ask for
your password once, in its own window, to add one file
($RULE_FILE) with one line that allows only:
  iw dev wlan0 set power_save on
  iw dev wlan0 set power_save off
Nightfall never sees your password. You can remove the permission any time
with wifi-power-permission.sh in Nightfall's folder, or when uninstalling.

If you prefer not to use sudo, choose Not now and turn it off yourself in
Steam's settings: under Wi-Fi, switch off \"Enable Wi-Fi Power Management\"."

WHAT_FREE="Wi-Fi power saving: with it on, the headset's Wi-Fi can stop working for
a minute or more right after a stream ends, so connecting again may fail.

May Nightfall switch it off while it runs, and back on when it closes?

This is optional. It uses sudo to run one command for that (iw dev wlan0 set
power_save), which needs no password on this headset. If you prefer not to use
sudo, choose No and turn it off yourself in Steam's settings: under Wi-Fi,
switch off \"Enable Wi-Fi Power Management\".

You can change your answer any time in Nightfall: Advanced Settings >
Performance > Wi-Fi Power Saving."
answer() { head -n 1 "$ANSWER_FILE" 2>/dev/null; }

# Nightfall's menu: result 3 when the permission is missing.
if [ "${1:-}" = --switch ]; then
    to="${2:-}"; case "$to" in on|off) ;; *) echo "on or off?"; exit 1 ;; esac
    s="$(state)"
    [ "$s" = needed ] && { echo "sudo has a password and there is no permission"; exit 3; }
    if [ "$s" = allowed ]; then how=n; timeout 5 sudo -n "$IW" dev wlan0 set power_save "$to" </dev/null
    else how=plain; timeout 5 setsid -w sudo "$IW" dev wlan0 set power_save "$to" </dev/null; fi
    now="$(iw dev wlan0 get power_save 2>/dev/null | awk '{print $3}')"
    [ "$now" = "$to" ] || { echo "power saving is still ${now:-unknown}"; exit 1; }
    # nightfall.sh puts it back on at the end when this file is there.
    if [ "$to" = off ]; then echo yes > "$ANSWER_FILE"; echo "$how" > "$HERE/wifi-power-switched"
    else echo no > "$ANSWER_FILE"; rm -f "$HERE/wifi-power-switched"; fi
    echo "power saving is $now"; exit 0
fi

case "${1:-}" in
    --ask)
        s="$(state)"
        case "$s" in
            free)
                case "$(answer)" in
                    yes) echo "Wi-Fi power saving: Nightfall switches it off while it runs (answered before)" ;;
                    no) echo "Wi-Fi power saving: left alone (answered before; wifi-power-permission.sh asks again)" ;;
                    *)
                        if ask "$WHAT_FREE" "Yes" "No"; then
                            echo yes > "$ANSWER_FILE"
                            echo "Wi-Fi power saving: Nightfall switches it off while it runs"
                        else
                            echo no > "$ANSWER_FILE"
                            echo "Wi-Fi power saving: Nightfall leaves it alone"
                        fi ;;
                esac ;;
            allowed) echo "Wi-Fi power saving: Nightfall already has permission to switch it" ;;
            needed)
                if [ "$(head -n 1 "$ANSWER_FILE" 2>/dev/null)" = no ]; then
                    echo "Wi-Fi power saving: permission declined before; not asked again (wifi-power-permission.sh asks)"
                elif ask "$WHAT

Allow it?" "Allow (asks for password)" "Not now"; then
                    if run_admin add >/dev/null && [ "$(state)" = allowed ]; then
                        echo yes > "$ANSWER_FILE"
                        echo "Wi-Fi power saving: permission added"
                    else
                        echo "Wi-Fi power saving: permission not added (password window closed or refused${PKEXEC_ERR:+; $PKEXEC_ERR})"
                    fi
                else
                    echo no > "$ANSWER_FILE"
                    echo "Wi-Fi power saving: permission not given; Nightfall leaves it alone"
                fi ;;
        esac
        exit 0 ;;
    --remove)
        if [ "$(state)" = allowed ] && passwd -S 2>/dev/null | awk '{exit !($2 ~ /^(P|PS|L|LK)$/)}'; then
            if ask "Also remove Nightfall's permission to switch Wi-Fi power saving?
SteamOS asks for your password once." "Remove it" "Keep it"; then
                run_admin remove >/dev/null 2>&1 && echo "Wi-Fi power permission removed" || echo "Wi-Fi power permission not removed"
            else
                echo "Wi-Fi power permission kept ($RULE_FILE)"
            fi
        fi
        exit 0 ;;
esac
# Double-clicked.
s="$(state)"
case "$s" in
    free)
        if ask "$WHAT_FREE" "Yes" "No"; then
            echo yes > "$ANSWER_FILE"; say "Nightfall switches Wi-Fi power saving off while it runs, from its next start."
        else
            echo no > "$ANSWER_FILE"; say "Nightfall leaves Wi-Fi power saving alone, from its next start."
        fi ;;
    allowed)
        if ask "Wi-Fi power saving: with it on, the headset's Wi-Fi can stop working for
a minute or more right after a stream ends, so connecting again may fail.

May Nightfall switch it off while it runs, and back on when it closes?

It already has the permission for that ($RULE_FILE)." "Yes" "No"; then
            echo yes > "$ANSWER_FILE"; say "Nightfall switches Wi-Fi power saving off while it runs, from its next start."
        else
            echo no > "$ANSWER_FILE"
            if ask "Nightfall leaves Wi-Fi power saving alone, from its next start.

Also remove its permission? SteamOS asks for your password once." "Remove it" "Keep it"; then
                run_admin remove >/dev/null 2>&1
                [ "$(state)" = allowed ] && say "The permission is still there (password window closed or refused)." || say "Permission removed."
            fi
        fi ;;
    needed)
        if ask "$WHAT

Allow it?" "Allow (asks for password)" "Not now"; then
            rm -f "$ANSWER_FILE"
            run_admin add >/dev/null
            [ "$(state)" = allowed ] && say "Permission added. Nightfall switches Wi-Fi power saving off while it runs from its next start." || say "Not added (password window closed or refused${PKEXEC_ERR:+; $PKEXEC_ERR}). If a password window is open somewhere, close it and try again."
        else
            echo no > "$ANSWER_FILE"
        fi ;;
esac
