# Forensics: how macOS 26.7 broke Switch Pro Controllers under Wine

Environment: MacBook Pro (M1 Max), macOS 26.7.3, TrackMania Mac hub 0.10.0 (SDL-less Wine runtime, `winebus` reads controllers via IOHID only), Nintendo Switch Pro Controller (VID 0x057E / PID 0x2009), USB and Bluetooth.

## Timeline

- Pad worked in TM2020 through the hub (Dec 9–14, 2026).
- No OS update in between (26.7.3 since Nov 29). Machine rebooted Dec 22; GameController asset catalog files touched Dec 21/25 (payloads predate this — inconclusive as the delivery vector).
- Dec 29: every connect produces input garbage in-game.

## Observations

1. `ioreg` shows TWO gamepad-usage HID devices with the pad connected:
   - `Pro Controller` — the real device (usage 1,4 Joystick over USB; 1,5 GamePad over BT)
   - `GamePad-1` — VID 0x045E/PID 0x028E "Microsoft", no transport: an `AppleGCSyntheticDevice` under `AppleGCResource` (IOService plane), i.e. macOS's synthetic compatibility pad.
2. An `IOHIDManager` client (same API family Wine uses) **cannot open/see `GamePad-1` at all** — it only matches the raw `Pro Controller`. The synthetic pad is reserved for GameController-framework consumers.
3. The raw device, once claimed, streams **constantly**: ~365 input events/sec on USB (misparsed as Button page events, values flapping 0/1 — the "random input spam"), ~64/sec on Bluetooth (landing on vendor page 0xFF01, usage 0x30 — i.e. Nintendo full reports misread through the HID descriptor). Idle or in use makes no difference: the pad has been switched into Nintendo's `0x30` streaming mode by the host.
4. The pad's normal event path is terminated by an `IOHIDEventDummyService` — the system deliberately detaches it from the regular HID event flow.
5. The mode is **sticky per connection**: killing the claiming client does not restore sanity until the pad is re-plugged.

## Things that do NOT stop the seizure (all tested, with re-plugs between)

- Deleting the stored controller profile and mappings (`defaults delete com.apple.GameController controllers`) — the daemon recreates a default profile (Share gestures ON) within seconds.
- Turning both Share gestures off (the toggles don't persist on the built-in Default profile; they DO persist on a user-created profile — and the seizure continues anyway).
- Killing `GameOverlayUI` (stays dead; no change after re-plug).
- Quitting the hub app (which links GameController.framework), Safari, Chrome, and Microsoft Teams (long-running potential Gamepad-API clients).
- Restarting the user agent (`gamecontrolleragentd`) and the root daemon (`gamecontrollerd`, via sudo).
- Removing `com.apple.GameOverlayUI` preferences.
- Bluetooth instead of USB (different garbage, same seizure).

Conclusion: on this macOS build the seizure is unconditional for first-party pads. The supported consumer is the GameController framework.

## Confirmations on the output side

- `IOHIDUserDeviceCreateWithProperties` fails even as root — virtual HID devices now require the `com.apple.developer.hid.virtual.device` entitlement, so a user-space "clean virtual pad" readable by Wine is not buildable without Apple-granted signing.
- `Trackmania.exe` imports both `DINPUT8.dll` and `XINPUT9_1_0.dll` — the XInput path is the clean injection point, and `xinput9_1_0` is a four-function API.

Hence the bridge in this repo: GameController framework in, XInput out.
