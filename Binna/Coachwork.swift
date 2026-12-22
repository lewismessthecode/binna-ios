import SwiftUI

struct Instrument: View {
  let p: Panel
  var power = false
  var clock = false
  var size = 340.0
  let ink = Color(red: 0.97, green: 0.88, blue: 0.78)
  let needle = Color(red: 1, green: 0.22, blue: 0.32)
  var value: Double? {
    power ? p.sample.power.map { Double($0) } : p.sample.mph.map { _ in p.velocity }
  }
  var lower: Double { power ? -80 : 0 }
  var upper: Double { power ? 240 : p.metric ? 240 : 160 }
  var body: some View {
    ZStack {
      Image("Bronze").resizable().frame(width: 340, height: 340)
      Circle().fill(RadialGradient(
        colors: [Color(red: 0.19, green: 0.047, blue: 0.065), .black],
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
      }
      if clock {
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
      Instrument(p: p, power: true, size: 206).position(x: 182, y: 232)
      Instrument(p: p, clock: true, size: 206).position(x: 718, y: 232)
      Instrument(p: p, size: 341).shadow(radius: 12).position(x: 450, y: 181)
      label(p.sample.gear, 34, pearl).position(x: 450, y: 373)
    }
  }
}

enum GarageCar: String, CaseIterable {
  case sedan = "Model3", pickup = "CyberTruck", turbo = "Classic930"
  case countach = "Countach", trueno = "Trueno"
  case stratos = "Stratos", neon = "Neon"
  case f40 = "F40", m3 = "M3", formula = "F1"

  var name: String {
    switch self {
    case .sedan: "Tesla Model 3"
    case .pickup: "Cybertruck"
    case .turbo: "911 Turbo (930)"
    case .trueno: "Toyota AE86 Trueno"
    case .countach: "Countach LP500S"
    case .f40: "Ferrari F40"
    case .m3: "BMW M3 (E30)"
    case .formula: "Grand Prix · F1 2026"
    case .stratos: "Lancia Stratos HF · Rally"
    case .neon: "Cyberpunk · Low Poly"
    }
  }

  func advanced(by offset: Int) -> Self {
    let cars = Self.allCases
    let index = cars.firstIndex(of: self) ?? 0
    return cars[((index + offset) % cars.count + cars.count) % cars.count]
  }

  var sceneName: String {
    switch self {
    case .sedan: "RoadModel3"
    case .pickup: "RoadTruck"
    case .trueno: "RoadTrueno"
    case .countach: "RoadCountach"
    case .turbo: "Road930"
    case .f40, .m3, .formula: "Road" + rawValue
    case .stratos: "RoadStratos"
    case .neon: "RoadNeon"
    }
  }
}
struct Lane: View {
  @AppStorage("garageCar") private var model = GarageCar.sedan
  let p: Panel
  var body: some View {
    ZStack {
      SlipstreamOrbit(panel: p, car: p.garageCar ?? model).position(x: 623, y: 200)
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
