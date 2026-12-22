import SwiftUI

struct Instrument: View {
  let p: Panel
  var bronze = false
  var power = false
  var clock = false
  var size = 340.0
  var ink: Color { bronze ? Color(red: 0.97, green: 0.88, blue: 0.78) : Color(white: 0.87) }
  var needle: Color { bronze ? Color(red: 1, green: 0.22, blue: 0.32) : Color(red: 0.65, green: 0.70, blue: 1) }
  var value: Double? {
    power ? p.sample.power.map { Double($0) } : p.sample.mph.map { _ in p.velocity }
  }
  var lower: Double { power ? -80 : 0 }
  var upper: Double { power ? 240 : p.metric ? 240 : 160 }
  var body: some View {
    ZStack {
      Image(bronze ? "Bronze" : "Steel").resizable().frame(width: 340, height: 340)
      Circle().fill(RadialGradient(
        colors: [bronze ? Color(red: 0.19, green: 0.047, blue: 0.065) : Color(red: 0.075, green: 0.08, blue: 0.12), .black],
        center: UnitPoint(x: 0.48, y: 0.38), startRadius: 16, endRadius: 164
      )).padding(10)
      Circle().strokeBorder(ink.opacity(0.28), lineWidth: 1).padding(11)
      Canvas { c, _ in
        let count = clock ? 60 : Int((upper - lower) / 4)
        let major = power && !clock ? 10 : 5
        for i in 0..<(clock ? count : count + 1) {
          let a =
            (clock ? Double(i) * 6 - 90 : 137 + 266 * Double(i) / Double(count)) * Double.pi / 180
          func point(_ r: Double) -> CGPoint { CGPoint(x: 170 + r * cos(a), y: 170 + r * sin(a)) }
          let big = i % major == 0
          var line = Path()
          line.move(to: point(151))
          line.addLine(to: point(big ? 135 : 145))
          let color = big ? ink : ink.opacity(power && i < 20 ? 0.35 : 0.56)
          c.stroke(line, with: .color(color), lineWidth: big ? 2 : 0.8)
          if big {
            let number = clock ? (i == 0 ? 12 : i / 5) : i * 4 + Int(lower)
            c.draw(
              Text(String(number)).font(
                .system(size: clock ? 23 : 18, weight: .semibold, design: .rounded)
              ).foregroundColor(color), at: point(116))
          }
        }
      }
      if clock {
        let d = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
        let minute = Double(d.minute ?? 0)
        hand(78, 8, Double(d.hour ?? 0) * 30 + minute / 2, pearl)
        hand(121, 5, minute * 6, pearl)
        hand(138, 2, Double(d.second ?? 0) * 6, needle)
      } else {
        if let value {
          let angle = -133 + 266 * max(0, min(1, (value - lower) / (upper - lower)))
          hand(149, 4, angle, needle).animation(
            .easeOut(duration: 0.18), value: angle)
        }
        if bronze {
          Circle().fill(.black.gradient).frame(width: 166, height: 166).overlay(
            Circle().stroke(.white.opacity(0.16)))
          let reading = Text(power ? p.power : p.speed).font(
            .system(size: power ? 56 : 85, weight: .semibold, design: .rounded)
          ).monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
            .foregroundStyle(.white).frame(width: 150)
          Group {
            if power { reading }
            else { reading.speedAvailability(p, width: 54, height: 5, tint: pearl) }
          }.offset(y: -9)
          label(power ? "kW" : p.unit, 21, pearl).offset(y: 46)
        } else {
          label(power ? "kW" : p.unit, 21, ink).offset(y: 73)
        }
      }
      if clock || !bronze {
        Circle().fill(
          .linearGradient(colors: [.gray, .black], startPoint: .top, endPoint: .bottom)
        ).frame(width: 32, height: 32).shadow(radius: 3)
        Circle().fill(.black).frame(width: 23, height: 23)
      }
      Circle().fill(
        .linearGradient(
          stops: [
            .init(color: .white.opacity(0.10), location: 0),
            .init(color: .white.opacity(0.016), location: 0.41),
            .init(color: .clear, location: 0.72),
          ], startPoint: .topTrailing, endPoint: .bottomLeading)
      ).padding(12)
    }.frame(width: 340, height: 340).scaleEffect(size / 340).frame(width: size, height: size)
  }
  func hand(_ length: Double, _ width: Double, _ angle: Double, _ color: Color) -> some View {
    Capsule().fill(color).frame(width: width, height: length + 18).offset(y: 9 - length / 2)
      .rotationEffect(.degrees(angle)).shadow(color: color.opacity(0.7), radius: 4)
  }
}
struct Trio: View {
  let p: Panel
  var body: some View {
    ZStack {
      RadialGradient(colors: [Color(red: 0.125, green: 0.027, blue: 0.042), .black],
                     center: .center, startRadius: 58, endRadius: 405)
      Instrument(p: p, bronze: true, power: true, size: 206).position(x: 182, y: 232)
      Instrument(p: p, bronze: true, clock: true, size: 206).position(x: 718, y: 232)
      Instrument(p: p, bronze: true, size: 341).shadow(radius: 12).position(x: 450, y: 181)
      label(p.sample.gear, 34, pearl).position(x: 450, y: 373)
    }
  }
}
struct Twins: View {
  let p: Panel
  var body: some View {
    ZStack {
      LinearGradient(colors: [Color(red: 0.09, green: 0.095, blue: 0.135), .black],
                     startPoint: .top, endPoint: .bottom)
      Instrument(p: p, size: 286).position(x: 215, y: 202)
      Instrument(p: p, power: true, size: 286).position(x: 685, y: 202)
      VStack(spacing: 4) {
        label(p.sample.gear, 24, .white.opacity(0.83))
        Text(p.speed).font(.system(size: 81, weight: .semibold)).fontWidth(.condensed)
          .monospacedDigit().lineLimit(1).minimumScaleFactor(0.48).frame(width: 164, height: 96)
          .speedAvailability(p, width: 52, height: 5, tint: .white)
        label(p.unit, 20, .white.opacity(0.72))
        Rectangle().fill(.white.opacity(0.18)).frame(width: 74, height: 1).padding(.vertical, 6)
        label(p.power + " kW", 20, .white.opacity(0.7)).lineLimit(1).minimumScaleFactor(0.6)
      }.frame(width: 168)
    }
  }
}

enum GarageCar: String, CaseIterable {
  case sedan = "Model3", yellow911 = "Yellow911", crossover = "ModelY", pickup = "CyberTruck"
  case bike = "Moto", classic = "Speedster"
  case grandPrix = "GrandPrix", turbo = "Classic930"
  case countach = "Countach", trueno = "Trueno", stratos = "Stratos"

  var name: String {
    switch self {
    case .sedan: "Tesla Model 3"
    case .crossover: "Tesla Model Y"
    case .pickup: "Cybertruck"
    case .bike: "Moto"
    case .classic: "Speedster"
    case .grandPrix: "Grand Prix F1"
    case .turbo: "911 Turbo (930)"
    case .trueno: "Toyota AE86 Trueno"
    case .countach: "Countach LP500S"
    case .stratos: "Stratos HF"
    case .yellow911: "911 GT3 RS (992)"
    }
  }

  var sceneName: String? {
    switch self {
    case .sedan: "RoadModel3"
    case .pickup: "RoadTruck"
    case .trueno: "RoadTrueno"
    case .countach: "RoadCountach"
    case .turbo: "Road930"
    default: nil
    }
  }

  var roadAsset: String { self == .pickup ? "CyberTruckRear" : rawValue }
  var roadWidth: CGFloat {
    switch self {
    case .pickup: 138
    case .grandPrix: 148
    case .bike: 91
    case .countach: 139
    case .stratos: 121
    default: 130
    }
  }
}
struct Lane: View {
  @AppStorage("garageCar") private var model = GarageCar.sedan
  @Environment(\.accessibilityReduceMotion) private var reduced
  let p: Panel
  var body: some View {
    ZStack {
      if model.sceneName != nil {
        SlipstreamOrbit(panel: p, car: model).position(x: 623, y: 200)
      } else {
        FlowLane(speed: !reduced && p.distance < 0 ? (p.sample.mph ?? 0) : 0)
          .saturation(p.sample.mph == nil ? 0 : 1)
          .opacity(p.sample.mph == nil ? 0.28 : 1)
          .frame(width: 355, height: 400).position(x: 623, y: 200)
        // Keep the rear contact shadow attached to the vehicle across the change transition.
        ZStack(alignment: .bottom) {
          if model == .grandPrix {
            // Two contact patches under the rear tires, not one floating oval.
            HStack(spacing: 72) {
              ForEach(0..<2) { _ in
                Ellipse().fill(.black.opacity(0.62)).frame(width: 35, height: 8)
              }
            }.blur(radius: 2.5).offset(y: -11)
          } else {
            Ellipse().fill(.black.opacity(0.72))
              .frame(width: model == .bike ? 43 : model.roadWidth * 0.85, height: 13)
              .blur(radius: 5).offset(y: 2)
          }
          Image(model.roadAsset).resizable().scaledToFit()
            .frame(width: model.roadWidth, height: 158, alignment: .bottom)
        }.padding(.bottom, 20).frame(width: 180, height: 204, alignment: .bottom).id(model)
          .transition(.opacity)
          .position(x: 623, y: 204).accessibilityHidden(true)
      }
      Text(p.speed).font(.system(size: 174, weight: .bold, design: .rounded)).monospacedDigit()
        .tracking(-6).lineLimit(1).minimumScaleFactor(0.5)
        .frame(width: 310).speedAvailability(p, width: 96, height: 8).position(x: 244, y: 177)
      HStack(spacing: 24) {
        if p.sample.gear != "–" { Text(p.sample.gear).foregroundStyle(ice) }
        Text(p.unit)
      }.font(.system(size: 32, weight: .semibold, design: .rounded)).position(x: 244,y: 287)
      if p.sample.power != nil { label(p.power + " kW", 26, ice).position(x: 244, y: 351) }
    }
  }
}
struct Ribbon: View {
  let p: Panel
  var body: some View {
    ZStack {
      Canvas { c, _ in
        for i in 0..<42 {
          let d = Double(i) / 42
          var line = Path()
          line.move(to: CGPoint(x: 0, y: 276 + 25 * cos(d * 6)))
          line.addCurve(
            to: CGPoint(x: 450, y: 60 + d * 19),
            control1: CGPoint(x: 150 + d * 127, y: 280 - d * 50),
            control2: CGPoint(x: 90 + d * 70, y: 60 + d * 19))
          line.addCurve(
            to: CGPoint(x: 900, y: 276 + 25 * cos(d * 6)),
            control1: CGPoint(x: 810 - d * 70, y: 60 + d * 19),
            control2: CGPoint(x: 750 - d * 127, y: 280 - d * 50))
          c.stroke(
            line,
            with: .linearGradient(
              Gradient(colors: [
                amber.opacity(0.12), pearl.opacity(0.55), ice.opacity(0.19), pearl.opacity(0.55),
                amber.opacity(0.12),
              ]), startPoint: .zero, endPoint: CGPoint(x: 900, y: 0)), lineWidth: i == 20 ? 3 : 0.65
          )
        }
      }.shadow(color: pearl, radius: 9)
      Text(p.speed).font(.system(size: 175, weight: .semibold, design: .rounded)).monospacedDigit()
        .speedAvailability(p, width: 96, height: 8, tint: pearl).position(x: 449, y: 189)
      label(p.unit, 25, pearl).position(x: 450, y: 286)
      HStack(spacing: 25) {
        ForEach(["P", "R", "N", "D"], id: \.self) { g in
          label(g, 30, g == p.sample.gear ? pearl : .gray).shadow(
            color: g == p.sample.gear ? pearl : .clear, radius: 7)
        }
      }.position(x: 450, y: 347)
    }
  }
}

// Local coordinates follow the 521 × 588 reference, normalized to a 400 pt face.
private struct RainbowTrack: View {
  let distance, yaw, pitch: Double
  var body: some View {
    Canvas { context, _ in
      let x = 177.5
      let c = cos(yaw), s = sin(yaw)
      let depth = hypot(s, pitch * c)
      let dx = -s / depth, dy = pitch * c / depth
      let reach = 400 * abs(s)
      func point(_ across: Double, _ along: Double) -> CGPoint {
        CGPoint(x: x + across * c + along * dx, y: 240 + across * pitch * s + along * dy)
      }
      func strip(_ left: Double, _ right: Double, _ nearRight: Double, _ nearLeft: Double) -> Path {
        var path = Path()
        let spread = abs(c) * 96 / (376 + 2 * reach)
        let far = -228 - reach, near = 148 + reach
        func corner(_ a: Double, _ b: Double, _ t: Double) -> CGPoint {
          let width = max(12, 28 + 228 * 96.0 / 376 + t * spread)
          let f = min(1, max(0, (t + 228) / 376))
          return point(width * (a / 28 * (1 - f) + b / 124 * f), t)
        }
        path.move(to: corner(left, nearLeft, far))
        path.addLine(to: corner(right, nearRight, far))
        path.addLine(to: corner(right, nearRight, near))
        path.addLine(to: corner(left, nearLeft, near))
        path.closeSubpath()
        return path
      }
      let road = strip(-28, 28, 124, -124)
      let colors: [Color] = [.cyan, .green, .yellow, .red, Color(red:1,green:0,blue:0.51),Color(red:0.91,green:0,blue:1)]
      // Repeat a closed spectrum along the road, leaving the lane edges fixed.
      let phase = (distance * 0.19).truncatingRemainder(dividingBy: 1)
      let palette = colors + [.blue, .cyan]
      let spectrum = Gradient(colors:palette + palette.dropFirst() + palette.dropFirst() + palette.dropFirst())
      let start = -228 + (phase - 2) * 376
      let paint = GraphicsContext.Shading.linearGradient(spectrum, startPoint:point(0, start), endPoint:point(0, start + 1504))
      context.drawLayer { glow in
        glow.addFilter(.blur(radius:18)); glow.opacity = 0.82
        glow.fill(road,with:paint)
      }
      context.fill(road,with:paint)

      for side in [-1.0,1.0] {
        let edge = strip(side * 28, side * 30, side * 131, side * 119)
        context.fill(edge,with:.linearGradient(Gradient(colors:[.cyan,Color(red:0.1,green:0.45,blue:1),.blue]),startPoint:point(0, -240),endPoint:point(0, 148)))
        var reflection = context
        reflection.opacity = 0.25
        reflection.translateBy(x:side*17*dy,y:-side*17*dx)
        reflection.addFilter(.blur(radius:2))
        reflection.fill(edge,with:paint)
      }
    }.mask(LinearGradient(colors: [.clear, .black, .black, .black, .black, .black, .clear], startPoint: .leading, endPoint: .trailing))
    .mask(LinearGradient(stops:[.init(color:.clear,location:0),.init(color:.black,location:0.15),.init(color:.black,location:0.89),.init(color:.clear,location:0.98)],startPoint:.top,endPoint:.bottom))
    .accessibilityHidden(true)
  }
}

struct FlowLane: View {
  let speed: Double
  var yaw = 0.0
  var pitch = 0.35
  @State private var origin = ProcessInfo.processInfo.systemUptime
  @State private var offset = 0.0
  private func rate(_ mph: Double) -> Double { min(3.5, mph / 24) }
  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0/20, paused: speed <= 0)) { _ in
      RainbowTrack(distance: offset + max(0, ProcessInfo.processInfo.systemUptime - origin) * rate(speed), yaw: yaw, pitch: pitch)
    }.onChange(of: speed) { old, _ in
      let now = ProcessInfo.processInfo.systemUptime
      offset += max(0, now - origin) * rate(old)
      origin = now
    }
  }
}
