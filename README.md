# Apex · iPhone dashboard

Open Apex.xcodeproj. Select Apex, an iPhone running iOS 17 or later, and Run. For hardware choose your own development team in Signing & Capabilities.

Swipe left/right to switch dashboards. If you are driving, only change dashboards while parked. Top-right sliders: theme, km/h or mph, and source. First launch is **simulated**. Select GPS outdoors to test phone speed. Missing or stale speed shows dashes, never a measured zero. Always use your vehicle instruments. Tap to toggle controls (hide after five seconds); hold to browse the gallery. Swipe vertically in Slipstream to switch rear views. Motion is illustrative. Settings → Speed source → Tesla uses the existing driver key when available. Horizon is a static landscape. Neither depicts live lanes or navigation.

Tesla (experimental): before enrolling, review driver-key access. VIN is stored in local preferences; key material uses device keychain. Park, enter VIN, choose Pair new key, confirm on vehicle with physical key card, then Connect. Reconnect manually after errors. Remove the driver key via the vehicle's Locks settings before deleting Apex. The app requests drive data, not driving controls. Do not use as a primary speedometer.

Shortcuts: create a personal automation for connecting car Bluetooth or charger, select Apex → Open Dashboard. Unlock if prompted. Opening resumes the selected source, including Demo.

Owner verified earlier build on Model Y: paired, D/R and speed received. Recheck reconnect, unit scaling, dropouts, heat, mount and Siri on each release. Live Activities deferred.

## New instrument
Add a SwiftUI view taking a Panel and register `Face("UniqueName", .orange) { MyDial(p: $0) }` in Catalog.swift. Use `moving: true` for road animation. Keep IDs stable for saved selections. Design at 900 × 400, with top corners clear. Use panel.speed/unit, velocity, sample.gear, sample.power (optional), distance and sample.bend. Never invent data for missing channels. Regenerate ring images using `swift Tools/Bezel.swift`.

## Vehicle artwork

Slipstream uses pre-rendered transparent sprites, not live 3D. Cybertruck has independent dashboard and rear-road cameras in `Tools/Cybertruck.py`. Grand Prix F1 is a red-livery adaptation of Qvist_designs’ licensed F1 concept, not a Ferrari team car. See `ThirdPartyNotices.txt` for source, license and reconstruction details; use `Tools/GrandPrix.py` to regenerate the sprite from the credited GLB.
