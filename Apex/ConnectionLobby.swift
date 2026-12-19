import SwiftUI

/// Cold-start screen only. A live session never returns here because of signal loss.
struct ConnectionLobby: View {
  let source: Source
  let status: Telemetry.Status?
  let model: GarageCar
  let pairing: Bool
  let settings: () -> Void
  let demo: () -> Void
  let gps: () -> Void

  private var title: LocalizedStringKey {
    if source == .gps { return "Waiting for GPS" }
    switch status {
    case .connecting, .waitingForData: return "Connecting to your car"
    default: return "Waiting for your car"
    }
  }

  private var detail: LocalizedStringKey {
    if source == .gps {
      return status == .gpsPermission ? "Enable location in Settings" : "Apex needs a reliable location fix to show speed."
    }
    switch status {
    case .needsVIN, .needsKey: return "Set up Tesla Bluetooth in Settings."
    case .disconnected: return "Connect from Settings to resume Tesla Bluetooth."
    default: return "The dashboard opens when live speed is available."
    }
  }

  var body: some View {
    ZStack(alignment: .topTrailing) {
      HStack(spacing: 25) {
        ZStack {
          Ellipse().fill(Color(red: 0.13, green: 0.22, blue: 0.33)).blur(radius: 53)
            .frame(width: 264, height: 127).offset(y: 14)
          Ellipse().fill(.black).blur(radius: 10)
            .frame(width: 230, height: 27).offset(y: 63)
          Image(model.roadAsset).resizable().scaledToFit().frame(width: 340, height: 226)
        }.frame(width: 392, height: 254).accessibilityHidden(true)

        VStack(alignment: .leading, spacing: 0) {
          Text("APEX").font(.system(size: 13, weight: .semibold, design: .monospaced))
            .tracking(5).foregroundStyle(.white.opacity(0.62)).accessibilityHidden(true)
          Text(title).font(.system(size: 36, weight: .semibold)).tracking(-1)
            .accessibilityAddTraits(.isHeader).padding(.top, 10)
          Text(detail).font(.system(size: 18)).foregroundStyle(.white.opacity(0.70))
            .fixedSize(horizontal: false, vertical: true).padding(.top, 6)
          if !pairing {
            HStack(spacing: 18) {
              Button(action: demo) { Label("Try Demo", systemImage: "play.fill") }
                .buttonStyle(.borderedProminent).tint(.white).foregroundStyle(.black)
              if source != .gps { Button("Use GPS", action: gps).buttonStyle(.plain).frame(minHeight: 48) }
            }.font(.system(size: 18, weight: .semibold)).controlSize(.large).padding(.top, 18)
          }
          Text("Set up while parked. Use your vehicle’s speedometer.")
            .font(.system(size: 14)).foregroundStyle(.white.opacity(0.60))
            .fixedSize(horizontal: false, vertical: true).padding(.top, 14)
        }.frame(width: 380, alignment: .leading)
      }.frame(width: 900, height: 400)
      Button(action: settings) {
        Image(systemName: "slider.horizontal.3").font(.system(size: 22, weight: .semibold))
          .frame(width: 56, height: 56).contentShape(Rectangle())
      }.buttonStyle(.plain).padding(.trailing, 71).padding(.top, 6)
        .accessibilityLabel("Settings")
    }
  }
}
