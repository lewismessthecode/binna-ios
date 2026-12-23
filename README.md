<p align="center">
  <img src="docs/images/binna-icon-rounded.png" width="120" alt="Binna app icon">
</p>

<h1 align="center">Binna</h1>

<p align="center">Turn your iPhone into a Tesla dashboard.</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-17%2B-000000?style=for-the-badge" alt="iOS 17+">
  <img src="https://img.shields.io/badge/SwiftUI-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="SwiftUI">
  <img src="https://img.shields.io/badge/Tesla%20Model%203%20%2F%20Y-CC0000?style=for-the-badge" alt="Tesla Model 3 / Y">
  <img src="https://img.shields.io/badge/10%2B-Dashboards-1F6FEB?style=for-the-badge" alt="10+ Dashboards">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-3DA639?style=for-the-badge" alt="License: MIT"></a>
  <a href="https://binna-waitlist.apps.grok.bot"><img src="https://img.shields.io/badge/Join-Waitlist-111111?style=for-the-badge" alt="Join Waitlist"></a>
</p>

<p align="center">
  <a href="https://binna-waitlist.apps.grok.bot">Waitlist</a>
  ·
  <a href="#getting-started">Getting Started</a>
  ·
  <a href="#experimental-tesla-bluetooth">Tesla Bluetooth</a>
  ·
  <a href="#development">Development</a>
</p>

<p align="center">
  <img src="docs/images/hero-model3-98kmh.jpg" alt="Binna Slipstream dashboard at 98 km/h in Drive, white Model 3 on Rainbow Road" width="920">
</p>

<p align="center">
  <img src="docs/images/demo-3d-skins.gif" alt="Binna Demo showing 3D vehicle switching and live speed on the Slipstream dashboard" width="920">
</p>

<p align="center">
  <img src="docs/images/night-rainbow-6kmh.jpg" alt="Binna Slipstream at night, 6 km/h, mounted in a Tesla" width="920">
</p>

A native landscape iPhone dashboard with 10+ instruments, designed for a mounted, unlocked iPhone in a Tesla Model 3/Y. **Binna is independent of Tesla.** Phone GPS works without vehicle pairing; Tesla Bluetooth telemetry is experimental.

Dashboard UI hero and demo, plus one real-car night photo. Slipstream is an illustration, not live lanes, navigation, or a safety system. Horizon is a landscape.

## Getting started

1. Open `Binna.xcodeproj` in Xcode. Select the `Binna` scheme and an iPhone on iOS 17 or later. If building for your own phone, select your development team in Signing & Capabilities.
2. On the waiting screen, open **Settings** to configure Tesla Bluetooth, or tap **Use GPS** and allow location access. Neither source shows a number until it has a fresh, valid speed reading.
3. Tap **Try Demo** while parked to preview the dashboards. The screen labels simulated speed throughout. Demo never changes the selected live source. Tap **Exit Demo** to return; a fresh live reading, backgrounding, or Open Dashboard also ends Demo.

Binna restores the last dashboard when live speed is available. If the signal drops during a live session, the selected dashboard stays in place with two dashes, no speed unit, and a quiet status. Live readings resume automatically when the signal returns. A real zero remains a number; missing speed is never displayed as zero or replaced by simulation.

Swipe horizontally to switch one dashboard at a time. Tap a dashboard to reveal controls, or touch and hold to open the gallery. Swipe vertically in Bento for widgets or in Slipstream for vehicle artwork. When motion is detected, the gallery, settings, and vertical browsing are disabled. A dropout does not unlock them; sustained valid zero is required, and if Tesla reported an engaged gear it must report Park. Configuration is available offline on a cold start; set up only while parked. **Drivers: change dashboards only while parked. Always use the vehicle speedometer.**

## Experimental Tesla Bluetooth

While parked, find your VIN under **Controls → Software**, enter it under **Settings → Speed source → Tesla**, and choose **Pair a new driver key** only if you do not already have one. Approve the request on the vehicle touchscreen with your physical key card, then tap **Connect**. Binna stores the VIN in local preferences and the key in the device Keychain. They are not sent to a Binna server.

Pairing grants a **driver key**, not read-only access. Binna requests drive data and does not send driving controls. Disconnecting in Binna does not revoke the key; remove it under **Controls → Locks** on the vehicle touchscreen to revoke access. Use **Connect with existing key** to resume after intentionally disconnecting. Updating over the same bundle ID and signing team keeps app preferences and the existing key.

## Shortcuts

In Shortcuts, create a personal automation triggered by connecting to the car’s audio Bluetooth, then add **Binna → Open Dashboard**. An NFC tag on the mount is another option. Unlock the phone before connecting. The shortcut keeps the selected dashboard and live source. Live Activities and lock-screen support are deferred.

## Development

- Run the session regression checks on macOS: `swiftc Binna/DriveSession.swift Tests/DriveSessionChecks.swift -o /tmp/binna-session-check && /tmp/binna-session-check`.
- Register instruments in `Binna/Catalog.swift` with stable IDs. Design for the shared 900 × 400 `Panel` in `Binna/Faces.swift`. Use `speedAvailability` for missing speed and `unit` for the speed unit. Do not invent data for unavailable channels.
- Warp is abstract motion graphics; Windtunnel is an illustration, not measured airflow. These effects follow current speed, stay still when parked or without a valid reading, and respect Reduce Motion and Low Power Mode.
- Slipstream and Windtunnel use pre-rendered sprites, not live 3D. Cybertruck has separate dashboard and rear-view renders. Grand Prix F1 is an adaptation of Qvist_designs’ licensed concept, not a Ferrari team car. See [Third-party notices](ThirdPartyNotices.txt) and [artwork tools](Tools/) for sources and reproduction details.

## Reproducing artwork

Run `blender --background --python Tools/Cybertruck.py -- --save-model` from the repository root with Blender 4.3 and ImageMagick available. This writes the editable `Cybertruck.blend` locally and replaces both Cyber and Slipstream renders. Review both angles before committing the script and renders together.

To rebuild the Slipstream Model Y and 911 Turbo sprites, get the corresponding GLBs listed in `ThirdPartyNotices.txt` and pass them to `Tools/ModelY.py` and `Tools/Classic930.py` using Blender Python and ImageMagick. `Tools/SlipstreamOrbit.py -- 930 /path/to/930.glb` builds the real-time RealityKit 930 USDZ with Blender 5.3; use `-- Countach /path/to/countach.glb` for the Countach USDZ. `Tools/Studio.py` rebuilds the Model 3 rear view and turntable frames from the credited, decompressed Model 3 GLB. Run `Tools/ClassicGarage.py Countach /path/to/countach.glb` or `Tools/ClassicGarage.py Stratos /path/to/stratos.glb` under Blender Python to rebuild those rear views. Keep the attribution when distributing the renders.

In Slipstream, swipe vertically while parked to change vehicles, or use the vehicle picker in Settings. Run `Tools/Yellow911.py /path/to/992.glb` with Blender Python to rebuild the yellow 911 rear sprite. The source GLB is linked in `ThirdPartyNotices.txt`.

The `Preview/` captures are not a live gallery of the latest app. Keep ad hoc simulator captures outside the checkout.

## License

Binna is released under the [MIT License](LICENSE). Third-party artwork remains under the licenses listed in [ThirdPartyNotices.txt](ThirdPartyNotices.txt).
