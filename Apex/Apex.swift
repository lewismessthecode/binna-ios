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
@main struct ApexApp: App {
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
  @AppStorage("face") private var face = Face.allCases[0]
  @AppStorage("metric") private var metric = Locale.current.measurementSystem != .us
  @Environment(\.scenePhase) var phase
  @Environment(\.accessibilityReduceMotion) private var reduced
  @AppStorage("scale") private var scale = 1.0
  @AppStorage("lift") private var lift = 0.0
  @AppStorage("dim") private var dim = 0.0
  @State private var gallery = ProcessInfo.processInfo.arguments.contains("-showCollection")
  @State private var settings = ProcessInfo.processInfo.arguments.contains("-previewSettings")
  @State private var indicator = false
  @State private var hintID = 0
  @State private var editVIN = false
  private var dotCount: Int { face.rawValue == "Bento" ? 3 : face.rawValue == "Slipstream" ? GarageCar.allCases.count : 0 }
  private var dotIndex: Int { face.rawValue == "Bento" ? min(max(page, 0), 2) : GarageCar.allCases.firstIndex(of:model) ?? 0 }
  @AppStorage("stackPage") private var page = 0
  @AppStorage("nightMode") private var nightMode = 0
  @AppStorage("introSeen") private var introSeen = false
  @State private var brightness = UIScreen.main.brightness
  @State private var economical = ProcessInfo.processInfo.isLowPowerModeEnabled
  private var shade:Double {
    let auto = min(0.34,max(0,(0.38-Double(brightness))*1.1))
    return max(dim, nightMode == 0 ? auto : nightMode == 2 ? 0.38 : 0)
  }
  @State private var controls = false
  @AppStorage("garageCar") private var model = GarageCar.sedan
  @State private var haptics = DashboardHaptics()
  private var canEdit: Bool {
    car.source == .demo || (car.sample.fresh(ProcessInfo.processInfo.systemUptime).mph ?? 0) < 0.5
  }
  @State private var confirm = false
  @State private var start = ProcessInfo.processInfo.systemUptime
  var body: some View {
    GeometryReader { geo in
      ZStack {
        Color.black
        TimelineView(
          .animation(
            minimumInterval: settings || gallery
              ? 0.5 : (car.source == .demo ? 0.2 : 0.5),
            paused: phase != .active)
        ) { _ in
          let now = ProcessInfo.processInfo.systemUptime
          let data = car.source == .demo ? Sample.demo(now - start) : car.sample.fresh(now)
          ZStack {
            Panel(face: face, sample: data, metric: metric, distance: !reduced && !economical && !gallery && !settings && phase == .active && face.moving ? -1 : 0)
              .scaleEffect(min(scale, 1 - abs(lift) / 200)).offset(y: lift).overlay(
                Color.black.opacity(shade).allowsHitTesting(false)
              ).id(face).transition(
                .opacity)
            if indicator && dotCount > 0 && canEdit && !settings && !gallery {
              VStack(spacing: 9) {
                ForEach(0..<dotCount,id: \.self) { n in
                  Circle().fill(.white.opacity(n == dotIndex ? 1 : 0.32)).frame(width:7,height:7)
                }
              }.position(x:838,y:200).allowsHitTesting(false).accessibilityHidden(true)
            }
            HStack {
              let missing = car.source != .demo && data.mph == nil
              if missing {
                Label("Speed unavailable", systemImage: "antenna.radiowaves.left.and.right.slash")
                  .foregroundStyle(.secondary)
              } else if controls && car.source != .demo { Text(car.source.rawValue) }
              Spacer()
              if controls && canEdit {
              Button {
                controls = false; gallery = true; haptics.press()
              } label: {
                Image(systemName: "square.grid.2x2").font(.system(size: 21, weight: .semibold)).frame(
                  width: 52, height: 52
                ).contentShape(Rectangle())
              }.accessibilityLabel("Instruments")
              Button {
                controls = false; settings = true; haptics.press()
              } label: {
                Image(systemName: "slider.horizontal.3").font(.system(size: 21, weight: .semibold)).frame(
                  width: 52, height: 52
                ).contentShape(Rectangle())
              }.accessibilityLabel("Settings")
            }
            }.buttonStyle(.plain).padding(.leading, 88).padding(.trailing, 73).font(
              .system(size: 17, weight: .bold, design: .rounded)
            ).foregroundStyle(Color.white.opacity(0.94)).offset(y: -166)
          }.frame(width: 900, height: 400).foregroundStyle(.white)
            .scaleEffect(min(geo.size.width / 900, geo.size.height / 400))
            .frame(width: geo.size.width, height: geo.size.height)
            .onChange(of: canEdit) { _, allowed in
              if !allowed { controls = false; gallery = false; settings = false; confirm = false }
            }
        }
      }.contentShape(Rectangle())
      .onTapGesture { if canEdit { controls.toggle(); hintID += 1 } }
      .onLongPressGesture { if canEdit && !gallery { controls = false; gallery = true; haptics.press() } }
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
        let old = UserDefaults.standard.string(forKey:"face")
        if old == "Tempo" || old == "Dusk" { page = old == "Tempo" ? 1 : 2; face = Face.allCases[0] }
        if !introSeen && car.source == .demo && car.vin.isEmpty { settings = true }
        introSeen = true
      }
      .onChange(of: model) { hintID += 1 }
      .onChange(of: gallery) { if !gallery { hintID += 1 } }
      .task(id: controls) {
        guard controls else { return }
        try? await Task.sleep(for: .seconds(5))
        if !Task.isCancelled && !UIAccessibility.isVoiceOverRunning { controls = false }
      }
      .gesture(
        DragGesture(minimumDistance: 30).onEnded { value in
          let dx = value.translation.width, dy = value.translation.height
          if abs(dy) > abs(dx) * 1.2 {
            guard canEdit else { return }
            if face.rawValue == "Bento" {
              controls = false
              withAnimation(reduced ? nil : .easeOut(duration: 0.22)) { page = (dotIndex + (dy < 0 ? 1 : 2)) % 3 }
              haptics.detent()
            } else if face.rawValue == "Slipstream" {
              controls = false
              let cars = GarageCar.allCases
              let index = cars.firstIndex(of: model) ?? 0
              withAnimation(reduced ? nil : .snappy(duration: 0.32)) {
                model = cars[(index + cars.count + (dy < 0 ? 1 : -1)) % cars.count]
              }
              haptics.detent()
            }
            return
          }
          guard abs(dx) > abs(dy) * 1.2 else { return }
          controls = false
          let items = Face.allCases
          withAnimation(reduced ? nil : .easeInOut(duration: 0.28)) {
            face =
              items[
                ((items.firstIndex(of: face) ?? 0) + items.count
                  + (value.translation.width < 0 ? 1 : -1)) % items.count]
          }
          haptics.press()
        })
    }.ignoresSafeArea().statusBarHidden().persistentSystemOverlays(.hidden)
      .onChange(of: phase, initial: true) { _, p in
        if p != .active { controls = false; haptics.suspend() }
        UIApplication.shared.isIdleTimerDisabled = p == .active
        if p == .active {
          haptics.prepare()
          hintID += 1
          if car.status.isEmpty { car.choose(car.source) }
        } else if p == .background {
          car.stop()
        }
      }
      .onReceive(NotificationCenter.default.publisher(for: OpenDash.showDashboard)) { _ in
        controls = false
        confirm = false
        gallery = false
        settings = false
      }
      .sheet(isPresented: $gallery) {
        CollectionView(face: Binding(get: { face }, set: { newFace in
          guard newFace != face else { return }
          face = newFace
          haptics.press()
        }), metric: metric)
      }
      .sheet(isPresented: $settings) {
        NavigationStack {
          Form {
            Section("Speed source") {
              Picker("Source", selection: Binding(get: { car.source }, set: { if $0 != car.source { car.choose($0); haptics.detent() } })) {
                ForEach(Source.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
              }.pickerStyle(.segmented)
              if car.source == .tesla {
                if !car.valid || editVIN {
                  TextField("17-character VIN",text:$car.vin).textInputAutocapitalization(.characters).autocorrectionDisabled().privacySensitive()
                    .onChange(of:car.vin) { _, value in
                      car.pauseTesla(); car.vin = value.trimmingCharacters(in:.whitespacesAndNewlines).uppercased()
                    }
                  Text("VIN · Controls → Software").font(.footnote).foregroundStyle(.secondary)
                } else {
                  Button { editVIN = true } label: { LabeledContent("VIN",value:"••••  " + String(car.vin.suffix(4))) }
                }
                if car.valid && !editVIN {
                  if !car.status.isEmpty {
                    Label(LocalizedStringKey(car.status), systemImage: car.status == "Connected" ? "checkmark.circle.fill" : "antenna.radiowaves.left.and.right")
                      .foregroundStyle(car.status == "Connected" ? Color.mint : Color.secondary)
                  }
                  if car.pairing {
                    if car.status == "Confirm in car with key card, then tap Connect" {
                      Button("Connect") { car.select(.tesla) }
                    }
                    Button("Cancel pairing") { car.pauseTesla() }
                  } else if car.canDisconnect {
                    Button("Disconnect") { car.pauseTesla() }
                  } else {
                    if car.status != "Pair this phone first" {
                      Button("Connect with existing key") { car.select(.tesla) }
                    }
                    Button("Pair a new driver key") { confirm = true }
                  }
                } else if editVIN && car.valid {
                  Button("Done editing VIN") { editVIN = false }
                } else if !car.vin.isEmpty {
                  Text("Use 17 letters and digits, excluding I, O and Q.").foregroundStyle(.orange)
                }
              } else if car.source == .demo {
                Label("Simulated speed",systemImage:"play.circle.fill").foregroundStyle(.orange)
              } else { Text(LocalizedStringKey(car.status)) }
            }
            Section {
              Picker("Dashboard", selection: Binding(get: { face }, set: {
                if $0 != face { face = $0; haptics.press() }
              })) {
                ForEach(Face.allCases, id: \.self) { Text($0.rawValue).tag($0) }
              }.pickerStyle(.menu)
              Picker("Appearance", selection:$nightMode) {
                Text("Automatic").tag(0); Text("Day").tag(1); Text("Night").tag(2)
              }
              if face.rawValue == "Bento" {
                Picker("Widgets",selection:$page) {
                  Text("Bento").tag(0); Text("Tempo").tag(1); Text("Dusk").tag(2)
                }.pickerStyle(.segmented)
              }
              if face.rawValue == "Slipstream" {
                Picker("Vehicle illustration", selection: Binding(get: { model }, set: {
                  if $0 != model { model = $0; haptics.detent() }
                })) {
                  ForEach(GarageCar.allCases,id: \.self) { Text($0.name).tag($0) }
                }.pickerStyle(.menu)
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
                    Text("Pairing adds a driver key, not a read-only key. Apex uses it to read driving data over Bluetooth.")
                    Text("Remove the key from Controls → Locks on the vehicle touchscreen to revoke it. Disconnecting here does not revoke it.")
                  }
                  Section("On this iPhone") {
                    Text("The VIN is saved in local settings and the private key in the device Keychain. Apex does not send either to a server.")
                    Text("Use GPS for speed without a VIN or vehicle key.")
                  }
                }.navigationTitle("Vehicle privacy")
              } label: { Label("Vehicle privacy", systemImage: "lock.shield") }
              NavigationLink { Form {
                Button("Test haptics") { haptics.press() }
                Section("Artwork") {
              Link("Tesla 2018 Model 3 · Ameer Studio", destination: URL(string: "https://sketchfab.com/3d-models/tesla-2018-model-3-5ef9b845aaf44203b6d04e2c677e444f")!)
              Text("CC BY 4.0 · Adapted materials and studio render.").font(.footnote)
              Text("Car Concept · Eric Chadwick, © 2024 Darmstadt Graphics Group GmbH. Modified materials and rendered for Apex.").font(.footnote)
              Link("Car Concept source", destination: URL(string: "https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CarConcept")!)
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
            Button("Request pairing") { car.select(.tesla, enroll: true) }
          } message: {
            Text(
              "This adds a driver key, not read-only access. While parked, approve on the vehicle touchscreen with your physical key card."
            )
          }
        }
      }
  }
}

private struct StartGuide: View {
  private let zh = Locale.preferredLanguages.first?.hasPrefix("zh") == true
  var body: some View {
    List {
      Section {
        Label(zh ? "在「快捷指令」的「自动化」中点 +，选择蓝牙。" : "In Shortcuts, open Automation, tap + and choose Bluetooth.",systemImage:"1.circle.fill")
        Label(zh ? "选车内音响的蓝牙设备，设置为连接时立即运行。" : "Select your car audio device. Choose Is Connected and Run Immediately.",systemImage:"2.circle.fill")
        Label(zh ? "新建空白自动化，搜索 Apex，添加 Open Dashboard 并保存。" : "Create a blank automation. Search for Apex, add Open Dashboard and save.",systemImage:"3.circle.fill")
        Label(zh ? "也可选择 NFC → 扫描空白标签，命名后添加同一操作。先靠近手机顶部测试，再贴到支架上沿。" : "Alternatively choose NFC, scan a blank tag, name it and add the same action. Test near the top of the phone before sticking it to the mount.",systemImage:"wave.3.right.circle.fill")
        ShortcutsLink()
      } footer: {
        Text(zh ? "解锁后再连接。仪表会沿用上次的样式和数据源，包括模拟模式。" : "Unlock before connecting. Apex keeps the last dashboard and speed source, including Demo.")
      }
      Section(zh ? "放上支架时启动" : "Start on the mount") {
        Text(zh ? "也可以在支架贴 NFC 标签，用扫描标签替代蓝牙触发。若改用充电器触发，在家充电也会启动。" : "Scan an NFC tag on your mount instead of using Bluetooth. A charger trigger also runs when you charge at home.")
      }
    }.navigationTitle(zh ? "上车自动打开" : "Automatic launch")
  }
}
