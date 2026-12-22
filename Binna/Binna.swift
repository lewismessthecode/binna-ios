import AppIntents
import CoreHaptics
import SwiftUI

struct OpenDash: AppIntent {
  static var title: LocalizedStringResource = "Open Dashboard"
  static var openAppWhenRun = true
  @MainActor func perform() async throws -> some IntentResult {
    NotificationCenter.default.post(name: Self.showDashboard, object: nil)
    return .result()
  }
  static let showDashboard = Notification.Name("studio.lewisliu.Apex.openDashboard")
}
struct DashShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: OpenDash(), phrases: ["Open \(.applicationName) dashboard"],
      shortTitle: "Open Dashboard", systemImageName: "speedometer")
  }
}
@main struct BinnaApp: App {
  init() { Face.migrateSelection(in: .standard) }
  var body: some Scene { WindowGroup { Dashboard().preferredColorScheme(.dark) } }
}
/// A single crisp detent for an intentional UI action; never driven by telemetry.
@MainActor private final class DashboardHaptics {
  private let fallback = UIImpactFeedbackGenerator(style: .heavy)
  private let secondary = UIImpactFeedbackGenerator(style: .medium)
  private var engine: CHHapticEngine?

  func prepare() {
    fallback.prepare()
    secondary.prepare()
    guard engine == nil, CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
    do {
      let next = try CHHapticEngine()
      next.playsHapticsOnly = true
      next.isAutoShutdownEnabled = true
      try next.start()
      engine = next
    } catch { engine = nil }
  }

  func press() { play(intensity: 1, sharpness: 0.84, backup: fallback) }
  func detent() { play(intensity: 0.74, sharpness: 0.67, backup: secondary) }

  private func play(intensity: Float, sharpness: Float, backup: UIImpactFeedbackGenerator) {
    do {
      guard let engine else { backup.impactOccurred(); prepare(); return }
      try engine.start()
      let event = CHHapticEvent(eventType: .hapticTransient, parameters: [
        .init(parameterID: .hapticIntensity, value: intensity),
        .init(parameterID: .hapticSharpness, value: sharpness)
      ], relativeTime: 0)
      let pattern = try CHHapticPattern(events: [event], parameters: [])
      try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
    } catch {
      engine = nil
      backup.impactOccurred()
      prepare()
    }
  }

  func suspend() { engine?.stop(completionHandler: nil); engine = nil }
}

struct Dashboard: View {
  @State private var car = Telemetry()
  @AppStorage("face") private var face = Face.slipstream
  @AppStorage("metric") private var metric = Locale.current.measurementSystem != .us
  @Environment(\.scenePhase) var phase
  @Environment(\.accessibilityReduceMotion) private var reduced
  @AppStorage("scale") private var scale = 1.0
  @AppStorage("lift") private var lift = 0.0
  @AppStorage("dim") private var dim = 0.0
  @State private var gallery = false
  @State private var settings = false
  @State private var indicator = false
  @State private var hintID = 0
  @State private var editVIN = false
  private var dotCount: Int { face == .bento ? 3 : face == .slipstream ? GarageCar.allCases.count : 0 }
  private var dotIndex: Int { face == .bento ? min(max(page, 0), 2) : GarageCar.allCases.firstIndex(of:model) ?? 0 }
  @AppStorage("stackPage") private var page = 0
  @AppStorage("nightMode") private var nightMode = 0
  @State private var brightness = UIScreen.main.brightness
  @State private var economical = ProcessInfo.processInfo.isLowPowerModeEnabled
  private var shade:Double {
    let auto = min(0.34,max(0,(0.38-Double(brightness))*1.1))
    return max(dim, nightMode == 0 ? auto : nightMode == 2 ? 0.38 : 0)
  }
  @State private var controls = false
  @AppStorage("garageCar") private var model = GarageCar.sedan
  private enum DragRoute {
    case dashboard, vertical, orbit(start: Double, elevation: Double), vehicleChanged, cancelled
  }
  @State private var dragRoute: DragRoute?
  @GestureState private var dragging = false
  @State private var angle = 0.0
  @State private var elevation = 0.0
  @State private var returnTask: Task<Void, Never>?
  @State private var haptics = DashboardHaptics()
  private var canEdit: Bool { phase == .active && !car.session.motionLocked }
  @State private var confirm = false

  var body: some View {
    GeometryReader { geo in
      TimelineView(.animation(minimumInterval: 0.2, paused: phase != .active)) { _ in
        let now = ProcessInfo.processInfo.systemUptime
        let screen = car.session.screen(at: now)
        ZStack {
          instruments(screen, data: car.session.reading(at: now))
            .transition(.opacity)
        }
        .frame(width: 900, height: 400)
        .foregroundStyle(.white)
        .animation(reduced ? nil : .easeInOut(duration: 0.28), value: screen)
        .overlay(Color.black.opacity(shade).allowsHitTesting(false).accessibilityHidden(true))
        .scaleEffect(min(geo.size.width / 900, geo.size.height / 400))
        .frame(width: geo.size.width, height: geo.size.height)
      }
      .background(.black)
      .task(id:hintID) {
        indicator = true
        do { try await Task.sleep(for:.seconds(3)) } catch { return }
        withAnimation(reduced ? nil : .easeOut(duration:0.35)) { indicator = false }
      }
      .onChange(of: settings) { if !settings { hintID += 1; editVIN = false } }
      .onChange(of: face) { hintID += 1 }
      .onChange(of: page) { hintID += 1 }
      .onReceive(NotificationCenter.default.publisher(for: UIScreen.brightnessDidChangeNotification)) { _ in brightness = UIScreen.main.brightness }
      .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in economical = ProcessInfo.processInfo.isLowPowerModeEnabled }
      .onAppear {
        if let saved = UserDefaults.standard.string(forKey: "garageCar"), GarageCar(rawValue: saved) == nil {
          model = .sedan
        }
      }
      .onChange(of: model) { hintID += 1 }
      .onChange(of: gallery) { if !gallery { hintID += 1 } }
      .task(id: controls) {
        guard controls else { return }
        try? await Task.sleep(for: .seconds(5))
        if !Task.isCancelled && !UIAccessibility.isVoiceOverRunning { controls = false }
      }
    }.ignoresSafeArea().statusBarHidden().persistentSystemOverlays(.hidden)
      .onChange(of: phase, initial: true) { _, p in
        if p != .active { controls = false; haptics.suspend() }
        UIApplication.shared.isIdleTimerDisabled = p == .active
        if p == .active {
          haptics.prepare()
          hintID += 1
          car.resume()
        } else if p == .background {
          closeOverlays()
          car.stop()
        }
      }
      .onChange(of: car.session.motionLocked) { _, locked in
        if locked { closeOverlays() }
      }
      .onReceive(NotificationCenter.default.publisher(for: OpenDash.showDashboard)) { _ in
        closeOverlays()
        car.endDemo()
      }
      .sheet(isPresented: $gallery) {
        CollectionView(face: Binding(get: { face }, set: { newFace in
          guard canEdit, newFace != face else { return }
          face = newFace
          haptics.press()
        }), metric: metric)
      }
      .sheet(isPresented: $settings) {
        NavigationStack {
          Form {
            Section("Speed source") {
              Picker("Source", selection: Binding(get: { car.source }, set: { if canEdit && $0 != car.source { car.choose($0); haptics.detent() } })) {
                ForEach(Source.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
              }.pickerStyle(.segmented)
              if car.source == .tesla {
                if !car.valid || editVIN {
                  TextField("17-character VIN", text: Binding(get: { car.vin }, set: car.updateVIN))
                    .textInputAutocapitalization(.characters).autocorrectionDisabled().privacySensitive()
                  Text("VIN · Controls → Software").font(.footnote).foregroundStyle(.secondary)
                } else {
                  Button { editVIN = true } label: { LabeledContent("VIN",value:"••••  " + String(car.vin.suffix(4))) }
                }
                if car.valid && !editVIN {
                  if let status = car.status {
                    Label(LocalizedStringKey(status.rawValue), systemImage: status == .connected ? "checkmark.circle.fill" : "antenna.radiowaves.left.and.right")
                      .foregroundStyle(status == .connected ? Color.mint : Color.secondary)
                  }
                  if car.pairing {
                    if car.status == .confirmKey {
                      Button("Connect") { car.connectTesla() }
                    }
                    Button("Cancel pairing") { car.pauseTesla() }
                  } else if car.canDisconnect {
                    Button("Disconnect") { car.pauseTesla() }
                  } else {
                    if car.status != .needsKey {
                      Button("Connect with existing key") { car.connectTesla() }
                    }
                    Button("Pair a new driver key") { confirm = true }
                  }
                } else if editVIN && car.valid {
                  Button("Done editing VIN") { editVIN = false }
                } else if !car.vin.isEmpty {
                  Text("Use 17 letters and digits, excluding I, O and Q.").foregroundStyle(.orange)
                }
              } else if let status = car.status {
                Text(LocalizedStringKey(status.rawValue))
                if status == .gpsPermission {
                  Button("Open iPhone Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                  }
                }
              }
              if canEdit && car.session.screen(at: ProcessInfo.processInfo.systemUptime) == .waiting {
                Button("Try Demo") {
                  guard car.beginDemo() else { return }
                  settings = false
                  haptics.press()
                }
              }
            }
            Section {
              Picker("Dashboard", selection: Binding(get: { face }, set: {
                if $0 != face { face = $0; haptics.press() }
              })) {
                ForEach(Face.allCases, id: \.self) { Text($0.name).tag($0) }
              }.pickerStyle(.menu)
              Picker("Appearance", selection:$nightMode) {
                Text("Automatic").tag(0); Text("Day").tag(1); Text("Night").tag(2)
              }
              if face == .bento {
                Picker("Widgets",selection:$page) {
                  Text("Bento").tag(0); Text("Tempo").tag(1); Text("Dusk").tag(2)
                }.pickerStyle(.segmented)
              }
              if face == .slipstream {
                Picker("Vehicle illustration", selection: Binding(get: { model }, set: {
                  if canEdit && $0 != model { model = $0; haptics.detent() }
                })) {
                  ForEach(GarageCar.allCases, id: \.self) { Text($0.name).tag($0) }
                }.pickerStyle(.menu).disabled(!canEdit)
                if model != .stratos && model != .neon {
                  PaintPicker(car: model).id(model).disabled(!canEdit)
                }
              }
              Picker("Speed", selection: $metric) {
                Text("km/h").tag(true)
                Text("mph").tag(false)
              }
              NavigationLink {
                Form {
                  Panel(face: face, sample: .demo(4), metric: metric, distance: 0.3).scaleEffect(
                    min(scale, 1 - abs(lift) / 200)
                  ).offset(y: lift).overlay(Color.black.opacity(shade)).background(.black).scaleEffect(
                    0.3
                  ).frame(width: 270, height: 120).accessibilityLabel("Preview")
                  LabeledContent("Size") { Slider(value: $scale, in: 0.82...1) }
                  LabeledContent("Height") { Slider(value: $lift, in: -35...35) }
                  LabeledContent("Dim") { Slider(value: $dim, in: 0...0.65) }
                  Button("Reset display") {
                    scale = 1
                    lift = 0
                    dim = 0
                  }
                }.navigationTitle("Mount & dimming")
              } label: { Text("Mount & dimming") }
            } header: {
              Text("Display")
            } footer: {
              Text("Drivers: change dashboards only while parked. Always use your vehicle’s speedometer. Slipstream is an illustration.")
            }

            Section {
              NavigationLink { StartGuide() } label: {
                Label(Locale.preferredLanguages.first?.hasPrefix("zh") == true ? "上车自动打开" : "Open automatically in the car", systemImage: "car.fill")
              }
              NavigationLink {
                List {
                  Section("Driver key") {
                    Text("Pairing adds a driver key, not a read-only key. Binna uses it to read driving data over Bluetooth.")
                    Text("Remove the key from Controls → Locks on the vehicle touchscreen to revoke it. Disconnecting here does not revoke it.")
                  }
                  Section("On this iPhone") {
                    Text("The VIN is saved in local settings and the private key in the device Keychain. Binna does not send either to a server.")
                    Text("Use GPS for speed without a VIN or vehicle key.")
                  }
                }.navigationTitle("Vehicle privacy")
              } label: { Label("Vehicle privacy", systemImage: "lock.shield") }
              NavigationLink { Form {
                Button("Test haptics") { haptics.press() }
                Section("Artwork") {
              Link("Tesla 2018 Model 3 · Ameer Studio", destination: URL(string: "https://sketchfab.com/3d-models/tesla-2018-model-3-5ef9b845aaf44203b6d04e2c677e444f")!)
              Text("CC BY 4.0 · Adapted materials and studio render.").font(.footnote)
              Link("2021 Model Y · 763468712", destination: URL(string: "https://sketchfab.com/3d-models/tesla-model-y-2021-c0a86cac582d4b33aba0fb1b1912d970")!)
              Text("CC BY 4.0 · Repainted and rendered for Slipstream.").font(.footnote)
              Link("Yellow 911 study · WillItBlender", destination: URL(string: "https://willitblender.dev/assets/631920c3-eed7-415e-a7b6-c936a14dd682")!)
              Text("CC0 1.0 · Repainted, debadged and rendered for Binna.").font(.footnote)
              Link("1975 911 Turbo · Karol Miklas", destination: URL(string: "https://sketchfab.com/3d-models/free-1975-porsche-911-930-turbo-8568d9d14a994b9cae59499f0dbed21e")!)
              Text("CC BY 4.0 · Repainted and rendered for Slipstream.").font(.footnote)
              Link("Countach LP500S · SDC Performance, wheels by Lexyc16", destination: URL(string: "https://sketchfab.com/3d-models/lamborghini-countach-lp500s-special-500k-views-32e9ee8d129e4c2992e1753b4fc3094c")!)
              Text("CC BY 4.0 · Repainted and rendered for Slipstream.").font(.footnote)
              Link("AE86 Trueno · Martin Trafas", destination: URL(string: "https://sketchfab.com/3d-models/a5737bf3cc9b4179a6e5ebe173ff70d9")!)
              Link("Cybertruck · A Certain Duck", destination: URL(string: "https://sketchfab.com/3d-models/1ab0c3f248fa47019c4311abce9731a0")!)
              Text("CC BY 4.0 · Repainted and rendered for Slipstream.").font(.footnote)
              Link("Stratos HF · James Slater", destination: URL(string: "https://sketchfab.com/3d-models/lancia-stratos-hf-rally-alitalia-livery-76dfbe905346419d817fa03d1e46e547")!)
              Link("Cyberpunk car · 4d_Bob", destination: URL(string: "https://sketchfab.com/3d-models/b4301ff99d214d16a7a43708a5866bf0")!)
              Text("CC BY 4.0 · Original liveries, adapted for rotating wheels.").font(.footnote)
              Link("Ferrari F40 · Black Snow", destination: URL(string: "https://sketchfab.com/3d-models/ferrari-f40-52a66c41cfcd4f999fb1b1c49bf24d70")!)
              Link("BMW M3 E30 · Artem P", destination: URL(string: "https://sketchfab.com/3d-models/bmw-m3-e30-6d67d12a2abe4e119842f65e46fa2f67")!)
              Link("CC BY 4.0 · Adapted paint, lamps and rolling wheels.", destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!).font(.footnote)
              Link("F1 2026 concept · Qvist_designs", destination: URL(string: "https://sketchfab.com/3d-models/f1-2026-concept-polygon-model-ea3bde709b1e4dc9b0ec8557d106ed42")!)
              Text("CC BY 4.0 · Assembly adaptation via filan214. Repainted and rendered for Slipstream.").font(.footnote)
              Link("CC BY 4.0", destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
            }
              }.navigationTitle("About") } label: { Label("About", systemImage:"info.circle") }
            }
          }.navigationTitle("Settings").navigationBarTitleDisplayMode(.inline).toolbar {
            Button("Done") { settings = false }
          }
          .alert("Add a driver key?", isPresented: $confirm) {
            Button("Cancel", role: .cancel) {}
            Button("Request pairing") { car.connectTesla(enroll: true) }
          } message: {
            Text(
              "This adds a driver key, not read-only access. While parked, approve on the vehicle touchscreen with your physical key card."
            )
          }
        }
      }
  }

  private func closeOverlays() {
    controls = false
    confirm = false
    gallery = false
    settings = false
    editVIN = false
  }

  private func openSettings() {
    guard canEdit else { return }
    controls = false
    settings = true
    haptics.press()
  }

  private func openGallery() {
    guard canEdit else { return }
    controls = false
    gallery = true
    haptics.press()
  }

  private var noDataStatus: LocalizedStringKey {
    if car.pairing { return "Pairing in progress" }
    guard let status = car.status else {
      return car.source == .gps ? "Waiting for GPS" : "Waiting for vehicle data"
    }
    switch status {
    case .gpsPermission:
      return "Enable location in Settings"
    case .weakGPS:
      return "Weak GPS"
    case .gpsUnavailable:
      return "GPS unavailable"
    case .gpsActive:
      return car.source == .gps ? "GPS signal lost" : "Waiting for vehicle data"
    case .waitingForGPS:
      return "Waiting for GPS"
    case .waitingForData, .connected:
      return "Waiting for vehicle data"
    default:
      return LocalizedStringKey(status.rawValue)
    }
  }

  private var orbitCar: GarageCar? {
    guard canEdit, face == .slipstream else { return nil }
    let now = ProcessInfo.processInfo.systemUptime
    return car.session.screen(at: now) == .demo || car.session.reading(at: now).mph == 0 ? model : nil
  }

  private func resetOrbit() {
    returnTask?.cancel()
    returnTask = nil
    angle = 0
    elevation = 0
    if case .orbit = dragRoute { dragRoute = .cancelled }
  }

  private func returnToRear() {
    let height = elevation
    let start = angle.remainder(dividingBy: 360)
    returnTask = Task { @MainActor in
      do {
        try await Task.sleep(for: .seconds(2))
        if !reduced {
          for frame in 1...40 {
            try await Task.sleep(for: .milliseconds(16))
            try Task.checkCancellation()
            let t = Double(frame) / 40
            let remaining = 1 - t * t * (3 - 2 * t)
            angle = start * remaining
            elevation = height * remaining
          }
        }
        try Task.checkCancellation()
        angle = 0
        elevation = 0
        returnTask = nil
      } catch { return }
    }
  }

  private func switchVehicle(up: Bool) {
    guard canEdit else { return }
    controls = false
    resetOrbit()
    model = model.advanced(by: up ? 1 : -1)
    haptics.detent()
  }

  private func instruments(_ screen: DriveSession.Screen, data: Sample) -> some View {
    let noData = screen == .waiting || screen == .interrupted
    let panelScale = min(scale, 1 - abs(lift) / 200)
    let carRegion = CGRect(x: 450 + (623 - 450 - 120) * panelScale,
                           y: 200 + lift + (235 - 200 - 75) * panelScale,
                           width: 240 * panelScale, height: 150 * panelScale)
    return ZStack {
      Panel(face: face, sample: data, metric: metric, distance: data.mph != nil && !reduced && !economical && !gallery && !settings && phase == .active && face.moving ? -1 : 0, demo: screen == .demo, garageCar: face == .slipstream ? model : nil)
        .environment(\.slipstreamAngle, angle)
        .environment(\.roadElevation, elevation)
        .environment(\.dashboardRoad, true)
        .scaleEffect(panelScale).offset(y: lift)
        .id(face).transition(.opacity)
      if indicator && dotCount > 0 && canEdit && !settings && !gallery {
        VStack(spacing: 9) {
          ForEach(0..<dotCount, id: \.self) { n in
            Circle().fill(.white.opacity(n == dotIndex ? 1 : 0.32)).frame(width: 7, height: 7)
          }
        }.position(x: 838, y: 200).allowsHitTesting(false).accessibilityHidden(true)
      }
      HStack(spacing: 4) {
        if noData {
          Text(noDataStatus).foregroundStyle(.white.opacity(0.66))
        } else {
          switch screen {
          case .demo:
            Text("Simulated speed").foregroundStyle(.white.opacity(0.76))
          case .live:
            if controls { Text(car.source.rawValue) }
          case .waiting, .interrupted:
            EmptyView()
          }
        }
        Spacer()
        if screen == .demo {
          Button("Exit Demo") {
            closeOverlays()
            car.endDemo()
            haptics.detent()
          }.padding(.horizontal, 14).frame(minHeight: 52).contentShape(Rectangle())
        }
        if noData && canEdit {
          Button(action: openSettings) {
            Image(systemName: "slider.horizontal.3").font(.system(size: 21, weight: .semibold))
              .frame(width: 52, height: 52).contentShape(Rectangle())
          }.accessibilityLabel("Settings")
        } else if controls && canEdit {
          Button(action: openGallery) {
            Image(systemName: "square.grid.2x2").font(.system(size: 21, weight: .semibold))
              .frame(width: 52, height: 52).contentShape(Rectangle())
          }.accessibilityLabel("Instruments")
          Button(action: openSettings) {
            Image(systemName: "slider.horizontal.3").font(.system(size: 21, weight: .semibold))
              .frame(width: 52, height: 52).contentShape(Rectangle())
          }.accessibilityLabel("Settings")
        }
      }.buttonStyle(.plain).padding(.leading, 88).padding(.trailing, 73)
        .font(.system(size: 17, weight: .semibold)).offset(y: -166)
    }
    .contentShape(Rectangle())
    .onTapGesture { if canEdit { controls.toggle(); hintID += 1 } }
    .onLongPressGesture { if !noData { openGallery() } }
    .onChange(of: orbitCar) { resetOrbit() }
    .onChange(of: screen) { resetOrbit() }
    .onDisappear { resetOrbit() }
    .onChange(of: dragging) {
      if !dragging, dragRoute != nil {
        if case .orbit = dragRoute { resetOrbit() }
        dragRoute = nil
      }
    }
    .gesture(
      DragGesture(minimumDistance: 12)
        .updating($dragging) { _, active, _ in active = true }
        .onChanged { value in
          guard phase == .active else { return }
          let dx = value.translation.width, dy = value.translation.height
          let onCar = carRegion.contains(value.startLocation) && orbitCar != nil
          if dragRoute == nil {
            if onCar && max(abs(dx), abs(dy)) < 18 { return }
            if abs(dy) > abs(dx) * (onCar ? 0.92 : 1.2) {
              dragRoute = .vertical
            } else if abs(dx) > abs(dy) * 1.2 {
              if onCar {
                returnTask?.cancel()
                returnTask = nil
                dragRoute = .orbit(start: angle, elevation: elevation)
              } else {
                dragRoute = .dashboard
              }
            }
          }
          if face == .slipstream, case .vertical = dragRoute,
             canEdit, abs(dy) >= 36, abs(dy) > abs(dx) * 1.4 {
            dragRoute = .vehicleChanged
            switchVehicle(up: dy < 0)
          }
          if case let .orbit(start, height) = dragRoute {
            guard orbitCar != nil else { resetOrbit(); return }
            angle = start - Double(dx) / panelScale
            elevation = min(75, max(-6, height - Double(dy) * 0.62 / panelScale))
          }
        }
        .onEnded { value in
          defer { dragRoute = nil }
          guard phase == .active else { return }
          let dx = value.translation.width, dy = value.translation.height
          if case .vehicleChanged = dragRoute { return }
          if face == .slipstream, abs(dy) >= 30, abs(dy) > abs(dx) * 1.4 {
            if case .orbit = dragRoute { resetOrbit() }
            if dragRoute != nil { dragRoute = .vertical }
          }
          switch dragRoute {
          case .orbit:
            guard orbitCar != nil else { resetOrbit(); return }
            returnToRear()
          case .vertical:
            guard canEdit, abs(dy) >= 30 else { return }
            if face == .bento {
              controls = false
              withAnimation(reduced ? nil : .easeOut(duration: 0.22)) { page = (dotIndex + (dy < 0 ? 1 : 2)) % 3 }
              haptics.detent()
            } else if face == .slipstream {
              switchVehicle(up: dy < 0)
            }
          case .dashboard:
            guard abs(dx) >= 30 else { return }
            controls = false
            let items = Face.allCases
            withAnimation(reduced ? nil : .easeInOut(duration: 0.28)) {
              face =
                items[
                  ((items.firstIndex(of: face) ?? 0) + items.count
                    + (dx < 0 ? 1 : -1)) % items.count]
            }
            haptics.press()
          case .vehicleChanged, .cancelled, nil:
            break
          }
        })
  }

}

private struct StartGuide: View {
  private let zh = Locale.preferredLanguages.first?.hasPrefix("zh") == true
  var body: some View {
    List {
      Section {
        Label(zh ? "在「快捷指令」的「自动化」中点 +，选择蓝牙。" : "In Shortcuts, open Automation, tap + and choose Bluetooth.",systemImage:"1.circle.fill")
        Label(zh ? "选车内音响的蓝牙设备，设置为连接时立即运行。" : "Select your car audio device. Choose Is Connected and Run Immediately.",systemImage:"2.circle.fill")
        Label(zh ? "新建空白自动化，搜索 Binna，添加 Open Dashboard 并保存。" : "Create a blank automation. Search for Binna, add Open Dashboard and save.",systemImage:"3.circle.fill")
        Label(zh ? "也可选择 NFC → 扫描空白标签，命名后添加同一操作。先靠近手机顶部测试，再贴到支架上沿。" : "Alternatively choose NFC, scan a blank tag, name it and add the same action. Test near the top of the phone before sticking it to the mount.",systemImage:"wave.3.right.circle.fill")
        ShortcutsLink()
      } footer: {
        Text(zh ? "解锁后再连接。仪表会沿用上次的样式和实时速度来源。" : "Unlock before connecting. Binna keeps the last dashboard and live speed source.")
      }
      Section(zh ? "放上支架时启动" : "Start on the mount") {
        Text(zh ? "也可以在支架贴 NFC 标签，用扫描标签替代蓝牙触发。若改用充电器触发，在家充电也会启动。" : "Scan an NFC tag on your mount instead of using Bluetooth. A charger trigger also runs when you charge at home.")
      }
    }.navigationTitle(zh ? "上车自动打开" : "Automatic launch")
  }
}
