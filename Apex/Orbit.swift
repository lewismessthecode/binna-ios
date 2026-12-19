import SwiftUI

struct Orbit: View {
  let panel: Panel
  var body: some View {
    let top = panel.metric ? 240.0 : 160.0
    let velocity = min(1, panel.velocity / top)
    ZStack {
      RadialGradient(
        colors: [Color(red: 0.035, green: 0.13, blue: 0.18), .black], center: .center,
        startRadius: 10, endRadius: 325)
      OrbitScale(progress: velocity, limit: Int(top), active: panel.sample.mph != nil).animation(
        .easeOut(duration: 0.16), value: velocity)
      Text(panel.speed).font(.system(size: 164, weight: .bold, design: .rounded))
        .monospacedDigit().tracking(-5).speedAvailability(panel, width: 92, height: 8, tint: ice).position(x: 448, y: 204)
      label(panel.unit, 25, ice).position(x: 450, y: 298)
      label(panel.sample.gear, 45, ice).position(x: 221, y: 247)
      HStack(spacing: 3) {
        ForEach(-19..<40, id: \.self) { i in
          let value = panel.sample.power ?? 0
          let on = i < 0 ? value <= i * 3 : value > i * 4
          Capsule().fill(on ? (i < 0 ? jade : ice) : Color.white.opacity(i == 0 ? 0.8 : 0.16))
            .frame(width: 2, height: i == 0 ? 22 : 10)
        }
      }.position(x: 450, y: 335)
      label(panel.power + " kW", 24).position(x: 450, y: 371)
    }
  }
}
private struct OrbitScale: View, Animatable {
  var progress: Double
  let limit: Int, active: Bool
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }
  var body: some View {
    Canvas { c, _ in
      func pt(_ t: Double, _ d: Double) -> CGPoint {
        let a = (204 * t - 192) * Double.pi / 180
        return CGPoint(x: 450 + (324 + d) * cos(a), y: 258 + (214 + d) * sin(a))
      }
      let count = limit / 2
      let hue = Color(red: 0.03, green: 0.8, blue: 1)
      for k in 0..<6 {
        var path = Path()
        for i in 0...240 {
          let v = pt(Double(i) / 240, Double(k) * 2.3)
          if i == 0 { path.move(to: v) } else { path.addLine(to: v) }
        }
        c.stroke(path, with: .color(ice.opacity(k == 0 ? 0.38 : 0.06)), lineWidth: 0.75)
      }
      for i in 0...count {
        let t = Double(i) / Double(count)
        let large = i % 10 == 0
        var p = Path()
        p.move(to: pt(t, -5))
        p.addLine(to: pt(t, large ? -26 : i % 5 == 0 ? -19 : -13))
        c.stroke(
          p, with: .color(t <= progress && active ? ice : .white.opacity(large ? 0.76 : 0.34)),
          lineWidth: large ? 2 : 1)
        if large {
          c.draw(
            Text(String(i * 2)).font(.system(size: 17, weight: .medium, design: .rounded))
              .foregroundColor(t <= progress && active ? ice : .white.opacity(0.72)), at: pt(t, -47)
          )
        }
      }
      guard active else { return }
      var arc = Path()
      arc.move(to: pt(0, 0))
      for i in 1...200 { arc.addLine(to: pt(Double(i) * progress / 200, 0)) }
      c.drawLayer { layer in
        layer.addFilter(.blur(radius: 12))
        layer.stroke(arc, with: .color(hue), lineWidth: 10)
      }
      c.stroke(
        arc,
        with: .linearGradient(
          Gradient(colors: [.blue, hue, ice]), startPoint: pt(0, 0),
          endPoint: pt(max(0.01, progress), 0)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
      let tip = pt(progress, 0)
      c.fill(
        Path(ellipseIn: CGRect(x: tip.x - 5, y: tip.y - 5, width: 10, height: 10)),
        with: .color(.white))
    }
  }
}
struct CollectionView: View {
  @Binding var face: Face
  let metric: Bool
  @Environment(\.dismiss) var dismiss
  var body: some View {
    NavigationStack {
      ScrollViewReader { reader in
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 18) {
          ForEach(Face.allCases, id: \.self) { item in
            Button {
              face = item
              dismiss()
            } label: {
              VStack(alignment: .leading, spacing: 12) {
                Panel(face: item, sample: Sample(mph: 66, gear: "D", power: 46), metric: metric, distance: 0.3).foregroundStyle(
                  .white
                ).background(.black).scaleEffect(0.33).frame(width: 297, height: 132).clipShape(
                  RoundedRectangle(cornerRadius: 16)
                ).overlay(
                  RoundedRectangle(cornerRadius: 16).stroke(
                    item == face ? item.accent : .white.opacity(0.15), lineWidth: 1.5))
                HStack {
                  Text(item.rawValue).font(.headline)
                  Spacer()
                  if face == item {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(item.accent)
                  }
                }.padding(.horizontal, 6)
              }.frame(width: 297)
            }.buttonStyle(.plain).accessibilityLabel(item.rawValue).id(item.rawValue)
          }
        }.scrollTargetLayout().padding(.horizontal, 22)
      }.scrollTargetBehavior(.viewAligned).onAppear { reader.scrollTo(face.rawValue, anchor: .center) }
      }.navigationTitle("Choose a dashboard")
        .navigationBarTitleDisplayMode(.inline).toolbar { Button("Close") { dismiss() } }
    }
  }
}
