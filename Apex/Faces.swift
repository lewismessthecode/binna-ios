import SwiftUI

let ice = Color(red: 0.61, green: 0.93, blue: 1)
let ember = Color(red: 1, green: 0.33, blue: 0.13)
let jade = Color(red: 0.48, green: 1, blue: 0.83)

struct Panel: View {
  let face: Face, sample: Sample, metric: Bool, distance: Double
  var speed: String {
    sample.mph.map { String(Int(($0 * (metric ? 1.609344 : 1)).rounded())) } ?? "–"
  }
  var unit: String { sample.mph == nil ? " " : (metric ? "km/h" : "mph") }
  var body: some View {
    ZStack {
      face.render(self)
    }.frame(width: 900, height: 400).clipped().accessibilityElement(children: .ignore)
      .accessibilityLabel(sample.mph == nil
        ? Text("\(face.rawValue), \(String(localized: "Speed unavailable"))")
        : Text("\(face.rawValue), \(speed) \(unit), \(sample.gear)"))
  }
  var velocity: Double { (sample.mph ?? 0) * (metric ? 1.609344 : 1) }
  var power: String { sample.power.map { "\($0)" } ?? "–" }
}
extension View {
  /// Keep the live readout's layout, but draw two separate marks instead of font glyphs.
  func speedAvailability(
    _ panel: Panel, width: CGFloat, height: CGFloat, tint: Color = .white,
    square: Bool = false
  ) -> some View {
    let available = panel.sample.mph != nil
    return opacity(available ? 1 : 0)
      .overlay {
        if !available {
          HStack(spacing: width * 0.21) {
            ForEach(0..<2) { _ in
              RoundedRectangle(cornerRadius: square ? 0 : 2)
                .fill(tint.opacity(0.62))
                .frame(width: width * 0.395, height: height)
            }
          }.fixedSize().accessibilityHidden(true)
        }
      }
  }
}
let amber = Color(red: 1, green: 0.43, blue: 0.1)
let pearl = Color(red: 1, green: 0.94, blue: 0.78)
func label(_ s: String, _ size: Double = 14, _ tint: Color = .white) -> some View {
  Text(s).font(.system(size: size, weight: .semibold, design: .rounded)).monospacedDigit()
    .foregroundStyle(tint)
}
func polygon(_ points: [Double]) -> Path {
  var p = Path()
  for i in stride(from: 0, to: points.count, by: 2) {
    let v = CGPoint(x: points[i], y: points[i + 1])
    if i == 0 { p.move(to: v) } else { p.addLine(to: v) }
  }
  p.closeSubpath()
  return p
}
struct Meridian: View {
  let panel: Panel
  var body: some View {
    ZStack {
      Text(panel.speed).font(.system(size: 300, weight: .heavy, design: .rounded))
        .fontWidth(.compressed).tracking(-7).monospacedDigit().foregroundStyle(standbyBlue)
        .lineLimit(1).minimumScaleFactor(0.45)
        .frame(width: 574, height: 350)
        .speedAvailability(panel, width: 128, height: 10, tint: standbyBlue).position(x: 327, y: 197)
      VStack(alignment: .leading, spacing: 4) {
        Text(panel.unit).foregroundStyle(standbyBlue)
        if panel.sample.gear != "–" { Text(panel.sample.gear) }
        Spacer()
        Image(systemName: "clock.fill").font(.system(size: 27)).foregroundStyle(standbyBlue)
        Text(Date(), format: .dateTime.hour().minute()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
      }.font(.system(size: 36, weight: .semibold)).frame(width: 188,height: 260,alignment: .leading).position(x: 721,y: 200)
    }
  }
}
struct Foundry: View {
  let panel: Panel
  private let steel = Color(white: 0.73)
  private let signal = Color(red: 1, green: 0.26, blue: 0.20)

  var body: some View {
    ZStack {
      RadialGradient(colors: [Color(white: 0.15), .black],
                     center: UnitPoint(x: 0.72, y: 0.50), startRadius: 25, endRadius: 350)
      Rectangle().fill(.white.opacity(0.20)).frame(width: 780, height: 1)
        .position(x: 450, y: 310).accessibilityHidden(true)
      FoundryNumerals(value: panel.speed).frame(width: 348, height: 155)
        .speedAvailability(panel, width: 100, height: 8, tint: steel, square: true)
        .position(x: 237, y: 164)
      Text(panel.unit).font(.system(size: 24, weight: .medium, design: .monospaced))
        .foregroundStyle(steel).position(x: 237, y: 259)
      VStack(spacing: 15) {
        ZStack(alignment: .bottom) {
          Ellipse().fill(.black.opacity(0.65)).frame(width: 228, height: 16)
            .blur(radius: 11).offset(x: 5, y: -4)
          Image("CyberTruck").resizable().scaledToFit()
            .frame(width: 330, height: 176).scaleEffect(0.94, anchor: .bottom)
        }.frame(width: 352, height: 176).accessibilityHidden(true)
        HStack(spacing: 2) {
          ForEach(["P", "R", "N", "D"], id: \.self) { gear in
            let active = gear == panel.sample.gear
            Text(gear).font(.system(size: 17, weight: .semibold, design: .monospaced))
              .foregroundStyle(active ? Color.black : steel).frame(width: 38, height: 29)
              .background(active ? Color.white : .clear, in: .rect(cornerRadius: 3))
          }
        }.padding(3).background(.white.opacity(0.07), in: .rect(cornerRadius: 5))
      }.position(x: 655, y: 180)
      powerRail.position(x: 450, y: 346)
    }
  }

  private var powerRail: some View {
    let power = panel.sample.power
    let extent = Double(power ?? 0)
    return VStack(spacing: 9) {
      Canvas { c, size in
        let center = size.width * 0.28
        c.fill(Path(CGRect(x: 0, y: 1, width: size.width, height: 2)), with: .color(.white.opacity(0.16)))
        c.fill(Path(CGRect(x: center - 0.5, y: 0, width: 1, height: 4)), with: .color(steel))
        let delta = extent < 0 ? -center * min(1, -extent / 80) : (size.width - center) * min(1, extent / 240)
        c.fill(Path(CGRect(x: center + min(delta, 0), y: 1, width: abs(delta), height: 2)),
               with: .color(delta < 0 ? steel : signal))
      }.frame(height: 4)
      HStack {
        Text("REGEN").foregroundStyle(steel)
        Spacer()
        Text("\(panel.power) kW").monospacedDigit()
        Spacer()
        Text("POWER").foregroundStyle(steel)
      }.font(.system(size: 15, weight: .medium, design: .monospaced))
    }.frame(width: 780)
  }
}

/// Apex's chamfered, tabular numerals. Continuous strokes keep counters open at gallery scale.
private struct FoundryNumerals: View {
  let value: String
  private static let glyphs: [Character: [[Double]]] = [
    "0": [[21,0,58,0,74,16,74,108,58,124,21,124,5,108,5,16,21,0]],
    "1": [[18,22,39,0,48,0,48,124], [22,124,73,124]],
    "2": [[5,21,5,14,19,0,60,0,74,14,74,43,5,111,5,124,74,124]],
    "3": [[5,15,20,0,59,0,74,15,74,46,58,62,30,62], [58,62,74,78,74,109,59,124,20,124,5,109]],
    "4": [[55,0,5,75,5,83,80,83], [63,42,63,124]],
    "5": [[74,0,5,0,5,55,56,55,74,73,74,109,59,124,20,124,5,109]],
    "6": [[73,13,60,0,23,0,5,18,5,107,22,124,59,124,74,109,74,76,58,60,5,60]],
    "7": [[5,0,74,0,74,10,27,124]],
    "8": [[20,0,59,0,74,15,74,47,59,62,20,62,5,47,5,15,20,0],
          [20,62,59,62,74,77,74,109,59,124,20,124,5,109,5,77,20,62]],
    "9": [[74,64,21,64,5,48,5,15,20,0,58,0,74,16,74,107,57,124,19,124,6,111]],
  ]
  var body: some View {
    Canvas { context, size in
      let gap = 104.0
      let count = max(1, value.count)
      let units = Double(count - 1) * gap + 92
      let scale = min(size.height / 142, size.width / units)
      let x = (size.width - units * scale) / 2 + 7 * scale
      let y = (size.height - 124 * scale) / 2
      for (index, char) in value.enumerated() {
        for stroke in Self.glyphs[char] ?? [[12,62,67,62]] {
          let origin = x + Double(index) * gap * scale
          let points = stride(from: 0, to: stroke.count, by: 2).map {
            CGPoint(x: origin + stroke[$0] * scale, y: y + stroke[$0 + 1] * scale)
          }
          var line = Path()
          if points.first == points.last && points.count > 2 { line.addLines(Array(points.dropLast())); line.closeSubpath() }
          else { line.addLines(points) }
          context.stroke(line, with: .color(.white), style: StrokeStyle(lineWidth: 15 * scale, lineCap: .square, lineJoin: .bevel))
        }
      }
    }.accessibilityHidden(true)
  }
}

let standbyBlue = Color(red: 0.48, green: 0.68, blue: 0.98)
struct Bento: View {
  @AppStorage("stackPage") private var page = 0
  let p: Panel
  let now = Date()
  var body: some View {
    HStack(spacing: 28) {
      VStack(spacing: 0) {
        Image(systemName:"speedometer").font(.system(size:36,weight:.semibold)).foregroundStyle(standbyBlue).accessibilityHidden(true)
        Text(p.speed).font(.system(size: 240, weight: .heavy, design: .rounded))
          .fontWidth(.compressed).monospacedDigit().tracking(-7).lineLimit(1).minimumScaleFactor(0.76)
          .frame(width: 396, height: 218)
          .speedAvailability(p, width: 116, height: 9, tint: standbyBlue)
        Text(p.unit).font(.system(size: 36, weight: .semibold)).foregroundStyle(standbyBlue)
      }
      ZStack {
        if page == 0 {
      Grid(horizontalSpacing: 12, verticalSpacing: 12) {
        GridRow {
          tile("clock.fill", .orange, now.formatted(.dateTime.hour().minute()), "Time")
          tile("calendar", .red, now.formatted(.dateTime.day()), now.formatted(.dateTime.weekday(.wide)), light: true)
        }
        GridRow {
          tile("car.fill", .blue, p.sample.gear, "Gear", light: true)
          tile("bolt.fill", .yellow, p.power, "kW")
        }
      }
        } else { Glance(p:p,solar:page == 1) }
      }.frame(width:308,height:308).id(page).transition(.opacity)
    }.offset(x: -6)
  }
  private func tile(_ symbol: String, _ tint: Color, _ value: String, _ title: String, light: Bool = false) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Image(systemName: symbol).font(.system(size: 24, weight: .semibold)).foregroundStyle(tint)
      Spacer(minLength: 1)
      Text(value).font(.system(size: 43, weight: .bold, design: .rounded)).monospacedDigit()
      Text(LocalizedStringKey(title)).font(.system(size: 19, weight: .medium)).opacity(0.76)
    }.lineLimit(1).minimumScaleFactor(0.54).padding(16)
      .frame(width: 148,height: 148,alignment: .leading)
      .foregroundStyle(light ? Color.black : Color.white)
      .background(Color(white: light ? 0.95 : 0.125), in: RoundedRectangle(cornerRadius: 32, style: .continuous))
  }
}

struct Glance: View {
  let p: Panel
  let solar: Bool
  var body: some View {
    let now = Date()
    let accent = solar ? Color.orange : Color(red:0.78,green:0.7,blue:1)
      if solar {
        ZStack {
          Circle().fill(Color(white:0.09))
          ForEach(0..<60,id:\.self) { i in
            Capsule().fill(.white.opacity(i%5 == 0 ? 1 : 0.35)).frame(width:i%5 == 0 ? 4 : 2,height:i%5 == 0 ? 15 : 6).offset(y:-131).rotationEffect(.degrees(Double(i)*6))
          }
          ForEach(1...12,id:\.self) { i in
            Text(String(i)).font(.system(size:27,weight:.semibold,design:.rounded)).rotationEffect(.degrees(Double(-i)*30)).offset(y:-100).rotationEffect(.degrees(Double(i)*30))
          }
          let minute = Double(Calendar.current.component(.minute,from:now))
          hand(62,9,Double(Calendar.current.component(.hour,from:now))*30+minute/2,.white)
          hand(110,6,minute*6,.white)
          hand(118,2,Double(Calendar.current.component(.second,from:now))*6,accent)
          Circle().fill(accent).frame(width:13,height:13)
        }.frame(width:292,height:292)
      } else {
        VStack(spacing:12) {
          VStack(alignment:.leading,spacing:2) {
            Text(now,format:.dateTime.weekday(.wide).month(.abbreviated).day()).font(.system(size:24,weight:.semibold)).foregroundStyle(accent)
            Text(now,format:.dateTime.hour().minute()).font(.system(size:62,weight:.semibold,design:.rounded)).minimumScaleFactor(0.6)
          }.lineLimit(1).frame(width:255,height:144,alignment:.leading).padding(.horizontal,23).background(Color.indigo.opacity(0.32),in:RoundedRectangle(cornerRadius:32))
          HStack {
            Image(systemName:"bolt.fill").foregroundStyle(accent)
            Spacer(); Text(p.power).monospacedDigit(); Text("kW").font(.title2)
          }.font(.system(size:46,weight:.semibold,design:.rounded)).frame(width:255,height:118).padding(.horizontal,23).background(Color(white:0.12),in:RoundedRectangle(cornerRadius:32))
        }
      }
  }
  func hand(_ length:Double,_ width:Double,_ angle:Double,_ color:Color)-> some View {
    Capsule().fill(color).frame(width:width,height:length).offset(y:-length/2).rotationEffect(.degrees(angle))
  }
}

struct Rally: View {
  let p: Panel
  enum Style { case sun, twin, race }
  let style: Style
  var body: some View {
    ZStack {
      switch style {
      case .sun:
        dial(false).frame(width:378,height:378)
        VStack { Image(systemName:"gearshift"); label(p.sample.gear,62) }.font(.title).position(x:167,y:200)
        VStack { label(p.power,45); label("kW",23,.yellow) }.position(x:733,y:200)
      case .twin:
        HStack(spacing:22) { dial(false);dial(true) }.frame(width:732,height:355)
      case .race:
        Canvas { c,_ in
          let limit = p.metric ? 240 : 160
          for i in 0...80 {
            let x = 94 + Double(i)*8.9
            let major = i%10 == 0
            let on = p.sample.mph != nil && Double(i*limit)/80 <= p.velocity
            let ink:Color = i >= 65 ? .red : .orange
            c.fill(Path(CGRect(x:x,y:83,width:6,height:major ? 41 : 29)),with:.color(on ? ink : ink.opacity(0.24)))
            if major { c.draw(Text(String(i*limit/80)).font(.system(size:21,weight:.bold,design:.rounded)).foregroundColor(.white),at:CGPoint(x:x+3,y:60)) }
          }
          var rail = Path(); rail.addLines([CGPoint(x:82,y:318),CGPoint(x:267,y:318),CGPoint(x:312,y:364),CGPoint(x:588,y:364),CGPoint(x:633,y:318),CGPoint(x:818,y:318)]); c.stroke(rail,with:.color(.orange),lineWidth:2)
        }
        label(p.speed,158).italic().speedAvailability(p, width: 92, height: 8, tint: .orange, square: true).position(x:450,y:225)
        label(p.unit,25,.orange).position(x:450,y:329)
        VStack { label("GEAR",19,.orange);label(p.sample.gear,68) }.position(x:175,y:228)
        VStack { label("kW",21,.orange);label(p.power,50) }.position(x:725,y:228)
      }
    }
  }
  func dial(_ power:Bool) -> some View {
    let gold = style == .sun
    let ink:Color = gold ? .black : .white
    let low = power ? -80 : 0, high = power ? 240 : (p.metric ? 240 : 160)
    let value:Double? = power ? p.sample.power.map { Double($0) } : p.sample.mph.map { _ in p.velocity }
    let steps = (high-low)/(power ? 40 : 20)
    return ZStack {
      Circle().fill(RadialGradient(colors:gold ? [.orange,.yellow] : [.black,Color(red:0.42,green:0.025,blue:0.04)],center:.center,startRadius:45,endRadius:166))
        .overlay(Circle().strokeBorder(LinearGradient(colors:[.white,.gray,.black,.gray],startPoint:.top,endPoint:.bottom),lineWidth:7))
      Canvas { c,size in
        let r = size.width/2
        func point(_ fraction:Double,_ radius:Double)->CGPoint {
          let a = (135+270*fraction)*Double.pi/180
          return CGPoint(x:r+r*radius*cos(a),y:r+r*radius*sin(a))
        }
        for i in 0...steps*5 {
          let t = Double(i)/Double(steps*5), big = i%5 == 0
          var line = Path();line.move(to:point(t,0.93));line.addLine(to:point(t,big ? 0.82 : 0.89))
          c.stroke(line,with:.color(ink),lineWidth:big ? 3 : 1)
          if big { c.draw(Text(String(low+i*(high-low)/(steps*5))).font(.system(size:20,weight:.bold,design:.rounded)).foregroundColor(ink),at:point(t,0.72)) }
        }
        if let value {
          let t = min(1,max(0,(value-Double(low))/Double(high-low)))
          var needle = Path();needle.move(to:point(t,0.82));needle.addLine(to:point(t,0.95));c.stroke(needle,with:.color(gold ? .red : .orange),style:StrokeStyle(lineWidth:6,lineCap:.round))
        }
      }
      Circle().fill(.black).padding(85)
      VStack(spacing: 0) {
        if power {
          label(p.power, 58).lineLimit(1).minimumScaleFactor(0.68)
        } else {
          label(p.speed, 79).lineLimit(1).minimumScaleFactor(0.68)
            .speedAvailability(p, width: 54, height: 5, tint: gold ? .yellow : .white)
        }
        label(power ? "kW" : p.unit, 22, .white.opacity(0.8))
      }.frame(width: 164)
      label(power ? p.sample.gear : Date().formatted(.dateTime.hour().minute()),19,ink).offset(y:130)
    }.aspectRatio(1,contentMode:.fit)
  }
}
