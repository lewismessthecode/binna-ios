import SwiftUI
import UIKit

private struct OrbitPoint: Codable {
  let x: CGFloat
  let y: CGFloat

  init(from decoder: Decoder) throws {
    var values = try decoder.unkeyedContainer()
    let x = try values.decode(Double.self)
    let y = try values.decode(Double.self)
    guard values.isAtEnd, x.isFinite, y.isFinite, (0...1).contains(x), (0...1).contains(y) else {
      throw DecodingError.dataCorruptedError(in: values, debugDescription: "Invalid orbit projection point")
    }
    self.x = x
    self.y = y
  }

  func encode(to encoder: Encoder) throws {
    var values = encoder.unkeyedContainer()
    try values.encode(Double(x))
    try values.encode(Double(y))
  }

  var point: CGPoint { CGPoint(x: x * 360, y: y * 400) }
}

private struct OrbitProjection: Codable {
  let nearLeft: OrbitPoint?
  let nearRight: OrbitPoint?
  let farRight: OrbitPoint?
  let farLeft: OrbitPoint?

  var corners: [CGPoint]? {
    guard let nearLeft, let nearRight, let farRight, let farLeft else { return nil }
    return [nearLeft.point, nearRight.point, farRight.point, farLeft.point]
  }
}

private struct OrbitManifest: Codable {
  let defaultIndex: Int
  let frames: [OrbitProjection]
}

private enum OrbitData {
  static let turbo = load("SlipstreamOrbit930")
  static let countach = load("SlipstreamOrbitCountach")

  static func manifest(for car: GarageCar) -> OrbitManifest? {
    car == .countach ? countach : car == .turbo ? turbo : nil
  }

  private static func load(_ name: String) -> OrbitManifest? {
    guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
          let data = try? Data(contentsOf: url),
          let manifest = try? JSONDecoder().decode(OrbitManifest.self, from: data),
          !manifest.frames.isEmpty,
          (0..<72).contains(manifest.defaultIndex) else { return nil }
    return manifest
  }
}

struct SlipstreamOrbit: View {
  let panel: Panel
  let car: GarageCar
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var angle = 0.0
  @State private var dragStartAngle = 0.0
  @State private var isDragging = false
  @State private var idleTask: Task<Void, Never>?

  private let frameCount = 72

  private var selectedIndex: Int {
    let wrapped = angle.truncatingRemainder(dividingBy: 360)
    let positive = wrapped < 0 ? wrapped + 360 : wrapped
    return Int((positive / 360 * Double(frameCount)).rounded()) % frameCount
  }

  private var manifest: OrbitManifest? { OrbitData.manifest(for: car) }
  private var allowsOrbit: Bool { panel.demo || panel.sample.mph == 0 }
  private var framePrefix: String { car == .countach ? "SlipstreamCountach" : "Slipstream930" }

  private var imageName: String? {
    let name = String(format: "%@-%02d", framePrefix, selectedIndex)
    return UIImage(named: name) == nil ? nil : name
  }

  private var selectedCorners: [CGPoint]? {
    guard let manifest,
          manifest.frames.count == frameCount,
          imageName != nil else { return nil }
    return manifest.frames[selectedIndex].corners
  }

  private var defaultAngle: Double {
    guard let index = manifest?.defaultIndex else { return 180 }
    return Double(index) * 360 / Double(frameCount)
  }

  var body: some View {
    ZStack {
      if let corners = selectedCorners {
        OrbitRoad(corners: corners, distance: panel.distance < 0 ? panel.sample.mph ?? 0 : 0,
                  enabled: !reduceMotion && panel.distance < 0)
        Ellipse()
          .fill(RadialGradient(colors: [.black.opacity(0.34), .clear],
                               center: .center, startRadius: 5, endRadius: 82))
          .frame(width: 162, height: 17)
          .offset(y: 155)
          .accessibilityHidden(true)
        Image(imageName!).resizable().scaledToFit().frame(width: 360, height: 400)
      } else {
        FlowLane(speed: !reduceMotion && panel.distance < 0 ? (panel.sample.mph ?? 0) : 0)
          .saturation(panel.sample.mph == nil ? 0 : 1)
          .opacity(panel.sample.mph == nil ? 0.28 : 1)
          .frame(width: 355, height: 400)
        Image(car.roadAsset).resizable().scaledToFit()
          .frame(width: car.roadWidth, height: 158, alignment: .bottom)
          .frame(width: 180, height: 204, alignment: .bottom).padding(.bottom, 20)
      }
    }
    .frame(width: 360, height: 400)
    .contentShape(Rectangle())
    .simultaneousGesture(DragGesture(minimumDistance: 12)
      .onChanged { value in
        guard allowsOrbit else { return }
        idleTask?.cancel()
        idleTask = nil
        if !isDragging {
          isDragging = true
          dragStartAngle = angle
        }
        angle = dragStartAngle - Double(value.translation.width / 360) * 360
      }
      .onEnded { _ in
        guard allowsOrbit else { return }
        isDragging = false
        scheduleReturn()
      })
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(car.name) illustration")
    .accessibilityValue("Rotation \(Int(angle.rounded().positiveModulo(360))) degrees")
    .accessibilityAdjustableAction { direction in
      idleTask?.cancel()
      switch direction {
      case .increment: angle = (angle + 5).positiveModulo(360)
      case .decrement: angle = (angle - 5).positiveModulo(360)
      @unknown default: break
      }
      scheduleReturn()
    }
    .onAppear { angle = defaultAngle }
    .onDisappear { idleTask?.cancel() }
  }

  private func scheduleReturn() {
    idleTask?.cancel()
    idleTask = Task { @MainActor in
      do { try await Task.sleep(for: .milliseconds(950)) } catch { return }
      guard !Task.isCancelled else { return }
      withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.8)) { angle = defaultAngle }
    }
  }
}

private struct OrbitRoad: View {
  let corners: [CGPoint]
  let distance: Double
  let enabled: Bool
  @State private var origin = ProcessInfo.processInfo.systemUptime
  @State private var offset = 0.0

  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !enabled || distance <= 0)) { _ in
      Canvas { context, _ in
        guard corners.count == 4 else { return }
        let quad = path(corners)
        let elapsed = max(0, ProcessInfo.processInfo.systemUptime - origin)
        let phase = (offset + elapsed * min(3.5, distance / 24) * 0.19).truncatingRemainder(dividingBy: 1)
        let colors: [Color] = [.cyan, .green, .yellow, .red, Color(red: 1, green: 0, blue: 0.51),
                               Color(red: 0.91, green: 0, blue: 1), .blue, .cyan]
        let spectrum = colors + colors.dropFirst() + colors.dropFirst()
        let gradient = Gradient(colors: spectrum)
        let nearCenter = CGPoint(x: (corners[0].x + corners[1].x) / 2,
                                 y: (corners[0].y + corners[1].y) / 2)
        let farCenter = CGPoint(x: (corners[2].x + corners[3].x) / 2,
                                y: (corners[2].y + corners[3].y) / 2)
        let roadAxis = CGPoint(x: nearCenter.x - farCenter.x, y: nearCenter.y - farCenter.y)
        let start = CGPoint(x: farCenter.x + roadAxis.x * (phase - 1),
                            y: farCenter.y + roadAxis.y * (phase - 1))
        let end = CGPoint(x: start.x + roadAxis.x * 3, y: start.y + roadAxis.y * 3)
        let paint = GraphicsContext.Shading.linearGradient(gradient, startPoint: start, endPoint: end)
        context.drawLayer { glow in
          glow.addFilter(.blur(radius: 12))
          glow.opacity = 0.78
          glow.fill(quad, with: paint)
        }
        context.fill(quad, with: paint)
        context.stroke(quad, with: .color(.cyan.opacity(0.6)), lineWidth: 1)
      }
    }
    .onChange(of: distance) { old, _ in
      let now = ProcessInfo.processInfo.systemUptime
      offset += max(0, now - origin) * min(3.5, old / 24) * 0.19
      origin = now
    }
    .accessibilityHidden(true)
  }

  private func path(_ points: [CGPoint]) -> Path {
    var result = Path()
    guard let first = points.first else { return result }
    result.move(to: first)
    for point in points.dropFirst() { result.addLine(to: point) }
    result.closeSubpath()
    return result
  }
}

private extension Double {
  func positiveModulo(_ modulus: Double) -> Double {
    let remainder = truncatingRemainder(dividingBy: modulus)
    return remainder < 0 ? remainder + modulus : remainder
  }
}
