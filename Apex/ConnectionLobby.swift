import SwiftUI

struct ConnectionLobby: View {
  let source: Source
  let status: Telemetry.Status?
  let pairing: Bool
  let settings: () -> Void
  let demo: () -> Void
  let gps: () -> Void

  private enum Action { case configure, permission, gps, demo, none }
  private var message: (title: LocalizedStringKey, detail: LocalizedStringKey, action: Action) {
    if pairing { return ("Pairing in progress", "Confirm in car with key card, then tap Connect", .none) }
    if source == .gps {
      switch status {
      case .gpsPermission: return ("Location is off", "Allow location access to use GPS speed.", .permission)
      case .weakGPS, .gpsUnavailable: return ("Weak GPS", "Move outdoors for a clearer signal.", .demo)
      default: return ("Waiting for GPS", "Your dashboard opens when speed is available.", .demo)
      }
    }
    switch status {
    case .needsVIN, .needsKey: return ("Connect your Tesla", "Or use GPS without pairing.", .configure)
    case .disconnected: return ("Connection paused", "Resume in Settings or use GPS.", .configure)
    case .pairingFailed, .pairingEnded, .confirmKey: return ("Check pairing", "Check the key status in Settings.", .configure)
    case .retrying: return ("Reconnecting…", "Keep your iPhone near the car.", .gps)
    case .waitingForData, .connected: return ("Waiting for vehicle data", "Your dashboard opens when speed is available.", .gps)
    default: return ("Connecting to your car", "Your dashboard opens when speed is available.", .gps)
    }
  }

  var body: some View {
    let state = message
    ZStack(alignment: .topTrailing) {
      HStack(spacing: 12) {
        StudioCar()
          .overlay(alignment: .bottom) {
            Image(systemName: "arrow.left.and.right").foregroundStyle(.white.opacity(0.48))
              .accessibilityHidden(true).allowsHitTesting(false)
          }
        VStack(alignment: .leading, spacing: 0) {
          Text(state.title).font(.system(size: 34, weight: .semibold)).tracking(-0.7)
            .lineLimit(1).minimumScaleFactor(0.78).accessibilityAddTraits(.isHeader)
          Text(state.detail).font(.system(size: 17)).foregroundStyle(.white.opacity(0.7))
            .fixedSize(horizontal: false, vertical: true).padding(.top, 9)
          HStack(spacing: 16) {
            Group {
              switch state.action {
              case .configure: Button("Car settings", action: settings)
              case .permission: Button("Open iPhone Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
              }
              case .gps: Button("Use GPS", action: gps)
              case .demo: Button("Try Demo", action: demo)
              case .none: EmptyView()
              }
            }.buttonStyle(.borderedProminent).tint(.white).foregroundStyle(.black).controlSize(.large)
            if state.action == .configure { Button("Use GPS", action: gps).frame(minHeight: 48) }
            if state.action != .demo && state.action != .none {
              Button("Try Demo", action: demo).frame(minHeight: 48).foregroundStyle(.white.opacity(0.78))
            }
          }.buttonStyle(.plain).font(.system(size: 16, weight: .semibold)).lineLimit(1)
            .minimumScaleFactor(0.8).padding(.top, 23)
        }.frame(width: 376, alignment: .leading)
      }.offset(y: -5).frame(width: 900, height: 400)
        .overlay(alignment: .bottom) {
          Text("Set up while parked. Use your vehicle’s speedometer.")
            .font(.system(size: 14)).foregroundStyle(.white.opacity(0.57)).padding(.bottom, 24)
        }
      Button(action: settings) {
        Image(systemName: "slider.horizontal.3").font(.system(size: 20, weight: .medium))
          .frame(width: 56, height: 56).contentShape(Rectangle())
      }.buttonStyle(.plain).padding(.trailing, 71).padding(.top, 6).accessibilityLabel("Settings")
    }
  }
}
