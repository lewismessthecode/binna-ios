import Combine
import SwiftUI
import RealityKit

extension EnvironmentValues {
  @Entry var slipstreamAngle = 0.0
  @Entry var roadElevation = 0.0
  @Entry var preloadGarage = false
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
    case .pickup: .silver
    case .sedan, .countach, .trueno: .pearl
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

struct SlipstreamOrbit: View {
  @AppStorage private var turbo: CoachPaint
  @AppStorage private var countach: CoachPaint
  @AppStorage private var sedan: CoachPaint
  @AppStorage private var truck: CoachPaint
  @AppStorage private var trueno: CoachPaint
  private var paint: CoachPaint {
    switch car {
    case .turbo: turbo
    case .countach: countach
    case .sedan: sedan
    case .pickup: truck
    case .trueno: trueno
    }
  }
  let panel: Panel
  let car: GarageCar
  @Environment(\.slipstreamAngle) private var angle
  @Environment(\.roadElevation) private var elevation
  @Environment(\.preloadGarage) private var preload
  @Environment(\.dashboardRoad) private var dashboard

  init(panel: Panel, car: GarageCar) {
    self.panel = panel
    self.car = car
    _turbo = GarageCar.turbo.paintPreference
    _countach = GarageCar.countach.paintPreference
    _sedan = GarageCar.sedan.paintPreference
    _truck = GarageCar.pickup.paintPreference
    _trueno = GarageCar.trueno.paintPreference
  }

  var body: some View {
    RoadScene(car: car, paint: paint, yaw: angle, elevation: elevation,
              speed: panel.distance < 0 ? panel.sample.mph ?? 0 : 0,
              idle: panel.sample.mph == nil, preload: preload, dashboard: dashboard)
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
  let idle, preload, dashboard: Bool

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
    stage.select(car, paint: paint, preload: preload)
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
      NotificationCenter.default.addObserver(self, selector: #selector(releaseParkedScene),
                                             name: UIApplication.didEnterBackgroundNotification, object: nil)
      NotificationCenter.default.addObserver(self, selector: #selector(releaseParkedScene),
                                             name: UIApplication.didReceiveMemoryWarningNotification, object: nil)
    }

    @objc private func releaseParkedScene() {
      RoadScene.parked = nil
      Self.recent.removeAllObjects()
    }

    private let root = AnchorEntity(world: .zero)
    private let camera = PerspectiveCamera()
    private let road = Entity()
    private let gray = Entity()
    private var rails: [Entity] = []
    private var contact: ModelEntity?
    private var subscription: (any Combine.Cancellable)?
    private var speed: Float = 0
    private var idle: Bool?
    private var cameraPose: (GarageCar, Double, Double)?

    private var selection: (car: GarageCar, paint: CoachPaint)?
    private var visible: Vehicle?
    private var garage: [GarageCar: Vehicle] = [:]
    private var failed: Set<GarageCar> = []
    private var loader: Task<Void, Never>?
    // Share mesh resources, never an attached scene graph, between previews and the dashboard.
    private static let recent: NSCache<NSString, Entity> = {
      let cache = NSCache<NSString, Entity>()
      cache.countLimit = 1
      return cache
    }()
    private var loading: GarageCar?
    private var preload = false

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
        prepareMaterials(entity)
        repaint(paint, on: car)
        entity.isEnabled = false
      }

      private func prepareMaterials(_ part: Entity, parentName: String = "") {
        let name = parentName + part.name
        if part.components[ModelComponent.self] != nil {
          if name.contains("Glazing") {
            var glass = PhysicallyBasedMaterial()
            glass.baseColor = .init(tint: UIColor(red: 0.09, green: 0.14, blue: 0.19, alpha: 1))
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
        for child in part.children { prepareMaterials(child, parentName: name) }
      }

      func repaint(_ paint: CoachPaint, on car: GarageCar) {
        guard self.paint != paint else { return }
        self.paint = paint
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: paint.color)
        material.roughness = car == .turbo ? 0.25 : car == .pickup ? 0.27 : 0.21
        material.metallic = car == .turbo ? 0.27 : car == .pickup ? 0.82 : 0.4
        material.clearcoat = car == .turbo ? 0.78 : car == .pickup ? 0.24 : 0.92
        material.clearcoatRoughness = 0.15
        for part in enamel { replaceMaterials(on: part, with: material) }
      }

      private func replaceMaterials(on part: Entity, with material: PhysicallyBasedMaterial) {
        guard var mesh = part.components[ModelComponent.self] else { return }
        mesh.materials = mesh.materials.map { _ in material }
        part.components.set(mesh)
      }
    }

    func select(_ car: GarageCar, paint: CoachPaint, preload: Bool) {
      let changedCar = selection?.car != car
      let changed = changedCar || selection?.paint != paint || self.preload != preload
      guard changed else { return }
      if changedCar { failed.remove(car) }
      selection = (car, paint)
      self.preload = preload
      showSelection()
      // An explicit selection takes priority over speculative work.
      if loading != car && (garage[car] == nil || !preload) {
        loading = nil
        loader?.cancel()
        loader = nil
      }
      loadNext()
    }

    private func showSelection() {
      guard let (car, paint) = selection, let vehicle = garage[car] else { return }
      vehicle.repaint(paint, on: car)
      guard visible !== vehicle else { return }
      visible?.entity.isEnabled = false
      vehicle.entity.isEnabled = true
      visible = vehicle
      Self.recent.setObject(vehicle.entity, forKey: car.rawValue as NSString)
      contact?.isEnabled = true
    }

    private func loadNext() {
      guard loader == nil, let selected = selection?.car else { return }
      let candidates = preload ? [selected] + [1, -1, 2, -2].map { selected.advanced(by: $0) } : [selected]
      guard let car = candidates.first(where: { garage[$0] == nil && !failed.contains($0) }) else { return }
      let warming = car != selected
      loader = Task { [weak self] in
        if warming {
          // Give the active car its first frame before starting background work.
          try? await Task.sleep(for: .milliseconds(120))
        }
        guard !Task.isCancelled else { return }
        guard self?.preload == true || self?.selection?.car == car else {
          self?.loader = nil
          self?.loadNext()
          return
        }
        self?.loading = car
        do {
          let entity = try await Self.loadModel(car)
          guard !Task.isCancelled, let self else { return }

          let finish = selection?.car == car ? selection?.paint : nil
          let vehicle = Vehicle(entity, car: car, paint: finish ?? car.paintPreference.wrappedValue)
          garage[car] = vehicle
          root.addChild(entity)
          showSelection()
        } catch {
          guard !Task.isCancelled else { return }
          self?.failed.insert(car)
          print("Slipstream: \(car.sceneName): \(error)")
        }
        self?.loading = nil
        self?.loader = nil
        self?.loadNext()
      }
    }

    private static func loadModel(_ car: GarageCar) async throws -> Entity {
      if let model = recent.object(forKey: car.rawValue as NSString) {
        let copy = model.clone(recursive: true)
        copy.position = .zero
        return copy
      }
      let name = car.sceneName
      if #available(iOS 18, *) { return try await Entity(named: name) }
      for try await model in Entity.loadAsync(named: name).values { return model }
      throw CocoaError(.fileReadUnknown)
    }

    func stop() {
      selection = nil
      loader?.cancel()
      loader = nil
      loading = nil
      subscription?.cancel()
      subscription = nil
    }

    func aim(at car: GarageCar, yaw: Double, elevation: Double) {
      if let (lastCar, lastYaw, lastElevation) = cameraPose,
         lastCar == car, lastYaw == yaw, lastElevation == elevation { return }
      cameraPose = (car, yaw, elevation)
      let pitch = Float(min(90, (car == .turbo ? 23 : 18) + elevation)) * .pi / 180
      let spin = simd_quatf(angle: Float(yaw) * .pi / 180, axis: [0, 1, 0])
      let rotation = spin * simd_quatf(angle: -pitch, axis: [1, 0, 0])
      camera.orientation = rotation
      camera.position = SIMD3<Float>(0, 0.94, 0) + rotation.act([0, 0, 9.1])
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
