import SwiftUI

struct Chronometer: View {
  let panel: Panel
  private let ivory = Color(red: 0.97, green: 0.91, blue: 0.78)
  private let brass = Color(red: 0.64, green: 0.52, blue: 0.34)
  private let forest = Color(red: 0.045, green: 0.095, blue: 0.072)
  private let needle = Color(red: 0.88, green: 0.32, blue: 0.24)
  var body: some View {
    let limit: Double = panel.metric ? 240 : 160
    ZStack {
      LinearGradient(
        colors: [.black, forest, .black], startPoint: .leading,
        endPoint: .trailing)
      ForEach([170.0, 730.0], id: \.self) { x in
        VStack(spacing: 13) {
          label(x < 450 ? "DRIVE" : "POWER", 18, ivory.opacity(0.76))
          Rectangle().fill(brass.opacity(0.66)).frame(width: 92, height: 1)
          Text(x < 450 ? panel.sample.gear : panel.power).font(
            .system(size: 58, weight: .medium, design: .serif)
          ).foregroundStyle(ivory)
          label(x < 450 ? "GEAR" : "kW", 21, ivory.opacity(0.76))
        }.position(x: x, y: 203)
      }
      ZStack {
        Circle().fill(
          AngularGradient(
            colors: [ivory, brass, .black, brass, ivory, brass, .black, ivory], center: .center)
        ).shadow(radius: 10)
        Circle().fill(.black).padding(4)
        Circle().strokeBorder(brass.opacity(0.65), lineWidth: 1).padding(8)
        Circle().fill(
          RadialGradient(
            colors: [forest, .black], center: .center,
            startRadius: 5, endRadius: 180)
        ).padding(10)
        Canvas { c, _ in
          for i in 0...120 {
            let a = (134 + 272 * Double(i) / 120) * Double.pi / 180
            func pt(_ r: Double) -> CGPoint { CGPoint(x: 185 + r * cos(a), y: 185 + r * sin(a)) }
            let main = i % (panel.metric ? 10 : 15) == 0
            var p = Path()
            p.move(to: pt(170))
            p.addLine(to: pt(main ? 149 : i % 5 == 0 ? 155 : 163))
            c.stroke(p, with: .color(i > 99 ? needle : main ? ivory : ivory.opacity(0.5)), lineWidth: main ? 2 : 0.85)
            if main {
              c.draw(
                Text(String(Int(Double(i) * limit / 120))).font(
                  .system(size: 20, weight: .medium, design: .rounded)
                ).foregroundColor(ivory), at: pt(127))
            }
          }
        }
        if panel.sample.mph != nil {
          polygon([184, 19, 186, 19, 190, 220, 180, 220]).fill(needle).rotationEffect(.degrees(-136 + 272 * min(1, panel.velocity / limit))).animation(
            .easeOut(duration: 0.17), value: panel.velocity)
        }
        Circle().fill(.black.gradient).overlay(Circle().strokeBorder(brass.opacity(0.38), lineWidth: 1))
          .frame(width: 202,height: 202)
        Text(panel.speed).font(.system(size: 96,weight: .semibold,design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
          .foregroundStyle(ivory).frame(width: 178).speedAvailability(panel, width: 54, height: 5, tint: ivory).offset(y: -12)
        label(panel.unit, 23, ivory).offset(y: 51)
      }.frame(width: 370, height: 370)
    }
  }
}

struct Panorama: View {
  let panel: Panel
  var body: some View {
    ZStack {
      RadialGradient(colors: [Color(red: 1, green: 0.45, blue: 0.21), Color(red: 0.44, green: 0.15, blue: 0.24), Color(red: 0.12, green: 0.06, blue: 0.16), .black], center: UnitPoint(x: 0.5,y: 0.87), startRadius: 0, endRadius: 423)
      Circle().fill(LinearGradient(colors: [pearl, .orange], startPoint: .top, endPoint: .bottom))
        .frame(width: 156,height: 156).position(x: 450,y: 358)
      Canvas { c, _ in
        let ridges: [[Double]] = [
          [0,226,124,255,180,239,242,272,276,267,362,305,449,335,538,308,586,281,613,286,724,233,760,242,900,199],
          [0,256,81,278,134,268,231,311,319,306,424,337,520,326,603,303,687,297,751,271,900,247],
          [0,298,109,313,194,312,327,342,458,349,638,329,731,302,814,306,900,275]]
        for (i, ridge) in ridges.enumerated() {
          c.fill(polygon(ridge + [900,400,0,400]), with: .color([Color(red:0.34,green:0.12,blue:0.22),Color(red:0.16,green:0.07,blue:0.15),.black][i]))
        }
      }
      Text(panel.speed).font(.system(size: 222,weight: .bold, design: .rounded)).monospacedDigit().tracking(-8)
        .speedAvailability(panel, width: 110, height: 9, tint: pearl).position(x:450,y:133)
      label(panel.unit, 30, pearl).position(x:450,y:252)
      if panel.sample.gear != "–" { label(panel.sample.gear, 51).position(x:150,y:183) }
      if panel.sample.power != nil { label(panel.power + " kW", 35).position(x:745,y:183) }
    }
  }
}
