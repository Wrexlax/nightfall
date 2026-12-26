#!/bin/bash
# Adds Nightfall's icon to SteamVR's dashboard bar, or takes it away.
# Double-click it (or in Konsole: bash ~/Games/NightfallFrame/dashboard-icon.sh).
exec bash "$(cd "$(dirname "$(readlink -f "$0")")" && pwd)/install.sh" --only=icon
