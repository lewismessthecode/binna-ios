import SwiftUI

struct Face: RawRepresentable, Hashable, CaseIterable {
  let rawValue: String, accent: Color, moving: Bool
  let render: (Panel) -> AnyView
  init<V: View>(_ id: String, _ tint: Color, moving: Bool = false, _ view: @escaping (Panel) -> V) {
    rawValue = id
    accent = tint
    self.moving = moving
    render = { AnyView(view($0)) }
  }
  static func == (lhs: Self, rhs: Self) -> Bool { lhs.rawValue == rhs.rawValue }
  func hash(into h: inout Hasher) { h.combine(rawValue) }
  init?(rawValue: String) {
    guard let item = Self.allCases.first(where: { $0.rawValue == rawValue }) else { return nil }
    self = item
  }
  var name: String { String(localized: String.LocalizationValue(rawValue)) }
  static let orbit = Face("Orbit", .cyan) { Orbit(panel: $0) }
  static let allCases: [Face] = [
    Face("Bento", standbyBlue) { Bento(p: $0) },
    orbit,
    Face("Corsa", .yellow) { Rally(p:$0,style:.sun) },
    Face("Rosso", .red) { Rally(p:$0,style:.twin) },
    Face("Sprint", .orange) { Rally(p:$0,style:.race) },
    Face("Maranello", Color(red: 1, green: 0.45, blue: 0.51)) { Trio(p: $0) },
    Face("Autobahn", Color(red: 0.65, green: 0.70, blue: 1)) { Twins(p: $0) },
    Face("Slipstream", ice, moving: true) { Lane(p: $0) },
    Face("Aurelia", pearl) { Ribbon(p: $0) },
    Face("Cyber", Color(white: 0.74)) { Foundry(panel: $0) },
    Face("Horizon", .orange) { Panorama(panel: $0) },
    Face("Heritage", pearl) { Chronometer(panel: $0) },
    Face("Pure", standbyBlue) { Meridian(panel: $0) },
    Face("Redline", .orange) { RedlineFace(panel: $0) },
    Face("Phosphor", .green) { PhosphorFace(panel: $0) },
    Face("Halation", .orange) { HalationFace(panel: $0) },
    Face("Warp", ice, moving: true) { MotionStudioFace(panel: $0, style: .warp) },
    Face("Lightwell", .purple, moving: true) { MotionStudioFace(panel: $0, style: .lightwell) },
    Face("Windtunnel", jade, moving: true) { MotionStudioFace(panel: $0, style: .windtunnel) },
    Face("Catenary", .white) { CatenaryFace(panel: $0) },
    Face("Ticker", pearl) { TickerFace(panel: $0) },
    Face("Eclipse", pearl) { EclipseFace(panel: $0) },
  ]
}
