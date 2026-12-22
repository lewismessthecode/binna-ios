import Combine
import SwiftUI
import RealityKit

extension EnvironmentValues {
  @Entry var slipstreamAngle = 0.0
  @Entry var roadElevation = 0.0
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
    case .sedan: .pearl
    default: .pearl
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
  @AppStorage("paint930") private var turbo = CoachPaint.graphite
  @AppStorage("paintCountach") private var countach = CoachPaint.pearl
  @AppStorage("paintModel3") private var sedan = CoachPaint.pearl
  @AppStorage("paintCyberTruck") private var truck = CoachPaint.silver
  @AppStorage("paintTrueno") private var trueno = CoachPaint.pearl
  private var paint: CoachPaint {
    switch car {
    case .turbo: turbo
    case .countach: countach
    case .sedan: sedan
    case .pickup: truck
    default: trueno
    }
  }
  let panel: Panel
  let car: GarageCar
  @Environment(\.slipstreamAngle) private var angle
  @Environment(\.roadElevation) private var elevation

  var body: some View {
    RoadScene(car: car, paint: paint, yaw: angle, elevation: elevation,
              speed: panel.distance < 0 ? panel.sample.mph ?? 0 : 0,
              idle: panel.sample.mph == nil)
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
  let idle: Bool

  func makeUIView(context: Context) -> ARView {
    let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
    view.environment.background = .color(.black)
    view.renderOptions.insert(.disableMotionBlur)
    context.coordinator.install(in: view)
    return view
  }

  func makeCoordinator() -> Stage { Stage() }

  func updateUIView(_ view: ARView, context: Context) {
    let stage = context.coordinator
    stage.select(car, paint: paint)
    stage.speed = Float(speed)
    stage.road.isEnabled = !idle
    stage.gray.isEnabled = idle
    for rail in stage.rails { rail.isEnabled = !idle }
    let pitch = Float(min(90, (car == .turbo ? 23 : 18) + elevation)) * .pi / 180
    let spin = simd_quatf(angle: Float(yaw) * .pi / 180, axis: [0,1,0])
    let tilt = simd_quatf(angle: -pitch, axis: [1,0,0])
    let rotation = spin * tilt
    stage.camera.orientation = rotation
    stage.camera.position = SIMD3<Float>(0, 0.94, 0) + rotation.act([0, 0, 9.1])
  }

  @MainActor final class Stage {
    let root = AnchorEntity(world: .zero)
    let camera = PerspectiveCamera()
    let road = Entity()
    let gray = Entity()
    var rails: [Entity] = []
    var speed: Float = 0
    var selected: GarageCar?
    var body: Entity?
    var loads: [GarageCar: AnyCancellable] = [:]
    var contact: ModelEntity?
    var subscription: (any Combine.Cancellable)?

    var wheels: [(Entity, simd_quatf, Float)] = []
    var finish: CoachPaint?
    var cached: [GarageCar: Entity] = [:]

    func apply(_ paint: CoachPaint, to part: Entity, group: String = "") {
      let name = group + part.name
      if var mesh = part.components[ModelComponent.self], name.contains("Enamel") || name.contains("Glazing") || name.contains("Trim") {
        let glass = name.contains("Glazing")
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: glass ? UIColor(red: 0.09, green: 0.14, blue: 0.19, alpha: 1) : paint.color)
        mat.roughness = glass ? 0.09 : 0.25
        mat.metallic = glass ? 0.52 : 0.27
        mat.clearcoat = 0.78
        mat.clearcoatRoughness = 0.15
        if name.contains("Trim") && !name.contains("Enamel") && !glass {
          mat.baseColor = .init(tint: UIColor(white: 0.095, alpha: 1))
          mat.roughness = 0.54
          mat.clearcoat = 0.08
        } else if !glass && selected != .turbo {
          mat.metallic = selected == .pickup ? 0.82 : 0.4
          mat.roughness = selected == .pickup ? 0.27 : 0.21
          mat.clearcoat = selected == .pickup ? 0.24 : 0.92
        }
        mesh.materials = mesh.materials.map { _ in mat }
        part.components.set(mesh)
      }
      for child in part.children { apply(paint, to: child, group: name) }
    }

    func show(_ model: Entity) {
      if let finish { apply(finish, to: model) }
      wheels = ["AxleFront", "AxleRear"].compactMap { name in
        guard let axle = model.findEntity(named: name) else { return nil }
        let radius = axle.visualBounds(relativeTo: model).extents.y / 2
        return (axle, axle.orientation, max(0.2, radius))
      }
      root.addChild(model)
      contact?.isEnabled = true
      body?.removeFromParent()
      body = model
    }

    func select(_ car: GarageCar, paint: CoachPaint) {
      let changed = finish != paint
      finish = paint
      if selected == car {
        if changed, let model = cached[car] { apply(paint, to: model) }
        return
      }
      selected = car

      if let model = cached[car] {
        if model !== body { show(model) }
        warmNeighbors(of: car)
      } else { load(car) }
    }

    func warmNeighbors(of car: GarageCar) {
      let cars = GarageCar.allCases
      guard let i = cars.firstIndex(of: car) else { return }
      for offset in [1, cars.count - 1] { load(cars[(i + offset) % cars.count]) }
    }

    func load(_ car: GarageCar) {
      guard cached[car] == nil, loads[car] == nil else { return }
      loads[car] = Entity.loadAsync(named: car.sceneName)
        .sink { [weak self] completion in
          self?.loads[car] = nil
          if case .failure(let error) = completion { print("Slipstream: \(error)") }
        } receiveValue: { [weak self] model in
          guard let self else { return }
          let bounds = model.visualBounds(relativeTo: nil)
          model.position = [-bounds.center.x, -bounds.min.y, -bounds.center.z]
          cached[car] = model
          if selected == car {
            show(model)
            warmNeighbors(of: car)
          }
        }
    }

    func install(in view: ARView) {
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
      subscription = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
        guard let self, speed > 0 else { return }
        let distance = min(0.05, Float(event.deltaTime)) * min(11, speed * 0.16)
        for (axle, _, radius) in wheels {
          axle.orientation = simd_quatf(angle: -distance / radius, axis: [1,0,0]) * axle.orientation
        }
        road.position.z += distance
        if road.position.z >= 24 { road.position.z -= 48 }
      }
    }

    var format: UIGraphicsImageRendererFormat {
      let format = UIGraphicsImageRendererFormat()
      format.scale = 1
      return format
    }
  }
}
