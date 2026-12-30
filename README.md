# tm2020-mac-controller-bridge

Restore **full analog** Nintendo Switch Pro Controller support in **Trackmania (2020)** running on Apple Silicon Macs via the [TrackMania Mac hub](https://github.com/vakesz/TrackMania-MacOS) — after macOS broke it.

## Symptoms

On recent macOS (observed on **26.7.x**, late 2026), with the game running through the hub's Wine runtime:

- The game receives a **firehose of random button presses** the moment a Switch Pro Controller is plugged in (menus flicker, bindings change by themselves), or
- the controller does **nothing at all**, and
- it used to work fine.

Both USB and Bluetooth are affected. Nothing is wrong with your controller.

## Root cause (short version)

macOS's GameController framework (`gamecontrollerd`) now **seizes first-party pads** (Nintendo/Sony/Xbox) on connect and switches the Pro Controller into Nintendo's full-report protocol (`0x30` mode). Two consequences:

1. The pad's **raw HID stream no longer matches its own HID descriptor** — any app reading it directly (like Wine's `winebus`) decodes garbage: a constant ~365 events/sec of phantom button presses.
2. macOS publishes a clean synthetic pad (`GamePad-1`, an `AppleGCSyntheticDevice`) — but it is **only visible to GameController-framework clients** (and entitled HID readers). Wine cannot see it.

There is **no user-accessible opt-out**: deleting controller profiles, disabling Share gestures, restarting both controller daemons, and eliminating every GC-client app on the system does not stop the seizure. Full investigation log in [FORENSICS.md](FORENSICS.md).

## The fix

Read the pad the way macOS *wants* it read, and hand the result to the game through an interface Wine respects:

```
Pro Controller ──(GameController framework, full analog)──► jarvispad daemon (macOS, user-space)
        │ UDP 127.0.0.1:28900, 120 Hz
        ▼
xinput9_1_0.dll (in the Trackmania game folder, replaces the stub Wine would use)
        │ XInputGetState()
        ▼
Trackmania.exe  — sees a standard Xbox-style pad, analog sticks and triggers intact
```

`Trackmania.exe` natively imports `XINPUT9_1_0.dll`, so the game picks it up like any Xbox pad. No drivers, no kernel extensions, no SIP changes, no entitlements, no sudo. The in-game-folder DLL mechanism is the same one Openplanet uses.

## Install

Requirements: Apple Silicon Mac, Xcode Command Line Tools (`xcode-select --install`), [Homebrew](https://brew.sh), and the TrackMania Mac hub with TM2020 installed.

```sh
brew install mingw-w64          # Windows cross-compiler for the DLL
git clone https://github.com/Hollandcm1/tm2020-mac-controller-bridge.git
cd tm2020-mac-controller-bridge
./scripts/build.sh              # builds the daemon and the DLL
./scripts/deploy.sh             # installs both + a login service for the daemon
```

Then **restart Trackmania** and bind your controls in Settings → Input (it detects a standard gamepad).

If the pad spams garbage via DirectInput on your setup too, hide the raw device from the game (deploy.sh offers this): it sets `HKCU\Software\Wine\DirectInput\Joysticks → "Pro Controller" = "disabled"` in the title's prefix.

## Uninstall

```sh
./scripts/undeploy.sh
```

## Caveats

- **Rumble is not passed through** (the game's XInput rumble calls are accepted and ignored).
- The hub's **Install or Repair** (and possibly large game updates) can remove the DLL from the game folder — just run `./scripts/deploy.sh` again.
- Works for any controller the GameController framework supports (PS5, Xbox, Switch) — the daemon reads whatever extended gamepad is connected.
- If the hub later ships native GameController-framework input, prefer that and uninstall this.

## Repo map

- `src/jarvispad.swift` — macOS daemon (GCController → UDP)
- `src/xinput9_1_0.c` — the replacement XInput DLL (UDP → XInputGetState)
- `src/test_xinput.c` — standalone tester (run under the hub's Wine, no game needed)
- `diagnostics/hid_sniff.swift` — HID event sniffer used to diagnose the seizure; run it to see the garbage stream yourself
- `FORENSICS.md` — the full investigation, for the curious and the searching

## Credits

Diagnosed and built in one long evening by Christopher Holland, pair-debugging with an AI assistant (Jarvis). MIT licensed — use it, fork it, upstream it.
