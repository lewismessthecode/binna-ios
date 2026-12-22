import SwiftUI

private let enamel = Color(red: 1, green: 0.972, blue: 0.91)
private let phosphorGreen = Color(red: 0.75, green: 1, blue: 0.59)
private let coral = Color(red: 1, green: 0.28, blue: 0.18)
private let windSilver = Color(red: 0.74, green: 0.79, blue: 0.85)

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

/// Decorative clocks do not tick in thumbnails, at rest, during dropouts or with system motion limits.
private struct StudioClock<Content: View>: View {
  let panel: Panel
  var enabled = true
  @ViewBuilder let content: (Double) -> Content
  var body: some View {
    if enabled && panel.distance < 0 && (panel.sample.mph ?? 0) > 0 {
      TimelineView(.animation(minimumInterval: 1.0 / 24)) { content($0.date.timeIntervalSinceReferenceDate) }
    } else { content(1.85) }
  }
}

struct CatenaryFace: View {
  let panel: Panel
  private static let left = CGPoint(x: 89, y: 254)
  private static let right = CGPoint(x: 811, y: 254)
  private static let arc = Path { path in
    path.move(to: left)
    path.addQuadCurve(to: right, control: CGPoint(x: 450, y: 447))
  }

  var body: some View {
    ZStack {
      Color(red: 0.037, green: 0.044, blue: 0.059)
      StudioClock(panel: panel) { time in
        Canvas { c, _ in
          let available = panel.sample.mph != nil
          let sweep = 0.5 + 0.35 * sin(time * .pi / 3.8 - 1.53)
          let light = available ? Color(red: 0.91, green: 0.95, blue: 1) : Color(white: 0.67)
          let silver = Color(red: 0.47, green: 0.63, blue: 0.80)
          func illumination(_ t: Double) -> (core: Double, reflection: Double) {
            let edge = pow(sin(.pi * t), 1.3)
            let broad = available ? opticalLobe(t - sweep, 0.16) : 0
            let specular = available ? opticalLobe(t - sweep + 0.017, 0.064) : 0
            return (edge * (0.28 + 0.26 * broad + 0.32 * specular), edge * broad * 0.20)
          }
          func shading(_ tint: Color, diffuse: Bool) -> GraphicsContext.Shading {
            let stops = (0...48).map { n in
              let t = Double(n) / 48
              let energy = illumination(t)
              return Gradient.Stop(color: tint.opacity(diffuse ? energy.reflection : energy.core), location: t)
            }
            return .linearGradient(Gradient(stops: stops), startPoint: Self.left, endPoint: Self.right)
          }
          // Both passes use the same uninterrupted Bézier. No overlapping segment caps.
          if available {
            c.drawLayer { reflection in
              reflection.addFilter(.blur(radius: 3.3))
              reflection.stroke(Self.arc, with: shading(silver, diffuse: true), lineWidth: 6)
            }
          }
          c.stroke(Self.arc, with: shading(light, diffuse: false), style: StrokeStyle(lineWidth: 1.65, lineCap: .round))
        }
      }.accessibilityHidden(true)
      StudioSpeed(panel: panel, y: 162, size: 201, unitY: 281)
    }
  }
}

struct TickerFace: View {
  let panel: Panel
  @State private var flip: Flip?

  private struct Flip {
    let old: [String], start: Date, duration: Double, stagger: Double, rising: Bool
    var end: Date { start.addingTimeInterval(duration + 2 * stagger) }
  }

  var body: some View {
    ZStack {
      RadialGradient(colors: [Color(white: 0.107), Color(white: 0.052)], center: .center, startRadius: 40, endRadius: 465)
      if let flip, panel.distance < 0, panel.sample.mph != nil {
        TimelineView(.animation(minimumInterval: 1.0 / 60)) { tick in
          let elapsed = tick.date.timeIntervalSince(flip.start)
          board(flip: flip, elapsed: elapsed)
        }.task(id: flip.start) {
          try? await Task.sleep(for: .seconds(max(0, flip.end.timeIntervalSinceNow)))
          if !Task.isCancelled { self.flip = nil }
        }
      } else { board() }
      Text(panel.unit).font(.system(size: 25, weight: .medium)).foregroundStyle(enamel.opacity(0.86))
        .position(x: 450, y: 351)
    }.onChange(of: panel.speed, initial: true) { previous, current in
      guard let new = Int(current) else { flip = nil; return }
      guard panel.distance < 0, new > 0, let old = Int(previous), old != new else { flip = nil; return }
      let rapidity = min(1, Double(abs(new - old)) / 14)
      flip = Flip(old: Self.digits(for: old),
                  start: .now, duration: 0.235 - 0.125 * rapidity,
                  stagger: 0.061 - 0.038 * rapidity, rising: new > old)
    }.onChange(of: panel.distance < 0) { _, enabled in
      if !enabled { flip = nil }
    }
  }

  /// Place order is ones, tens, hundreds; view order is its reverse. Keep all three hinges mounted.
  private static func digits(for speed: Int) -> [String] {
    [1, 10, 100].map { String(speed / $0 % 10) }
  }

  private func board(flip: Flip? = nil, elapsed: Double = 0) -> some View {
    let missing = panel.sample.mph == nil
    let digits = Int(panel.speed).map(Self.digits(for:)) ?? ["", "", ""]
    return HStack(spacing: 13) {
      ForEach([2, 1, 0], id: \.self) { place in
        let next = digits[place]
        let previous = flip?.old[place] ?? next
        let progress = flip.map { min(1, max(0, (elapsed - Double(place) * $0.stagger) / $0.duration)) } ?? 1
        let animates = flip != nil && previous != next && progress < 1
        // Demo can show the old leaf. On a live source never show an obsolete digit.
        let oldLeaf = panel.demo ? previous : next
        flap(oldLeaf, next, progress: animates ? progress : 1, rising: flip?.rising ?? true)
      }
    }.overlay {
      if missing { Color.clear.frame(width: 156, height: 24).speedAvailability(panel, width: 137, height: 7) }
    }.position(x: 450, y: 188)
  }

  private func flap(_ old: String, _ next: String, progress: Double, rising: Bool) -> some View {
    ZStack {
      RoundedRectangle(cornerRadius: 17).fill(Color(white: 0.035))
      VStack(spacing: 0) {
        half(next, top: true)
        half(progress < 1 ? old : next, top: false)
      }
      if progress < 1 {
        let first = progress < 0.5
        let p = first ? progress * 2 : (1 - progress) * 2
        let angle = (first == rising ? -1.0 : 1.0) * p * 89.9
        let top = first == rising
        // On a reverse flip the stationary far half should already be the incoming one.
        if !rising {
          VStack(spacing: 0) { half(old, top: true); half(next, top: false) }
        }
        half(first ? old : next, top: top)
          .overlay(Color.black.opacity(p * 0.34))
          .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0),
                            anchor: top ? .bottom : .top, perspective: 0.64)
          .offset(y: top ? -63 : 63)
      }
      RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.20), lineWidth: 1.5).padding(4)
      Rectangle().fill(.black).frame(height: 2.5).padding(.horizontal, 4)
      HStack { hinge; Spacer(); hinge }.padding(.horizontal, 5)
    }.frame(width: 178, height: 259).clipShape(.rect(cornerRadius: 17))
  }

  private func half(_ digit: String, top: Bool) -> some View {
    ZStack {
      LinearGradient(colors: top ? [Color(white: 0.118), Color(white: 0.175)] : [Color(white: 0.21), Color(white: 0.08)],
                     startPoint: .top, endPoint: .bottom)
      Text(digit).font(.system(size: 232, weight: .semibold)).fontWidth(.condensed).monospacedDigit()
        .lineLimit(1).minimumScaleFactor(0.60).foregroundStyle(enamel)
        .frame(width: 168, height: 252).offset(y: (top ? 63 : -63) - 5)
    }.frame(width: 170, height: 126).clipped()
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
    let available = panel.sample.mph != nil
    let rim = AngularGradient(stops: [
      .init(color: sun.opacity(0.38), location: 0), .init(color: enamel, location: 0.115),
      .init(color: sun.opacity(0.62), location: 0.23), .init(color: .clear, location: 0.42),
      .init(color: .clear, location: 0.805), .init(color: sun.opacity(0.38), location: 1)
    ], center: .center)
    ZStack {
      Color(white: 0.074)
      // Restore the first version's thin, asymmetric crescent. Only the scattered edge light breathes.
      StudioClock(panel: panel) { time in
        Circle().strokeBorder(rim, lineWidth: 8).frame(width: 331, height: 331)
          .blur(radius: 13).opacity(available ? 0.95 + 0.045 * sin(time * 0.88) : 0.32)
      }.accessibilityHidden(true)
      Circle().fill(Color(white: 0.008)).frame(width: 323, height: 323)
      Circle().strokeBorder(rim, lineWidth: 4).frame(width: 328, height: 328)
        .opacity(available ? 1 : 0.43)
      StudioSpeed(panel: panel, y: 181, size: 135, unitY: 259, width: 288, tint: .white)
    }.saturation(available ? 1 : 0)
  }
}

private func opticalLobe(_ distance: Double, _ spread: Double) -> Double {
  let u = distance / spread
  return exp(-(u * u))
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
      StudioClock(panel: panel, enabled: panel.demo) { time in
        Canvas { c, _ in
          let phase = time.truncatingRemainder(dividingBy: 20 * .pi)
          let synthetic = panel.demo && panel.distance < 0 && (panel.sample.mph ?? 0) > 0
          let pitch = synthetic ? 20 * sin(phase * 0.6) : 0
          let drift = synthetic ? 24 * sin(phase * 0.4 + 1) : 0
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
          // The extra graduated tapes are illustrative. Numbered values appear in Demo only.
          for sign in [-1.0, 1.0] {
            let x = cx + sign * 272
            let shift = sign < 0 ? pitch : pitch * 0.66 + drift * 0.26
            c.stroke(segment(CGPoint(x: x, y: 89), CGPoint(x: x, y: 267)), with: .color(tint.opacity(0.22)), lineWidth: 1)
            for n in -8...8 {
              let y = cy + Double(n) * 13 + shift
              let fade = max(0, 1 - abs(y - cy) / 96)
              guard fade > 0 else { continue }
              let major = n.isMultiple(of: 3), length = major ? 31.0 : 13
              c.stroke(segment(CGPoint(x: x, y: y), CGPoint(x: x - sign * length, y: y)),
                       with: .color(tint.opacity(fade * (major ? 0.82 : 0.52))), lineWidth: major ? 1.8 : 1)
              if panel.demo && major {
                c.draw(Text(verbatim: String(sign < 0 ? n * 5 : 120 + n * 10)).font(.system(size: 13, design: .monospaced))
                  .foregroundStyle(tint.opacity(fade)), at: CGPoint(x: x + sign * 25, y: y))
              }
            }
            c.stroke(segment(CGPoint(x: x + sign * 3, y: cy), CGPoint(x: x - sign * 41, y: cy)),
                     with: .color(tint.opacity(0.86)), lineWidth: 1.8)
          }
          for n in -14...14 {
            let x = cx + Double(n) * 15 + drift, fade = max(0, 1 - abs(x - cx) / 180)
            guard fade > 0 else { continue }
            let major = n.isMultiple(of: 4)
            c.stroke(segment(CGPoint(x: x, y: 330), CGPoint(x: x, y: major ? 344 : 338)),
                     with: .color(tint.opacity(fade * (major ? 0.78 : 0.46))), lineWidth: 1.4)
            if panel.demo && major {
              c.draw(Text(verbatim: String(180 + n * 5)).font(.system(size: 13, design: .monospaced))
                .foregroundStyle(tint.opacity(fade)), at: CGPoint(x: x, y: 358))
            }
          }
          c.stroke(segment(CGPoint(x: cx, y: 320), CGPoint(x: cx, y: 344)), with: .color(tint.opacity(0.87)), lineWidth: 1.8)
        }
      }.accessibilityHidden(true)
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
  enum Style { case warp, windtunnel }
  let panel: Panel
  let style: Style
  @State private var motion = OpticalMotion()
  private static let warpGain = 0.34
  private var level: Double {
    let mph = max(0, panel.sample.mph ?? 0)
    guard style == .warp else { return min(1, mph / 76) }
    // Integrate the higher rate in OpticalMotion, never multiply elapsed phase by live speed.
    let kmh = mph * 1.609344
    let ramp = min(1, max(0, (kmh - 120) / 20))
    return min(1, kmh / 120) + Self.warpGain * ramp * ramp * (3 - 2 * ramp)
  }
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
        artwork(phase: 1.56, speed: min(1, level), boost: 0)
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
    return ZStack {
      if style == .windtunnel {
        RadialGradient(colors: [Color(red: 0.086, green: 0.094, blue: 0.105), Color(white: 0.021)],
                       center: .center, startRadius: 40, endRadius: 545)
      } else {
        // One full-bleed optical field. Nothing is composited behind the numerals.
        Color(red: 0.031, green: 0.016, blue: 0.017)
      }
      Canvas { context, _ in
        switch style {
        case .warp: warp(context, phase, speed, boost)
        case .windtunnel: airflow(context, phase, speed)
        }
      }
      if style == .windtunnel {
        Ellipse().fill(.black.opacity(0.9)).frame(width: 357, height: 16)
          .blur(radius: 8).position(x: 651, y: 261)
        Image("GrandPrixSide").resizable().scaledToFit().frame(width: 367, height: 101)
          .brightness(-0.105).contrast(1.13).saturation(missing ? 0 : 0.25).opacity(missing ? 0.45 : 0.86).position(x: 653, y: 219)
      }
    }.saturation(missing ? 0 : 1).accessibilityHidden(true)
  }

  private struct Star {
    let dx: Double, dy: Double, offset: Double, rate: Double, tone: Double, mass: Double
  }
  private static let baseCount = 174
  private static let stars = (0..<(baseCount + 210)).map { i in
    func random(_ j: Int) -> Double {
      let n = sin(Double(i * 6 + j + 1) * 71.719) * 43758.5453
      return n - floor(n)
    }
    let a = random(0) * 2 * Double.pi
    return Star(dx: cos(a), dy: sin(a) * 0.63, offset: random(1), rate: 0.18 + random(2) * 0.66,
                tone: random(3), mass: random(4))
  }

  private func warp(_ c: GraphicsContext, _ phase: Double, _ rate: Double, _ boost: Double) {
    let speed = min(1, rate)
    let surge = min(1, max(0, (rate - 1) / Self.warpGain))
    let copper = Color(red: 0.94, green: 0.33, blue: 0.22)
    let amber = Color(red: 0.99, green: 0.65, blue: 0.39)
    let silver = Color(red: 1, green: 0.927, blue: 0.85)
    let focus = CGPoint(x: 619, y: 131)
    let drive = speed * speed * (3 - 2 * speed)
    // The vanishing point is defined by the rays, not a colored radial backdrop.
    func legibility(at point: CGPoint) -> Double {
      // Reduce the optical energy of the rays themselves, with no mask edge or backing plate.
      let x = (point.x - 450) / 188, y = (point.y - 197) / 107
      let base = 1 - drive * 0.83 * exp(-(x * x + y * y))
      guard surge > 0 else { return base }
      let dx = max(0, abs(point.x - 450) - 155) / 86
      let dy = max(0, abs(point.y - 198) - 90) / 54
      return base * (1 - surge * 0.94 * exp(-(dx * dx + dy * dy)))
    }
    let stretch = pow(speed, 1.86)
    // The additional layer is fine copper spray, not another layer of white highlights.
    let count = surge > 0 ? Self.stars.count : Self.baseCount
    for i in 0..<count {
      let star = Self.stars[i]
      let extra = i >= Self.baseCount
      let q = star.offset + phase * star.rate * 0.79
      let z = q - floor(q)
      let radius = 22 + 918 * z * z
      let head = CGPoint(x: focus.x + star.dx * radius, y: focus.y + star.dy * radius)
      let energy = (0.23 + star.mass * 0.68) * pow(sin(.pi * z), 1.36) * (0.39 + 0.61 * drive)
      let alpha = energy * (extra ? surge * 0.74 : 1)
      let color = extra ? (star.tone > 0.73 ? amber : copper)
                        : (star.tone > 0.38 ? silver : star.tone > 0.16 ? copper : amber)
      let length = (1.3 + stretch * 367 + boost * 137 + surge * 78) * (0.32 + star.mass * 0.68) * z
      let extent = min(radius, length)
      let tip = extra ? 0.65 + star.mass * 0.84 : 0.62 + star.mass * (1.02 + stretch * 0.86)
      if extent < 3.3 {
        c.fill(Path(ellipseIn: CGRect(x: head.x, y: head.y, width: tip, height: tip)),
               with: .color(color.opacity(alpha * legibility(at: head))))
      } else {
        let tail = CGPoint(x: head.x - star.dx * extent, y: head.y - star.dy * extent)
        let ray = segment(tail, head)
        func rayGradient(_ tint: Color, strength: Double) -> GraphicsContext.Shading {
          let stops = [0.0, 0.32, 0.57, 0.8, 1].map { u in
            let point = CGPoint(x: tail.x + (head.x - tail.x) * u, y: tail.y + (head.y - tail.y) * u)
            return Gradient.Stop(color: tint.opacity(alpha * pow(u, 1.24) * legibility(at: point) * strength), location: u)
          }
          return .linearGradient(Gradient(stops: stops), startPoint: tail, endPoint: head)
        }
        if !extra && stretch > 0.36 && star.mass > 0.72 {
          c.stroke(ray, with: rayGradient(copper, strength: 0.14 * drive), lineWidth: tip + 4.4)
        }
        c.stroke(ray, with: rayGradient(color, strength: 1), style: StrokeStyle(lineWidth: tip, lineCap: .round))
      }
    }
  }

  private func airflow(_ c: GraphicsContext, _ phase: Double, _ speed: Double) {
    // Wind-tunnel smoke study: the strands wrap around the side silhouette.
    let cool = Color(red: 0.37, green: 0.55, blue: 0.67)
    let cold = Color(red: 0.66, green: 0.81, blue: 0.89)
    let intensity = missing ? 0.15 : 0.48 + 0.44 * speed
    let streams: [(base: Double, lift: Double, mass: Double)] = [
      (121, -31, 3), (149, -45, 10), (165, -51, 5.2), (190, -54, 7.3), (210, -57, 3.8),
      (251, -0.8, 3.1), (258, 0.2, 4.6), (268, 1.1, 2.2)
    ]
    for (index, stream) in streams.enumerated() {
      let underfloor = index >= 5
      func shape(_ t: Double) -> (x: Double, y: Double, width: Double) {
        let x = 352 + 565*t
        func g(_ center: Double, _ spread: Double) -> Double { exp(-pow((x-center)/spread, 2)) }
        let wake = max(0, min(1, (x-779)/138))
        let shear = sin(10.5*wake - phase*3.2 + Double(index)*0.61)
        let lift = 0.31*g(545,91) + 0.98*g(697,135) + 0.17*g(797,75)
        let y: Double
        if underfloor {
          // Tight near the floor. Only the wake opens after the diffuser;
          // the bottom boundary stays near the ground, not a mirrored roof arc.
          let exit = max(0, min(1, (x - 772) / 145))
          let spread = exit*exit*(3-2*exit)
          y = stream.base + stream.lift*g(704,115)
            + spread*(Double(index - 5)*8 - 9 + 3.2*shear)
        } else {
          y = stream.base + stream.lift*lift + wake*wake*((8 + Double(index % 3)*2)*shear + stream.lift*0.15)
        }
        let width = stream.mass * (0.68 + 0.22*g(518,131) - 0.22*g(699,62) + 0.39*wake)
        return (x,y,width)
      }
      func ribbon(_ a: Double, _ b: Double, _ halfWidth: Double, offset: Double = 0) -> Path {
        Path { p in
          for side in [1.0,-1.0] {
            for j in 0...46 {
              let u = Double(j)/46
              let t = a + (b-a)*(side > 0 ? u : 1-u)
              let q = shape(t)
              let taper = 0.14 + 0.86*pow(max(0,sin(.pi*(t-a)/(b-a))),0.44)
              let pt = CGPoint(x: q.x, y: q.y + q.width*(offset + side*halfWidth*taper))
              if j == 0 && side > 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
          }
          p.closeSubpath()
        }
      }
      func shade(_ a: Double, _ b: Double, _ tint: Color, _ opacity: Double) -> GraphicsContext.Shading {
        let alpha = opacity*intensity
        return .linearGradient(Gradient(stops: [
          .init(color: .clear, location: 0), .init(color: tint.opacity(alpha*0.33), location: 0.23),
          .init(color: tint.opacity(alpha), location: 0.56), .init(color: tint.opacity(alpha*0.56), location: 0.78),
          .init(color: .clear, location: 1)
        ]), startPoint: CGPoint(x: shape(a).x, y: 0), endPoint: CGPoint(x: shape(b).x, y: 0))
      }
      let start = [0.10, 0.02, 0.18, 0.06, 0.25, 0.15, 0.23, 0.37][index]
      let end = [0.96, 1.0, 0.88, 1.0, 0.91, 0.92, 1.0, 0.95][index]
      let light = [0.42, 0.96, 0.57, 0.88, 0.60, 0.50, 0.67, 0.32][index]
      var mist = c
      mist.addFilter(.blur(radius: 3.6))
      mist.fill(ribbon(start, end, 1.16), with: shade(start, end, cool, 0.42 * light))
      var body = c
      body.addFilter(.blur(radius: 1.25))
      for (w, alpha) in [(0.76,0.16),(0.49,0.15),(0.25,0.17)] {
        body.fill(ribbon(start, end, w), with: shade(start, end, cold, alpha*light))
      }
      let movement = phase * (0.48 + Double(index)*0.026) + Double(index)*0.217
      let b = start + 0.13 + (end - start - 0.13)*(movement-floor(movement))
      let a = max(start, b - (0.24 + 0.10*speed))
      body.fill(ribbon(a, b, 0.24, offset: -0.17), with: shade(a, b, windSilver, 0.27*light))
      if index == 1 || index == 3 {
        body.fill(ribbon(0.26, 0.94, 0.11, offset: -0.34), with: shade(0.26, 0.94, cold, 0.28))
      }
    }
  }
}
