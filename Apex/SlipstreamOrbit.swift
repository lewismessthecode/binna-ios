import SwiftUI

extension EnvironmentValues {
  @Entry var slipstreamAngle = 0.0
}

private struct OrbitManifest: Decodable {
  struct Footprint: Decodable {
    let left, right: Double
    let edge: [Double]
  }
  let defaultIndex: Int
  let frames: [Footprint]

  static let turbo = load("930")
  static let countach = load("Countach")

  private static func load(_ name: String) -> Self? {
    guard let url = Bundle.main.url(forResource: "SlipstreamOrbit" + name, withExtension: "json"),
          let data = try? Data(contentsOf: url),
          let manifest = try? JSONDecoder().decode(Self.self, from: data),
          manifest.frames.count == 72, manifest.frames.indices.contains(manifest.defaultIndex) else { return nil }
    return manifest
  }
}

struct SlipstreamOrbit: View {
  let panel: Panel
  let car: GarageCar
  @Environment(\.slipstreamAngle) private var angle

  var body: some View {
    let manifest = car == .turbo ? OrbitManifest.turbo : OrbitManifest.countach
    let steps = Int((angle.remainder(dividingBy: 360) / 5).rounded())
    let index = ((manifest?.defaultIndex ?? 0) + steps + 72) % 72
    let prefix = car == .turbo ? "Slipstream930" : "SlipstreamCountach"
    ZStack {
      FlowLane(speed: panel.distance < 0 ? panel.sample.mph ?? 0 : 0,
               yaw: Double(steps) * .pi / 36, pitch: car == .turbo ? 0.37 : 0.26)
        .saturation(panel.sample.mph == nil ? 0 : 1)
        .opacity(panel.sample.mph == nil ? 0.28 : 1)
        .frame(width: 355, height: 400)
      if let frame = manifest?.frames[index], let base = frame.edge.max(),
         let image = UIImage(named: String(format: "%@-%02d", prefix, index)) {
        ZStack {
          Canvas { context, _ in
            for (column, y) in frame.edge.enumerated() where y > 0 {
              let x = frame.left / 2 + Double(column) * 6
              let patch = CGRect(x: x - 3, y: y / 2 - 7, width: 12, height: 10)
              context.fill(Path(ellipseIn: patch), with: .color(.black.opacity(0.85)))
            }
          }.blur(radius: 3)
          Image(uiImage: image).resizable()
        }
        .frame(width: 360, height: 400)
        .offset(x: 180 - (frame.left + frame.right) / 4, y: 286 - base / 2)
      } else {
        Image(car.roadAsset).resizable().scaledToFit()
          .frame(width: car.roadWidth, height: 158, alignment: .bottom).offset(y: 7)
      }
    }.frame(width: 360, height: 400).accessibilityHidden(true)
  }
}
