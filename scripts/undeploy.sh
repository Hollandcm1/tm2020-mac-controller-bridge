#!/bin/bash
# Remove everything deploy.sh installed
set -uo pipefail
HUB="$HOME/Library/TrackManiaMacOS"
GAME="$HUB/games/tm-2020/prefix/drive_c/Program Files (x86)/Ubisoft/Ubisoft Game Launcher/games/Trackmania"
PREFIX="$HUB/games/tm-2020/prefix"
WINE=$(ls -d "$HUB"/runtime/*/bin/wine 2>/dev/null | sort -V | tail -1)
launchctl bootout "gui/$(id -u)/ai.jarvispad.bridge" 2>/dev/null
rm -f "$HOME/Library/LaunchAgents/ai.jarvispad.bridge.plist" "$GAME/xinput9_1_0.dll"
if [ -n "$WINE" ]; then
  WINEPREFIX="$PREFIX" "$WINE" reg delete 'HKCU\Software\Wine\DllOverrides' /v xinput9_1_0 /f >/dev/null 2>&1
  WINEPREFIX="$PREFIX" "$WINE" reg delete 'HKCU\Software\Wine\DirectInput\Joysticks' /v "Pro Controller" /f >/dev/null 2>&1
fi
rm -rf "$HUB/jarvispad"
echo "removed. (Wine's builtin xinput9_1_0 stub is back in effect.)"
