import Foundation

// swiftc Binna/DashboardSwipe.swift Tests/DashboardSwipeChecks.swift -o /tmp/binna-swipe-check && /tmp/binna-swipe-check
@main struct DashboardSwipeChecks {
  static func main() {
    func drag(_ x: Double, _ y: Double) -> CGSize { CGSize(width: x, height: y) }
    precondition(DashboardSwipe.intent(for: drag(14, 3), canGrabCar: true) == nil)
    precondition(DashboardSwipe.intent(for: drag(28, 22), canGrabCar: true) == .orbit)
    precondition(DashboardSwipe.intent(for: drag(48, 12), canGrabCar: false) == .dashboard)
    precondition(DashboardSwipe.intent(for: drag(32, 29), canGrabCar: false) == nil)
    precondition(DashboardSwipe.intent(for: drag(15, -38), canGrabCar: true) == .vertical)
    precondition(!DashboardSwipe.commitsDashboard(drag(41, 5)))
    precondition(!DashboardSwipe.commitsDashboard(drag(-65, 53)))
    precondition(DashboardSwipe.commitsDashboard(drag(-80, 12)))
    precondition(!DashboardSwipe.commitsVertical(drag(2, 35)))
    precondition(!DashboardSwipe.commitsVertical(drag(47, 55)))
    precondition(DashboardSwipe.commitsVertical(drag(10, -60)))
    print("Dashboard swipe checks passed")
  }
}
