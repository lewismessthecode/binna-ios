import SwiftUI

private let enamel = Color(red: 1, green: 0.972, blue: 0.91)
private let phosphorGreen = Color(red: 0.75, green: 1, blue: 0.59)
private let coral = Color(red: 1, green: 0.28, blue: 0.18)
private let windMint = Color(red: 0.46, green: 0.88, blue: 0.82)

/// The artwork is deliberately separate from the live, immediately updated readout.
private struct StudioSpeed: View {
  let panel: Panel
  var x = 450.0, y = 173.0, size = 178.0, unitY = 285.0, width = 430.0
  var weight: Font.Weight = .medium
  var design: Font.Design = .default
  var tint: Color = enamel

  var body: some View {
    Text(panel.speed).font(.system(size: size, weight: weight, design: design))
      .monospacedDigit().tracking(-3).lineLimit(1).minimumScaleFactor(0.55)
      .foregroundStyle(tint).frame(width: width, height: size + 22)
      .speedAvailability(panel, width: min(108, width * 0.4), height: 6)
      .position(x: x, y: y)
    Text(panel.unit).font(.system(size: 25, weight: .medium)).foregroundStyle(tint.opacity(0.83))
      .position(x: x, y: unitY)
  }
}

struct CatenaryFace: View {
  let panel: Panel
  var body: some View {
    ZStack {
      Color(red: 0.049, green: 0.057, blue: 0.089)
      Path { p in
        p.move(to: CGPoint(x: 90, y: 254))
        p.addQuadCurve(to: CGPoint(x: 810, y: 254), control: CGPoint(x: 450, y: 448))
      }.stroke(LinearGradient(colors: [.clear, enamel.opacity(0.82), .clear], startPoint: .leading, endPoint: .trailing),
               style: StrokeStyle(lineWidth: 2.25, lineCap: .round))
      Circle().fill(enamel.opacity(0.9)).frame(width: 7, height: 7)
        .shadow(color: .white.opacity(0.62), radius: 7).position(x: 450, y: 351)
      StudioSpeed(panel: panel, y: 162, size: 201, unitY: 281)
    }
  }
}

struct TickerFace: View {
  let panel: Panel
  @State private var lastPlateCount = 2

  var body: some View {
    ZStack {
      RadialGradient(colors: [Color(white: 0.107), Color(white: 0.052)], center: .center, startRadius: 40, endRadius: 465)
      HStack(spacing: 13) {
        let glyphs = panel.sample.mph == nil ? Array(repeating: "", count: lastPlateCount) : panel.speed.map(String.init)
        ForEach(Array(glyphs.enumerated()), id: \.offset) { _, digit in
          flap(digit)
        }
      }.overlay {
        if panel.sample.mph == nil {
          Color.clear.frame(width: 156, height: 24).speedAvailability(panel, width: 137, height: 7)
        }
      }.position(x: 450, y: 188)
      Text(panel.unit).font(.system(size: 25, weight: .medium)).foregroundStyle(enamel.opacity(0.86))
        .position(x: 450, y: 351)
    }.onChange(of: panel.speed, initial: true) { _, text in
      if panel.sample.mph != nil { lastPlateCount = text.count }
    }
  }

  private func flap(_ digit: String) -> some View {
    ZStack {
      RoundedRectangle(cornerRadius: 17).fill(Color(white: 0.035))
      RoundedRectangle(cornerRadius: 14)
        .fill(LinearGradient(stops: [
          .init(color: Color(white: 0.126), location: 0), .init(color: Color(white: 0.157), location: 0.499),
          .init(color: Color(white: 0.191), location: 0.501), .init(color: Color(white: 0.105), location: 1)
        ], startPoint: .top, endPoint: .bottom))
        .strokeBorder(.white.opacity(0.12), lineWidth: 1.5).padding(4)
      Text(digit).font(.system(size: 242, weight: .semibold)).fontWidth(.condensed).monospacedDigit()
        .lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(enamel).offset(y: -6)
      VStack(spacing: 0) {
        Rectangle().fill(.black.opacity(0.94)).frame(height: 2.5)
        Rectangle().fill(.white.opacity(0.20)).frame(height: 1)
      }.padding(.horizontal, 4)
      HStack {
        hinge
        Spacer()
        hinge
      }.padding(.horizontal, 5)
    }.frame(width: 178, height: 259)
  }

  private var hinge: some View {
    RoundedRectangle(cornerRadius: 2).fill(LinearGradient(colors: [.black, .white.opacity(0.25), .black], startPoint: .leading, endPoint: .trailing))
      .strokeBorder(.black, lineWidth: 1.5).frame(width: 8, height: 37)
  }
}

struct EclipseFace: View {
  let panel: Panel
  private let sun = Color(red: 1, green: 0.78, blue: 0.51)
  var body: some View {
    ZStack {
      Color(white: 0.074)
      Circle().fill(sun.opacity(0.12)).frame(width: 368, height: 368).blur(radius: 25)
      Circle().fill(Color(white: 0.008)).frame(width: 323, height: 323)
      let rim = AngularGradient(stops: [
        .init(color: sun.opacity(0.38), location: 0), .init(color: enamel, location: 0.115),
        .init(color: sun.opacity(0.62), location: 0.23), .init(color: .clear, location: 0.42),
        .init(color: .clear, location: 0.805), .init(color: sun.opacity(0.38), location: 1)
      ], center: .center)
      Circle().strokeBorder(rim, lineWidth: 8).frame(width: 331, height: 331).blur(radius: 13)
      Circle().strokeBorder(rim, lineWidth: 4).frame(width: 328, height: 328)
      StudioSpeed(panel: panel, y: 181, size: 135, unitY: 259, width: 288, tint: .white)
    }
  }
}

struct RedlineFace: View {
  let panel: Panel
  var body: some View {
    ZStack {
      RadialGradient(colors: [Color(red: 0.20, green: 0.09, blue: 0.073), Color(white: 0.025)],
                     center: .top, startRadius: 8, endRadius: 380)
      Canvas { c, _ in
        let start = 146.0, end = 394.0
        let available = panel.sample.mph != nil
        let progress = min(1, (panel.sample.mph ?? 0) / 150)
        func point(_ degrees: Double, _ inset: Double = 0) -> CGPoint {
          let t = degrees * .pi / 180
          return CGPoint(x: 450 + (314 - inset) * cos(t), y: 224 + (154 - inset) * sin(t))
        }
        func rail(_ a: Double, _ b: Double, inset: Double = 0) -> Path {
          Path { p in
            p.move(to: point(a, inset))
            for n in 1...85 { p.addLine(to: point(a + (b - a) * Double(n) / 85, inset)) }
          }
        }
        c.stroke(rail(start, end), with: .color(.white.opacity(0.13)), lineWidth: 10)
        if progress > 0 {
          c.stroke(rail(start, start + (end - start) * progress), with: .linearGradient(
            Gradient(colors: [coral, Color(red: 1, green: 0.65, blue: 0.38)]),
            startPoint: CGPoint(x: 130, y: 240), endPoint: CGPoint(x: 655, y: 75)), lineWidth: 7)
        }
        for n in 0...44 {
          let t = start + (end - start) * Double(n) / 44
          let major = n.isMultiple(of: 4), redTick = available && n >= 38
          c.stroke(segment(point(t, 13), point(t, major ? 29 : 20)), with: .color(
            (redTick ? coral : enamel).opacity(redTick ? 0.93 : major ? 0.50 : 0.22)), lineWidth: major ? 1.7 : 0.9)
        }
        c.stroke(rail(361, 394, inset: -8), with: .color((available ? coral : .white).opacity(0.39)), lineWidth: 2)
      }
      StudioSpeed(panel: panel, y: 206, size: 163, unitY: 306, weight: .semibold)
    }
  }
}

struct PhosphorFace: View {
  let panel: Panel
  var body: some View {
    let tint = panel.sample.mph == nil ? Color(white: 0.65) : phosphorGreen
    ZStack {
      RadialGradient(colors: [tint.opacity(0.125), .black], center: .center, startRadius: 15, endRadius: 490)
      Canvas { c, _ in
        let cx = 450.0, cy = 178.0
        for y in stride(from: 18.0, to: 383, by: 5) {
          c.stroke(segment(CGPoint(x: 77, y: y), CGPoint(x: 823, y: y)), with: .color(tint.opacity(0.043)), lineWidth: 1)
        }
        for i in 0..<4 {
          let sx: Double = i.isMultiple(of: 2) ? -1 : 1, sy: Double = i < 2 ? -1 : 1
          let x = cx + sx * 197, y = cy + sy * 90
          let corner = Path { p in
            p.move(to: CGPoint(x: x - sx * 29, y: y)); p.addLine(to: CGPoint(x: x, y: y))
            p.addLine(to: CGPoint(x: x, y: y - sy * 25))
          }
          c.stroke(corner, with: .color(tint.opacity(0.84)), lineWidth: 2.2)
        }
        // Optical-frame references only: no target, heading or pitch data.
        for sign in [-1.0, 1.0] {
          let x = cx + sign * 272
          for n in -6...6 {
            let y = cy + Double(n) * 13
            let length = n == 0 ? 40.0 : n.isMultiple(of: 3) ? 23 : 11
            c.stroke(segment(CGPoint(x: x, y: y), CGPoint(x: x - sign * length, y: y)),
                     with: .color(tint.opacity(n == 0 ? 0.74 : 0.38)), lineWidth: n == 0 ? 2 : 1.2)
          }
        }
        for n in -10...10 {
          let x = cx + Double(n) * 14
          c.stroke(segment(CGPoint(x: x, y: 335), CGPoint(x: x, y: n.isMultiple(of: 5) ? 349 : 342)),
                   with: .color(tint.opacity(n == 0 ? 0.75 : 0.31)), lineWidth: 1.5)
        }
      }
      StudioSpeed(panel: panel, y: 174, size: 151, unitY: 294, width: 368, weight: .medium, design: .monospaced, tint: tint)
    }
  }
}

struct HalationFace: View {
  let panel: Panel
  var body: some View {
    let light = panel.sample.mph == nil ? Color(white: 0.54) : Color(red: 1, green: 0.63, blue: 0.32)
    ZStack {
      Color(red: 0.062, green: 0.044, blue: 0.04)
      let gradient = LinearGradient(stops: [
        .init(color: .clear, location: 0.05), .init(color: light.opacity(0.52), location: 0.37),
        .init(color: light.opacity(0.92), location: 0.66), .init(color: .clear, location: 0.97)
      ], startPoint: .leading, endPoint: .trailing)
      caustic.stroke(gradient, lineWidth: 43).blur(radius: 26)
      caustic.stroke(gradient, lineWidth: 13).blur(radius: 9)
      caustic.stroke(gradient, lineWidth: 2.4)
      ForEach(1..<5) { n in
        caustic.stroke(gradient.opacity(0.42 / Double(n)), lineWidth: 0.9).offset(y: Double(n) * 3.7)
      }
      StudioSpeed(panel: panel, y: 145, size: 176, unitY: 249)
    }
  }

  private var caustic: Path {
    Path { p in
      p.move(to: CGPoint(x: 38, y: 325))
      p.addCurve(to: CGPoint(x: 871, y: 303), control1: CGPoint(x: 297, y: 254), control2: CGPoint(x: 620, y: 366))
    }
  }
}

private func segment(_ a: CGPoint, _ b: CGPoint) -> Path {
  Path { $0.move(to: a); $0.addLine(to: b) }
}

/// Continuous phase when speed changes, without accumulating animation state per frame.
private struct OpticalMotion {
  var time = Date.now
  var phase = 0.0
  var from = 0.0
  var target = 0.0
  var boost = 0.0

  func frame(at date: Date) -> (phase: Double, speed: Double, boost: Double) {
    let dt = max(0, date.timeIntervalSince(time)), tail = exp(-dt / 0.29)
    let travel = target * dt + (from - target) * 0.29 * (1 - tail)
    return (phase + travel, target + (from - target) * tail, boost * exp(-dt / 0.38))
  }

  mutating func retarget(_ speed: Double, at now: Date) {
    let current = frame(at: now)
    phase = current.phase; time = now; from = current.speed
    boost = min(0.44, current.boost + max(0, speed - target) * 1.45)
    target = speed
  }
}

struct MotionStudioFace: View {
  enum Style { case warp, lightwell, windtunnel }
  let panel: Panel
  let style: Style
  @State private var motion = OpticalMotion()
  private var level: Double { min(1, max(0, (panel.sample.mph ?? 0) / 76)) }
  private var animates: Bool { panel.distance < 0 && level > 0 }
  private var missing: Bool { panel.sample.mph == nil }

  var body: some View {
    ZStack {
      if animates {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
          let f = motion.frame(at: timeline.date)
          artwork(phase: f.phase, speed: f.speed, boost: f.boost)
        }
      } else {
        artwork(phase: 1.56, speed: level, boost: 0)
      }
      if style == .windtunnel {
        StudioSpeed(panel: panel, x: 233, y: 175, size: 166, unitY: 275, width: 322, weight: .semibold)
      } else {
        StudioSpeed(panel: panel, y: 174, size: 169, unitY: 275, weight: .semibold, tint: .white)
      }
    }
    .onChange(of: animates, initial: true) { _, active in
      if active { motion = OpticalMotion(phase: 1.56, from: level, target: level) }
    }
    .onChange(of: level) { _, speed in
      if animates { motion.retarget(speed, at: .now) }
    }
  }

  private func artwork(phase: Double, speed: Double, boost: Double) -> some View {
    let base = style == .windtunnel ? Color(red: 0.027, green: 0.067, blue: 0.074)
      : style == .warp ? Color(red: 0.019, green: 0.052, blue: 0.126)
      : Color(red: 0.064, green: 0.036, blue: 0.128)
    return ZStack {
      RadialGradient(colors: [base, Color(white: 0.021)], center: .center, startRadius: 40, endRadius: 545)
      Canvas { context, _ in
        switch style {
        case .warp: warp(context, phase, speed, boost)
        case .lightwell: lightwell(context, phase, speed, boost)
        case .windtunnel: airflow(context, phase, speed)
        }
      }
      if style == .windtunnel {
        Ellipse().fill(.black.opacity(0.9)).frame(width: 357, height: 16)
          .blur(radius: 8).position(x: 651, y: 261)
        Image("GrandPrixSide").resizable().scaledToFit().frame(width: 367, height: 101)
          .saturation(missing ? 0 : 0.87).opacity(missing ? 0.54 : 1).position(x: 653, y: 219)
      } else {
        RadialGradient(stops: [
          .init(color: Color(red: 0.015, green: 0.020, blue: 0.038), location: 0),
          .init(color: Color(red: 0.015, green: 0.020, blue: 0.038).opacity(0.91), location: 0.53),
          .init(color: .clear, location: 1)
        ], center: .center, startRadius: 14, endRadius: 218).frame(width: 480, height: 310)
      }
    }.saturation(missing ? 0 : 1).accessibilityHidden(true)
  }

  private struct Star {
    let dx: Double, dy: Double, offset: Double, rate: Double, tone: Double, mass: Double
  }
  private static let stars = (0..<174).map { i in
    func random(_ j: Int) -> Double {
      let n = sin(Double(i * 6 + j + 1) * 71.719) * 43758.5453
      return n - floor(n)
    }
    let a = random(0) * 2 * Double.pi
    return Star(dx: cos(a), dy: sin(a) * 0.63, offset: random(1), rate: 0.18 + random(2) * 0.66,
                tone: random(3), mass: random(4))
  }

  private func warp(_ c: GraphicsContext, _ phase: Double, _ speed: Double, _ boost: Double) {
    let blue = Color(red: 0.36, green: 0.65, blue: 1)
    let silver = Color(red: 0.78, green: 0.93, blue: 1)
    let stretch = pow(speed, 2.15)
    for star in Self.stars {
      let q = star.offset + phase * star.rate * 0.79
      let z = q - floor(q), radius = 29 + 627 * z * z
      let head = CGPoint(x: 450 + star.dx * radius, y: 194 + star.dy * radius)
      let alpha = (0.28 + star.mass * 0.67) * sin(.pi * z) * (0.58 + 0.42 * speed)
      let color = star.tone > 0.36 ? silver : blue
      let extent = (2 + stretch * 259 + boost * 89) * (0.25 + star.mass * 0.75) * z
      let tip = 0.85 + star.mass * (1.05 + stretch)
      if extent < 4 {
        c.fill(Path(ellipseIn: CGRect(x: head.x, y: head.y, width: tip, height: tip)), with: .color(color.opacity(alpha)))
      } else {
        let tail = CGPoint(x: head.x - star.dx * extent, y: head.y - star.dy * extent)
        let ray = segment(tail, head)
        if stretch > 0.32 && star.mass > 0.67 {
          c.stroke(ray, with: .linearGradient(Gradient(colors: [.clear, blue.opacity(alpha * 0.17)]),
                                             startPoint: tail, endPoint: head), lineWidth: tip + 5)
        }
        c.stroke(ray, with: .linearGradient(Gradient(colors: [.clear, color.opacity(alpha * 0.52), color.opacity(alpha)]),
                                           startPoint: tail, endPoint: head), lineWidth: tip)
      }
    }
  }

  private func lightwell(_ c: GraphicsContext, _ phase: Double, _ speed: Double, _ boost: Double) {
    let violet = Color(red: 0.63, green: 0.43, blue: 1)
    let ice = Color(red: 0.68, green: 0.83, blue: 1)
    for i in 0..<14 {
      let q = Double(i) / 14 + phase * 0.66
      let z = q - floor(q), radius = 104 + z * z * 577
      let opacity = sin(.pi * z) * (0.18 + speed * 0.34)
      let spin = -0.16 - 0.27 * z + phase * 0.12
      func arc(_ start: Double, _ length: Double) -> Path {
        Path { p in
          for j in 0...22 {
            let a = start + length * Double(j) / 22 + spin
            let flatten = 0.40 + 0.12 * z
            let dx = cos(a) * radius, dy = sin(a) * radius * flatten
            let point = CGPoint(x: 450 + 0.98 * dx + 0.17 * dy, y: 193 - 0.17 * dx + 0.98 * dy)
            if j == 0 { p.move(to: point) } else { p.addLine(to: point) }
          }
        }
      }
      for k in 0..<5 {
        let a = Double(k) * 2 * .pi / 5 + Double(i % 4) * 0.13
        let band = arc(a, 0.98 + 0.17 * speed)
        let color = k.isMultiple(of: 2) ? violet : ice
        c.stroke(band, with: .color(color.opacity(opacity * 0.14)), lineWidth: 12 + 19 * boost)
        c.stroke(band, with: .color(color.opacity(opacity * 0.50)), lineWidth: 1.6)
        c.stroke(arc(a + 0.26, 0.13 + 0.42 * speed), with: .color(color.opacity(opacity)), lineWidth: 2 + speed * 1.5)
      }
    }
  }

  private func airflow(_ c: GraphicsContext, _ phase: Double, _ speed: Double) {
    for i in 0..<16 {
      let base = 123 + Double(i) * 10.7
      func point(_ t: Double) -> CGPoint {
        let x = 399 + t * 501
        let lift = 25 * exp(-pow((x - 653) / 109, 2))
        let wake = t > 0.64 ? sin(t * 37 + Double(i) * 0.49) * (t - 0.64) * 11 : 0
        return CGPoint(x: x, y: base + (i < 10 ? -lift : lift * 0.63) + wake)
      }
      func trace(_ a: Double, _ b: Double, _ steps: Int) -> Path {
        Path { p in
          p.move(to: point(a))
          for j in 1...steps { p.addLine(to: point(a + (b - a) * Double(j) / Double(steps))) }
        }
      }
      c.stroke(trace(0, 1, 42), with: .linearGradient(Gradient(colors: [.clear, windMint.opacity(0.33), .clear]),
                                                    startPoint: point(0), endPoint: point(1)), lineWidth: 0.9)
      if speed > 0 {
        let age = Double(i) * 0.618 + phase * 0.96
        let head = age - floor(age), tail = max(0, head - 0.11 * speed)
        if head > tail {
          c.stroke(trace(tail, head, 7), with: .linearGradient(Gradient(colors: [.clear, windMint.opacity(0.58 * sin(head * .pi))]),
                                                              startPoint: point(tail), endPoint: point(head)), lineWidth: 1.7)
        }
      }
    }
  }
}
