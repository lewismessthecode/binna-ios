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
  static func migrateSelection(in defaults: UserDefaults) {
    guard let old = defaults.string(forKey: "face") else { return }
    let replacement: String
    switch old {
    case "Aurelia", "Ticker", "Catenary", "Horizon": replacement = slipstream.rawValue
    case "Orbit", "Halation": replacement = "Eclipse"
    case "Sprint", "Autobahn", "Redline", "Maranello": replacement = "Rosso"
    case "Heritage": replacement = "Corsa"
    case "Lightwell": replacement = "Warp"
    case "Tempo", "Dusk":
      defaults.set(old == "Tempo" ? 1 : 2, forKey: "stackPage")
      replacement = bento.rawValue
    default: return
    }
    defaults.set(replacement, forKey: "face")
  }

  var name: String { String(localized: String.LocalizationValue(rawValue)) }
  static let slipstream = Face("Slipstream", ice, moving: true) { Lane(p: $0) }
  static let bento = Face("Bento", standbyBlue) { Bento(p: $0) }

  // One order for dashboard swipes, the gallery, and Settings.
  static let allCases: [Face] = [
    slipstream,
    bento,
    Face("Pure", standbyBlue) { Meridian(panel: $0) },
    Face("Warp", .red, moving: true) { MotionStudioFace(panel: $0, style: .warp) },

    // Signature
    Face("Windtunnel", Color(white: 0.74), moving: true) { MotionStudioFace(panel: $0, style: .windtunnel) },
    Face("Eclipse", pearl, moving: true) { EclipseFace(panel: $0) },
    Face("Phosphor", .green, moving: true) { PhosphorFace(panel: $0) },
    Face("Cyber", Color(white: 0.74)) { Foundry(panel: $0) },

    // Mechanical
    Face("Corsa", .yellow) { Rally(p: $0, style: .sun) },
    Face("Rosso", .red) { Rally(p: $0, style: .twin) },
  ]
  // Kept for restoration, but not selectable or decoded as active faces.
  private static let archived: [Face] = [
    Face("Ticker", pearl, moving: true) { TickerFace(panel: $0) },
    Face("Catenary", .white, moving: true) { CatenaryFace(panel: $0) },
    Face("Halation", .orange) { HalationFace(panel: $0) },
    Face("Redline", .orange) { RedlineFace(panel: $0) },
    Face("Horizon", .orange) { Panorama(panel: $0) },
    Face("Maranello", Color(red: 1, green: 0.45, blue: 0.51)) { Trio(p: $0) },
    Face("Heritage", pearl) { Chronometer(panel: $0) },
  ]
}
