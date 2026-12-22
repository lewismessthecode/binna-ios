import Foundation

/// Run outside Xcode: swiftc Binna/DriveSession.swift Tests/DriveSessionChecks.swift -o /tmp/binna-session-check && /tmp/binna-session-check
@main struct DriveSessionChecks {
  static func main() {
    var session = DriveSession()
    func sample(_ mph: Double?, _ time: Double, gear: String = "–") {
      session.receive(Sample(mph: mph, gear: gear, power: 20, bend: 0.3, time: time), at: time)
    }
    precondition(session.screen(at: 0) == .waiting && session.reading(at: 0).mph == nil)
    precondition(session.beginDemo(at: 0))
    precondition(session.screen(at: 0) == .demo && session.reading(at: 0).mph != nil)
    sample(.nan, 0.5)
    precondition(session.screen(at: 0.5) == .demo)
    sample(0, 1, gear: "P")
    precondition(session.screen(at: 1) == .live && session.reading(at: 1).mph == 0)
    precondition(!session.motionLocked)
    sample(68.4, 2, gear: "D")
    precondition(session.motionLocked && session.reading(at: 2).mph == 68.4)
    precondition(session.screen(at: 3.99) == .live)
    precondition(session.screen(at: 4) == .interrupted)
    let missing = session.reading(at: 4)
    precondition(missing.mph == nil && missing.gear == "–" && missing.power == nil && missing.bend == 0)
    precondition(!session.beginDemo(at: 4) && session.motionLocked)
    session.suspend()
    precondition(session.screen(at: 5) == .interrupted && session.motionLocked)
    sample(0, 6, gear: "D")
    sample(0, 7)
    sample(0, 8)
    sample(0, 9)
    precondition(session.motionLocked) // A red light or missing gear cannot clear Drive.
    sample(0, 10, gear: "P")
    sample(nil, 11, gear: "P")
    sample(0, 12, gear: "P")
    sample(0, 13, gear: "P")
    precondition(session.motionLocked) // A dropout resets the stop interval.
    sample(0, 14, gear: "P")
    precondition(!session.motionLocked && session.screen(at: 14) == .live)
    sample(nil, 15)
    precondition(session.screen(at: 15) == .interrupted && !session.beginDemo(at: 15))
    session.suspend()
    precondition(session.screen(at: 16) == .waiting && session.beginDemo(at: 16))
    sample(nil, 17, gear: "R")
    precondition(session.screen(at: 17) == .interrupted && session.motionLocked)

    session = DriveSession()
    precondition(!session.receive(Sample(mph: 60, gear: "D", time: 20), at: 22))
    precondition(!session.receive(Sample(mph: 60, gear: "D", time: 23), at: 22))
    precondition(session.screen(at: 22) == .waiting && !session.motionLocked)
    sample(0.1, 23) // A rounded zero is still motion.
    sample(0, 24)
    sample(0, 25)
    precondition(session.motionLocked)
    sample(0, 26)
    precondition(!session.motionLocked)
    session.suspend()
    precondition(session.beginDemo(at: 27))
    session.suspend()
    precondition(session.screen(at: 28) == .waiting)
    print("Drive session checks passed")
  }
}
