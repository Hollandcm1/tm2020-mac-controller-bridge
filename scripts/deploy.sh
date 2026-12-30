#!/bin/bash
# Deploy: DLL -> TM game folder, Wine override, daemon -> ~/Library/TrackManiaMacOS/jarvispad + LaunchAgent
set -euo pipefail
cd "$(dirname "$0")/.."
HUB="$HOME/Library/TrackManiaMacOS"
GAME="$HUB/games/tm-2020/prefix/drive_c/Program Files (x86)/Ubisoft/Ubisoft Game Launcher/games/Trackmania"
PREFIX="$HUB/games/tm-2020/prefix"
[ -f build/jarvispad ] && [ -f build/xinput9_1_0.dll ] || { echo "run scripts/build.sh first"; exit 1; }
[ -d "$GAME" ] || { echo "Trackmania game folder not found at: $GAME — is TM2020 installed via the hub?"; exit 1; }
WINE=$(ls -d "$HUB"/runtime/*/bin/wine 2>/dev/null | sort -V | tail -1)
[ -n "$WINE" ] || { echo "hub Wine runtime not found"; exit 1; }

echo "1/4 installing daemon..."
mkdir -p "$HUB/jarvispad"
cp build/jarvispad "$HUB/jarvispad/jarvispad"

echo "2/4 installing DLL into game folder..."
cp build/xinput9_1_0.dll "$GAME/"

echo "3/4 setting Wine DLL override (xinput9_1_0 = native,builtin)..."
WINEPREFIX="$PREFIX" "$WINE" reg add 'HKCU\Software\Wine\DllOverrides' /v xinput9_1_0 /t REG_SZ /d "native,builtin" /f >/dev/null 2>&1

read -r -p "Also hide the raw (garbled) controller from DirectInput? Recommended. [Y/n] " yn
if [ "${yn:-Y}" != "n" ] && [ "${yn:-Y}" != "N" ]; then
  WINEPREFIX="$PREFIX" "$WINE" reg add 'HKCU\Software\Wine\DirectInput\Joysticks' /v "Pro Controller" /t REG_SZ /d disabled /f >/dev/null 2>&1
fi

echo "4/4 installing login service..."
PLIST="$HOME/Library/LaunchAgents/ai.jarvispad.bridge.plist"
cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>ai.jarvispad.bridge</string>
<key>ProgramArguments</key><array><string>$HOME/Library/TrackManiaMacOS/jarvispad/jarvispad</string></array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><true/>
<key>StandardOutPath</key><string>/tmp/jarvispad.log</string>
<key>StandardErrorPath</key><string>/tmp/jarvispad.log</string>
</dict></plist>
PL
launchctl bootout "gui/$(id -u)/ai.jarvispad.bridge" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "DONE. Restart Trackmania, then bind controls in Settings -> Input."
