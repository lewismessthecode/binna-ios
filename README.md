# Apex — Tesla Dashboard for iPhone

A native landscape iPhone dashboard with 13 instruments, designed for a mounted, unlocked iPhone in a Tesla Model 3/Y. **Apex is independent of Tesla.** Phone GPS works without vehicle pairing; Tesla Bluetooth telemetry is experimental.

![Apex feature poster: dashboard styles, speed sources, and the dashboard gallery](Launch/Film/Apex-Bento-4K.png)

**[Watch the 30-second Apex launch MV](Launch/Film/Apex-Launch-v3.mp4)** · [Open the 4K poster](Launch/Film/Apex-Bento-4K.png) · [Media credits and rebuild instructions](Launch/Film/README.md)

The film and poster use simulated readings. Slipstream is an illustration, not live lanes, navigation, or a safety system. Horizon is a landscape.

## Getting started

1. Open `Apex.xcodeproj` in Xcode. Select the `Apex` scheme and an iPhone on iOS 17 or later. If building for your own phone, select your development team in Signing & Capabilities.
2. On the waiting screen, open **Settings** to configure Tesla Bluetooth, or tap **Use GPS** and allow location access. Neither source shows a number until it has a fresh, valid speed reading.
3. Tap **Try Demo** while parked to preview the dashboards. The screen labels simulated speed throughout. Demo never changes the selected live source. Tap **Exit Demo** to return; a fresh live reading, backgrounding, or Open Dashboard also ends Demo.

Apex restores the last dashboard when live speed is available. If the signal drops during a live session, the selected dashboard stays in place with two dashes, no speed unit, and a quiet status. Live readings resume automatically when the signal returns. A real zero remains a number; missing speed is never displayed as zero or replaced by simulation.

Swipe horizontally to switch one dashboard at a time. Tap a dashboard to reveal controls, or touch and hold to open the gallery. Swipe vertically in Bento for widgets or in Slipstream for vehicle artwork. When motion is detected, the gallery, settings, and vertical browsing are disabled. A dropout does not unlock them; sustained valid zero is required, and if Tesla reported an engaged gear it must report Park. Configuration is available offline on a cold start; set up only while parked. **Drivers: change dashboards only while parked. Always use the vehicle speedometer.**

## Experimental Tesla Bluetooth

While parked, find your VIN under **Controls → Software**, enter it under **Settings → Speed source → Tesla**, and choose **Pair a new driver key** only if you do not already have one. Approve the request on the vehicle touchscreen with your physical key card, then tap **Connect**. Apex stores the VIN in local preferences and the key in the device Keychain. They are not sent to an Apex server.

Pairing grants a **driver key**, not read-only access. Apex requests drive data and does not send driving controls. Disconnecting in Apex does not revoke the key; remove it under **Controls → Locks** on the vehicle touchscreen to revoke access. Use **Connect with existing key** to resume after intentionally disconnecting. Updating over the same bundle ID and signing team keeps app preferences and the existing key.

## Shortcuts

In Shortcuts, create a personal automation triggered by connecting to the car’s audio Bluetooth, then add **Apex → Open Dashboard**. An NFC tag on the mount is another option. Unlock the phone before connecting. The shortcut keeps the selected dashboard and live source. Live Activities and lock-screen support are deferred.

## Development

- Run the session regression checks on macOS: `swiftc Apex/DriveSession.swift Tests/DriveSessionChecks.swift -o /tmp/apex-session-check && /tmp/apex-session-check`.
- Register instruments in `Apex/Catalog.swift` with stable IDs. Design for the shared 900 × 400 `Panel` in `Apex/Faces.swift`. Use `speedAvailability` for missing speed and `unit` for the speed unit. Do not invent data for unavailable channels.
- Warp is abstract motion graphics; Windtunnel is an illustration, not measured airflow. These effects follow current speed, stay still when parked or without a valid reading, and respect Reduce Motion and Low Power Mode.
- Slipstream and Windtunnel use pre-rendered sprites, not live 3D. Cybertruck has separate dashboard and rear-view renders. Grand Prix F1 is an adaptation of Qvist_designs’ licensed concept, not a Ferrari team car. See [Third-party notices](ThirdPartyNotices.txt) and [artwork tools](Tools/) for sources and reproduction details.

## Reproducing artwork

Run `blender --background --python Tools/Cybertruck.py -- --save-model` from the repository root with Blender 4.3 and ImageMagick available. This writes the editable `Cybertruck.blend` locally and replaces both Cyber and Slipstream renders. Review both angles before committing the script and renders together.

To rebuild the Slipstream Model Y and 911 Turbo sprites, get the corresponding GLBs listed in `ThirdPartyNotices.txt` and pass them to `Tools/ModelY.py` and `Tools/Classic930.py` using Blender Python and ImageMagick. `Tools/SlipstreamOrbit.py -- 930 /path/to/930.glb` builds the 72-frame interactive 930 orbit and matching rainbow-road projection; use `-- Countach /path/to/countach.glb` for the Countach orbit. `Tools/Studio.py` rebuilds the Model 3 rear view and turntable frames from the credited, decompressed Model 3 GLB. Run `Tools/ClassicGarage.py Countach /path/to/countach.glb` or `Tools/ClassicGarage.py Stratos /path/to/stratos.glb` under Blender Python to rebuild those rear views. Keep the attribution when distributing the renders.

In Slipstream, swipe vertically while parked to change vehicles, or use the vehicle picker in Settings. Run `Tools/Yellow911.py /path/to/992.glb` with Blender Python to rebuild the yellow 911 rear sprite. The source GLB is linked in `ThirdPartyNotices.txt`.

The `Preview/` captures are inputs to the [launch production scripts](Launch/Film/README.md), not a live gallery of the latest app. Keep ad hoc simulator captures outside the checkout.
