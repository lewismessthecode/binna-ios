import Combine
import SwiftUI
import RealityKit

extension EnvironmentValues {
  @Entry var slipstreamAngle = 0.0
  @Entry var roadElevation = 0.0
  @Entry var dashboardRoad = false
}

enum CoachPaint: String, CaseIterable {
  case graphite = "Graphite", pearl = "Pearl White", red = "Carmine", blue = "Ocean Blue"

  case yellow = "Sun Yellow", silver = "Satin Silver", scarlet = "Racing Red"

  var color: UIColor {
    switch self {
    case .yellow: UIColor(red: 1, green: 0.73, blue: 0.015, alpha: 1)
    case .silver: UIColor(red: 0.72, green: 0.75, blue: 0.79, alpha: 1)
    case .scarlet: UIColor(red: 0.94, green: 0.065, blue: 0.018, alpha: 1)
    case .graphite: UIColor(white: 0.105, alpha: 1)
    case .pearl: UIColor(red: 0.92, green: 0.94, blue: 0.97, alpha: 1)
    case .red: UIColor(red: 0.82, green: 0.045, blue: 0.09, alpha: 1)
    case .blue: UIColor(red: 0.06, green: 0.32, blue: 0.71, alpha: 1)
    }
  }
}

private extension GarageCar {
  var paintPreference: AppStorage<CoachPaint> {
    let key = self == .turbo ? "930" : rawValue
    let color: CoachPaint = switch self {
    case .turbo: .graphite
    case .f40: .scarlet
    case .m3: .blue
    case .formula: .silver
    case .pickup: .silver
    case .sedan, .countach, .trueno, .stratos, .neon: .pearl
    }
    return AppStorage(wrappedValue: color, "paint" + key)
  }
}

struct PaintPicker: View {
  @AppStorage private var selection: CoachPaint
  init(car: GarageCar) { _selection = car.paintPreference }
  var body: some View {
    Picker("Body paint", selection: $selection) {
      ForEach(CoachPaint.allCases, id: \.self) { paint in
        Text(LocalizedStringKey(paint.rawValue)).tag(paint)
      }
    }.pickerStyle(.menu)
  }
}

private struct RearCamera {
  let pitch: Double
  var distance: Float = 11.6
  var targetHeight: Float = 0.94
  var fieldOfView: Float = 34

  static func pose(for car: GarageCar) -> Self {
    // Same rear centerline. Give tall bodies room and let lower cars show their shoulders.
    switch car {
    case .sedan: Self(pitch: 32, distance: 11.7)
    case .pickup: Self(pitch: 28, distance: 12.4, targetHeight: 1.05)
    case .turbo: Self(pitch: 23, distance: 9.1, fieldOfView: 43)
    case .countach: Self(pitch: 31, distance: 11.5)
    case .trueno: Self(pitch: 32, distance: 11.6)
    case .stratos: Self(pitch: 32, distance: 11.4)
    case .neon: Self(pitch: 29, distance: 11.7)
    case .f40: Self(pitch: 32, distance: 11.6)
    case .m3: Self(pitch: 34)
    case .formula: Self(pitch: 34, distance: 12.0)
    }
  }
}

struct SlipstreamOrbit: View {
  @AppStorage private var f40: CoachPaint
  @AppStorage private var m3: CoachPaint
  @AppStorage private var formula: CoachPaint
  @AppStorage private var turbo: CoachPaint
  @AppStorage private var countach: CoachPaint
  @AppStorage private var sedan: CoachPaint
  @AppStorage private var truck: CoachPaint
  @AppStorage private var trueno: CoachPaint
  private var paint: CoachPaint {
    switch car {
    case .f40: f40
    case .m3: m3
    case .formula: formula
    case .turbo: turbo
    case .countach: countach
    case .sedan: sedan
    case .pickup: truck
    case .trueno: trueno
    case .stratos, .neon: .pearl
    }
  }
  let panel: Panel
  let car: GarageCar
  @Environment(\.slipstreamAngle) private var angle
  @Environment(\.roadElevation) private var elevation
  @Environment(\.dashboardRoad) private var dashboard

  init(panel: Panel, car: GarageCar) {
    self.panel = panel
    self.car = car
    _f40 = GarageCar.f40.paintPreference
    _m3 = GarageCar.m3.paintPreference
    _formula = GarageCar.formula.paintPreference
    _turbo = GarageCar.turbo.paintPreference
    _countach = GarageCar.countach.paintPreference
    _sedan = GarageCar.sedan.paintPreference
    _truck = GarageCar.pickup.paintPreference
    _trueno = GarageCar.trueno.paintPreference
  }

  var body: some View {
    RoadScene(car: car, paint: paint, yaw: angle, elevation: elevation,
              speed: panel.distance < 0 ? panel.sample.mph ?? 0 : 0,
              idle: panel.sample.mph == nil, dashboard: dashboard)
      .frame(width: 400, height: 400)
      .mask(LinearGradient(colors: [.clear, .black, .black, .black, .black, .black, .clear], startPoint: .leading, endPoint: .trailing))
      .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12), .init(color: .black, location: 0.9), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
      .allowsHitTesting(false).accessibilityHidden(true)
  }
}

private struct RoadScene: UIViewRepresentable {
  let car: GarageCar
  let paint: CoachPaint
  let yaw, elevation, speed: Double
  let idle, dashboard: Bool

  // Only the full-size scene gets a grace period. Gallery cells own separate views.
  @MainActor private static var parked: Stage?
  @MainActor private static var expiry: Task<Void, Never>?

  func makeCoordinator() -> Stage {
    if dashboard, let stage = Self.parked {
      Self.expiry?.cancel()
      Self.parked = nil
      return stage
    }
    return Stage(dashboard: dashboard)
  }

  func makeUIView(context: Context) -> ARView { context.coordinator.view }

  func updateUIView(_ view: ARView, context: Context) {
    let stage = context.coordinator
    #if DEBUG && targetEnvironment(simulator)
    if Stage.exporting { return }
    #endif
    stage.select(car, paint: paint)
    stage.updateMotion(speed: Float(speed), idle: idle, in: view)
    stage.aim(at: car, yaw: yaw, elevation: elevation)
  }

  static func dismantleUIView(_ view: ARView, coordinator: Stage) {
    coordinator.stop()
    guard coordinator.dashboard, UIApplication.shared.applicationState == .active,
          !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
    expiry?.cancel()
    parked = coordinator
    expiry = Task { @MainActor in
      do { try await Task.sleep(for: .seconds(6)) } catch { return }
      parked = nil
    }
  }

  @MainActor final class Stage {
    let dashboard: Bool
    let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)

    init(dashboard: Bool) {
      self.dashboard = dashboard
      view.environment.background = .color(.black)
      view.renderOptions.insert(.disableMotionBlur)
      install(in: view)
      #if DEBUG && targetEnvironment(simulator)
      if Self.exporting {
        Task {
          do { try await capture() }
          catch { print("Rear frame export failed: \(error)") }
        }
        return
      }
      #endif
      rear.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(rear)
      NSLayoutConstraint.activate([
        rear.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.60),
        rear.heightAnchor.constraint(equalTo: rear.widthAnchor),
        rear.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        rear.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 24)
      ])
      NotificationCenter.default.addObserver(self, selector: #selector(releaseParkedScene),
                                             name: UIApplication.didEnterBackgroundNotification, object: nil)
      NotificationCenter.default.addObserver(self, selector: #selector(releaseParkedScene),
                                             name: UIApplication.didReceiveMemoryWarningNotification, object: nil)
    }

    @objc private func releaseParkedScene() {
      RoadScene.parked = nil
      for (key, vehicle) in garage where vehicle !== visible {
        vehicle.entity.removeFromParent()
        garage[key] = nil
      }
      recent.removeAll { garage[$0] == nil }
    }

    private let root = AnchorEntity(world: .zero)
    private let camera = PerspectiveCamera()
    private let road = Entity()
    private let gray = Entity()
    private var rails: [Entity] = []
    private var contact: ModelEntity?
    private var roadFade: ModelEntity?
    private var subscription: (any Combine.Cancellable)?
    private var speed: Float = 0
    private var idle: Bool?
    private var cameraPose: (GarageCar, Double, Double)?

    private var selection: (car: GarageCar, paint: CoachPaint)?
    private var visible: Vehicle?
    private var garage: [GarageCar: Vehicle] = [:]
    private var recent: [GarageCar] = []
    private let garageLimit = 3
    private var loader: Task<Void, Never>?
    private let rear = UIImageView()

    // Prepare the model before it can be selected: a warm switch never needs
    // to walk the mesh hierarchy, measure bounds, or rebuild wheel metadata.
    @MainActor private final class Vehicle {
      let entity: Entity
      let wheels: [(axle: Entity, radius: Float)]
      private var enamel: [Entity] = []
      private var paint: CoachPaint?

      init(_ entity: Entity, car: GarageCar, paint: CoachPaint) {
        self.entity = entity
        let bounds = entity.visualBounds(relativeTo: nil)
        entity.position = [-bounds.center.x, -bounds.min.y, -bounds.center.z]
        wheels = ["AxleFront", "AxleRear"].compactMap { name in
          guard let axle = entity.findEntity(named: name) else { return nil }
          return (axle, max(0.2, axle.visualBounds(relativeTo: entity).extents.y / 2))
        }
        prepareMaterials(entity, car: car)
        repaint(paint, on: car)
        entity.isEnabled = false
      }

      private func prepareMaterials(_ part: Entity, parentName: String = "", car: GarageCar) {
        let name = parentName + part.name
        if part.components[ModelComponent.self] != nil {
          if name.contains("Glazing") {
            var glass = PhysicallyBasedMaterial()
            glass.baseColor = .init(tint: UIColor(red: 0.09, green: 0.14, blue: 0.19, alpha: 1))
            if car == .countach || car == .f40 { glass.faceCulling = .none }
            glass.roughness = 0.09
            glass.metallic = 0.52
            glass.clearcoat = 0.78
            glass.clearcoatRoughness = 0.15
            replaceMaterials(on: part, with: glass)
          } else if name.contains("Enamel") {
            enamel.append(part)
          } else if name.contains("Trim") {
            var trim = PhysicallyBasedMaterial()
            trim.baseColor = .init(tint: UIColor(white: 0.095, alpha: 1))
            trim.roughness = 0.54
            trim.metallic = 0.27
            trim.clearcoat = 0.08
            trim.clearcoatRoughness = 0.15
            replaceMaterials(on: part, with: trim)
          }
        }
        for child in part.children { prepareMaterials(child, parentName: name, car: car) }
      }

      func repaint(_ paint: CoachPaint, on car: GarageCar) {
        guard self.paint != paint else { return }
        self.paint = paint
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: paint.color)
        if car == .countach || car == .f40 || car == .formula { material.faceCulling = .none }
        material.roughness = car == .turbo ? 0.25 : car == .pickup ? 0.27 : car == .f40 ? 0.25 : 0.21
        material.metallic = car == .turbo ? 0.27 : car == .pickup ? 0.82 : car == .f40 ? 0.22 : 0.4
        material.clearcoat = car == .turbo ? 0.78 : car == .pickup ? 0.24 : car == .f40 ? 0.54 : 0.92
        material.clearcoatRoughness = 0.15
        for part in enamel { replaceMaterials(on: part, with: material) }
      }

      private func replaceMaterials(on part: Entity, with material: PhysicallyBasedMaterial) {
        guard var mesh = part.components[ModelComponent.self] else { return }
        mesh.materials = mesh.materials.map { _ in material }
        part.components.set(mesh)
      }
    }

    func select(_ car: GarageCar, paint: CoachPaint) {
      guard selection?.car != car || selection?.paint != paint else { return }
      let changedCar = selection?.car != car
      selection = (car, paint)
      if changedCar {
        loader?.cancel()
        loader = nil
        visible?.entity.isEnabled = false
        visible = nil
      }
      contact?.isEnabled = true
      if let vehicle = garage[car] {
        show(vehicle, car: car, paint: paint)
        return
      }

      // Never leave the previous car on screen while USDZ is being decoded.
      rear.image = UIImage(named: "\(car.sceneName)-\(paint.rawValue)")
      // The 930 keeps its original 540px crop inside the newer 720px footprint.
      rear.transform = car == .turbo
        ? CGAffineTransform(translationX: 0, y: 16).scaledBy(x: 0.75, y: 0.75)
        : .identity
      rear.isHidden = false
      guard dashboard, loader == nil else { return }
      loader = Task { [weak self] in
        do {
          try await Task.sleep(for: .milliseconds(180))
          let entity = try await Self.loadModel(car)
          guard !Task.isCancelled, let self, let selection, selection.car == car else { return }
          let vehicle = Vehicle(entity, car: car, paint: selection.paint)
          garage[car] = vehicle
          root.addChild(entity)
          show(vehicle, car: car, paint: selection.paint)
        } catch {
          guard !Task.isCancelled else { return }
          print("Slipstream: \(car.sceneName): \(error)")
        }
        self?.loader = nil
      }
    }

    private func show(_ vehicle: Vehicle, car: GarageCar, paint: CoachPaint) {
      recent.removeAll { $0 == car }
      recent.append(car)
      while recent.count > garageLimit {
        let oldest = recent.removeFirst()
        garage.removeValue(forKey: oldest)?.entity.removeFromParent()
      }
      vehicle.repaint(paint, on: car)
      vehicle.entity.isEnabled = true
      visible = vehicle
      rear.isHidden = true
      rear.image = nil
    }

    private static func loadModel(_ car: GarageCar) async throws -> Entity {
      let name = car.sceneName
      if #available(iOS 18, *) { return try await Entity(named: name) }
      for try await model in Entity.loadAsync(named: name).values { return model }
      throw CocoaError(.fileReadUnknown)
    }

    #if DEBUG && targetEnvironment(simulator)
    static let exporting = ProcessInfo.processInfo.arguments.contains("-exportRearFrames")
    func capture() async throws {
      let dir = URL.documentsDirectory.appending(path: "Rear")
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      func snap(_ name: String) async throws {
        try await Task.sleep(for: .milliseconds(650))
        let img: UIImage? = await withCheckedContinuation { cont in
          view.snapshot(saveToHDR: false) { cont.resume(returning: $0) }
        }
        guard let data = img?.pngData() else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: dir.appending(path: name + ".png"))
      }
      let frames = ProcessInfo.processInfo.arguments
      for car in GarageCar.allCases where !frames.contains("-selectedRearFrames") || frames.contains(car.rawValue) {
        let model = try await Self.loadModel(car)
        let vehicle = Vehicle(model, car: car, paint: .pearl)
        aim(at: car, yaw: 0, elevation: 0)
        road.isEnabled = false
        gray.isEnabled = false
        for rail in rails { rail.isEnabled = false }
        roadFade?.isEnabled = false
        contact?.isEnabled = false
        root.addChild(model)
        vehicle.entity.isEnabled = true
        view.environment.background = .color(.white)
        try await Task.sleep(for: .seconds(1))
        try await snap(car.sceneName + "WhiteBG")
        view.environment.background = .color(.black)
        for (i, paint) in CoachPaint.allCases.enumerated() {
          vehicle.repaint(paint, on: car)
          try await snap(car.sceneName + String(i))
        }
        model.removeFromParent()
      }
    }
    #endif

    func stop() {
      selection = nil
      loader?.cancel()
      loader = nil
      subscription?.cancel()
      subscription = nil
    }

    func aim(at car: GarageCar, yaw: Double, elevation: Double) {
      if let (lastCar, lastYaw, lastElevation) = cameraPose,
         lastCar == car, lastYaw == yaw, lastElevation == elevation { return }
      cameraPose = (car, yaw, elevation)
      guard visible != nil || (yaw == 0 && elevation == 0) else { cameraPose = nil; return }
      let pose = RearCamera.pose(for: car)
      let pitch = Float(min(90, pose.pitch + elevation)) * .pi / 180
      camera.camera.fieldOfViewInDegrees = pose.fieldOfView
      let spin = simd_quatf(angle: Float(yaw) * .pi / 180, axis: [0, 1, 0])
      let rotation = spin * simd_quatf(angle: -pitch, axis: [1, 0, 0])
      camera.orientation = rotation
      camera.position = SIMD3<Float>(0, pose.targetHeight, 0) + rotation.act([0, 0, pose.distance])
    }

    func updateMotion(speed: Float, idle: Bool, in view: ARView) {
      if self.idle != idle {
        self.idle = idle
        road.isEnabled = !idle
        gray.isEnabled = idle
        for rail in rails { rail.isEnabled = !idle }
      }
      self.speed = speed
      if speed <= 0 {
        subscription?.cancel()
        subscription = nil
      } else if subscription == nil {
        subscription = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
          self?.advance(by: Float(event.deltaTime))
        }
      }
    }

    private func advance(by time: Float) {
      let distance = min(0.05, time) * min(11, speed * 0.16)
      for (axle, radius) in visible?.wheels ?? [] {
        axle.orientation = simd_quatf(angle: -distance / radius, axis: [1, 0, 0]) * axle.orientation
      }
      road.position.z += distance
      if road.position.z >= 24 { road.position.z -= 48 }
    }

    private func install(in view: ARView) {
      view.scene.addAnchor(root)
      camera.camera.fieldOfViewInDegrees = 43
      root.addChild(camera)
      for (pos, power) in [(SIMD3<Float>(4,6,3), Float(1900)), (SIMD3<Float>(-4,3,-4), Float(1200))] {
        let light = DirectionalLight()
        light.light.intensity = power
        light.look(at: .zero, from: pos, relativeTo: nil)
        root.addChild(light)
      }
      root.addChild(road)
      root.addChild(gray)
      let surface = MeshResource.generatePlane(width: 3.65, depth: 96)
      gray.addChild(ModelEntity(mesh: .generatePlane(width: 3.65, depth: 64), materials: [UnlitMaterial(color: UIColor(white: 0.18, alpha: 1))]))
      let image = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 3072), format: format).image { ctx in
        for i in 0..<3072 {
          UIColor(hue: CGFloat(i % 1536) / 1536, saturation: 0.94, brightness: 0.94, alpha: 1).setFill()
          ctx.fill(CGRect(x: 0, y: i, width: 8, height: 1))
        }
      }
      var material = UnlitMaterial(color: .cyan)
      if let cg = image.cgImage, let texture = try? TextureResource.generate(from: cg, options: .init(semantic: .color)) {
        material.color = .init(tint: .white, texture: .init(texture))
      }
      road.addChild(ModelEntity(mesh: surface, materials: [material]))
      for x: Float in [-1.85, 1.85] {
        let rail = ModelEntity(mesh: .generatePlane(width: 0.08, depth: 64), materials: [UnlitMaterial(color: .systemBlue)])
        rail.position.x = x
        root.addChild(rail)
        rails.append(rail)
      }
      let fade = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 1024), format: format).image { ctx in
        for i in 0..<1024 {
          let distance = abs(Double(i) - 511.5) / 6.4
          let t = max(0, min(1, (distance - 4) / 17))
          UIColor.black.withAlphaComponent(t * t * (3 - 2 * t)).setFill()
          ctx.fill(CGRect(x: 0, y: i, width: 4, height: 1))
        }
      }
      if let cg = fade.cgImage, let map = try? TextureResource.generate(from: cg, options: .init(semantic: .color)) {
        var mat = UnlitMaterial()
        mat.color = .init(tint: .white, texture: .init(map))
        mat.blending = .transparent(opacity: 1.0)
        let fog = ModelEntity(mesh: .generatePlane(width: 4, depth: 160), materials: [mat])
        fog.position.y = 0.003
        roadFade = fog
        root.addChild(fog)
      }
      let shadow = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 256), format: format).image { _ in
        for i in 0..<36 {
          let d = CGFloat(i) / 2
          UIColor.black.withAlphaComponent(0.074).setFill()
          UIBezierPath(roundedRect: CGRect(x: 7+d, y: 13+d, width: 114-2*d, height: 230-2*d), cornerRadius: 36-d).fill()
        }
      }
      if let cg = shadow.cgImage, let map = try? TextureResource.generate(from: cg, options: .init(semantic: .color)) {
        var mat = UnlitMaterial()
        mat.color = .init(tint: .white, texture: .init(map))
        mat.blending = .transparent(opacity: 0.84)
        let contact = ModelEntity(mesh: .generatePlane(width: 2.6, depth: 5.2), materials: [mat])
        contact.position.y = 0.006
        self.contact = contact
        contact.isEnabled = false
        root.addChild(contact)
      }
    }

    private var format: UIGraphicsImageRendererFormat {
      let format = UIGraphicsImageRendererFormat()
      format.scale = 1
      return format
    }
  }
}
