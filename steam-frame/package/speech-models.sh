#!/bin/bash
# Adds, changes or removes the speech models for on-headset voice typing.
# Double-click it (or in Konsole: bash ~/Games/NightfallFrame/speech-models.sh).
exec bash "$(cd "$(dirname "$(readlink -f "$0")")" && pwd)/install.sh" --only=speech
