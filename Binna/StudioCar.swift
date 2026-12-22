import SwiftUI

struct StudioCar: View {
  @State private var frameIndex = 62
  @GestureState private var drag = 0

  private let fade: [Color] = [.clear] + Array(repeating: .white, count: 11) + [.clear]

  private func wrapped(_ index: Int) -> Int { (index % 72 + 72) % 72 }

  var body: some View {
    Image("Studio\(wrapped(frameIndex + drag))")
      .resizable().scaledToFit().frame(width: 430, height: 269)
      .mask(LinearGradient(colors: fade, startPoint: .top, endPoint: .bottom))
      .mask(LinearGradient(colors: fade, startPoint: .leading, endPoint: .trailing))
      .contentShape(Rectangle())
      .gesture(DragGesture(minimumDistance: 4)
        .updating($drag) { value, offset, _ in offset = Int((value.translation.width / 7).rounded()) }
        .onEnded { frameIndex = wrapped(frameIndex + Int(($0.translation.width / 7).rounded())) })
      .accessibilityLabel("Rotate vehicle")
      .accessibilityValue(Text("\(frameIndex * 5)°"))
      .accessibilityAdjustableAction { direction in
        switch direction {
        case .increment: frameIndex = wrapped(frameIndex + 3)
        case .decrement: frameIndex = wrapped(frameIndex - 3)
        @unknown default: break
        }
      }
  }
}
