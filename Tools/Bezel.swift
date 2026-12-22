import AppKit
// swift Tools/Bezel.swift from repository root. Orthographic turned metal with two strip lights.
import Foundation

let n = 1200
for warm in [false, true] {
  var px = [UInt8](repeating: 0, count: n * n * 4)
  for y in 0..<n {
    for x in 0..<n {
      let u = (Double(x) + 0.5) / 600 - 1
      let v = (Double(y) + 0.5) / 600 - 1
      let r = hypot(u, v)
      if r > 1 { continue }
      let phi = atan2(v, u)
      let grain = sin(r * 1200) * 0.02 + sin(r * 1900) * 0.015
      let haze = max(0, 0.52 - v - u * 0.3)
      let i = (y * n + x) * 4
      var k = 0.026 + 0.045 * (1 - r) + 0.055 * haze + 0.004 * sin(2200 * r)
      if r > 0.82 { k *= max(0.18, 1 - (r - 0.82) * 7) }
      if r > 0.894 { k = 0.02 + 0.077 * max(0, sin(phi)) * pow((r - 0.894) / 0.048, 2) }
      if r > 0.942 {
        let t = (r - 0.942) / 0.058
        let slope = asin(max(-1, min(1, 2 * t - 1)))
        let l = cos(2 * phi + 0.95 + slope * 0.92)
        k = 0.17 + 0.21 * l + 0.55 * pow(abs(l), 10) + grain + 0.2 * cos(slope)
        if t < 0.14 || t > 0.87 { k *= 0.22 }
        if t < 0.035 || abs(t - 0.84) < 0.02 { k += 0.35 }
      }
      let tint = warm ? 0.69 : 0.98
      for (j, c) in [k, k * (warm ? 0.84 : 0.99), k * tint].enumerated() {
        px[i + j] = UInt8(min(255, max(0, 255 * c)))
      }
      px[i + 3] = 255
    }
  }
  let img = CGImage(
    width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
    provider: CGDataProvider(data: Data(px) as CFData)!, decode: nil, shouldInterpolate: true,
    intent: .defaultIntent)!
  let file = warm ? "Bronze" : "Steel"
  try NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(
    to: URL(fileURLWithPath: "Binna/Assets.xcassets/" + file + ".imageset/" + file + ".png"))
}
