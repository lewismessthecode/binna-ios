import Foundation

/// Direction is locked for the gesture. A different direction at release must
/// not change the action, and a short or diagonal release doesn't page away.
enum DashboardSwipe {
  enum Intent: Equatable { case dashboard, vertical, orbit }

  static func intent(for translation: CGSize, canGrabCar: Bool) -> Intent? {
    let x = abs(translation.width), y = abs(translation.height)
    if canGrabCar && max(x, y) < 18 { return nil }
    if y > x * (canGrabCar ? 0.92 : 1.2) { return .vertical }
    if x > y * 1.2 { return canGrabCar ? .orbit : .dashboard }
    return nil
  }

  static func commitsDashboard(_ translation: CGSize) -> Bool {
    let x = abs(translation.width), y = abs(translation.height)
    return x >= 48 && x > y * 1.4
  }

  static func commitsVertical(_ translation: CGSize) -> Bool {
    let x = abs(translation.width), y = abs(translation.height)
    return y >= 36 && y > x * 1.35
  }
}
