import Foundation

enum Source: String, CaseIterable {
  case gps = "GPS"
  case tesla = "Tesla"
}
struct Sample {
  var mph: Double?
  var gear = "–"
  var power: Int?
  var bend = 0.0
  var time = ProcessInfo.processInfo.systemUptime
  func fresh(_ now: Double) -> Sample {
    guard now >= time, now - time < 2 else { return Sample(time: now) }
    guard let mph, mph.isFinite, mph >= 0, mph < 400 else {
      return Sample(gear: gear, time: time)
    }
    return self
  }
  static func demo(_ t: Double) -> Sample {
    Sample(
      mph: 52 + 11 * sin(t / 5) + 4 * sin(t / 2), gear: "D", power: Int(22 + 34 * cos(t / 5)),
      bend: sin(t / 6 + 0.6))
  }
}

/// Live history and the motion latch survive missing samples. Only real data
/// can clear a known-motion lock; Demo never feeds back into this state.
struct DriveSession {
  enum Screen: Equatable { case waiting, demo, live, interrupted }
  private var latest = Sample()
  private var hasLiveContext = false
  private var demoStart: Double?
  private var stoppedSince: Double?
  private var requiresPark = false
  private(set) var motionLocked = false

  func screen(at now: Double) -> Screen {
    if latest.fresh(now).mph != nil { return .live }
    if hasLiveContext { return .interrupted }
    return demoStart == nil ? .waiting : .demo
  }

  func reading(at now: Double) -> Sample {
    if let demoStart { return .demo(max(0, now - demoStart)) }
    let current = latest.fresh(now)
    return current.mph == nil ? Sample(time: now) : current
  }

  @discardableResult mutating func beginDemo(at now: Double) -> Bool {
    guard screen(at: now) == .waiting, !motionLocked else { return false }
    demoStart = now
    return true
  }

  mutating func endDemo() { demoStart = nil }

  @discardableResult mutating func receive(_ sample: Sample, at now: Double) -> Bool {
    let fresh = sample.fresh(now)
    if latest.fresh(now).mph == nil || sample.time <= latest.time { stoppedSince = nil }
    latest = fresh
    let engaged = ["D", "R", "N"].contains(fresh.gear)
    if engaged { requiresPark = true }
    if engaged || (fresh.mph.map { $0 > 0 } == true) {
      motionLocked = true
      hasLiveContext = true
      endDemo()
    }
    guard let speed = fresh.mph else { stoppedSince = nil; return false }
    hasLiveContext = true
    endDemo()
    if speed == 0, !engaged, (!requiresPark || fresh.gear == "P") {
      let since = stoppedSince ?? sample.time
      stoppedSince = since
      if sample.time - since >= 2 {
        motionLocked = false
        requiresPark = false
      }
    } else {
      stoppedSince = nil
    }
    return true
  }

  /// On backgrounding or an explicit source/connection change, discard the
  /// reading. A trip with known motion retains its lock and interruption UI.
  mutating func suspend() {
    endDemo()
    latest = Sample()
    stoppedSince = nil
    if !motionLocked { hasLiveContext = false }
  }
}
