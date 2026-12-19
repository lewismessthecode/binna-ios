import CoreLocation
import SwiftUI
import TeslaBLE

@MainActor @Observable final class Telemetry: NSObject, @preconcurrency CLLocationManagerDelegate {
  private let gps = CLLocationManager()
  private var work: Task<Void, Never>?
  private var previous: CLLocation?
  enum Status: String {
    case disconnected = "Disconnected"
    case needsVIN = "Enter a valid VIN"
    case connecting = "Connecting…"
    case waitingForData = "Waiting for vehicle data"
    case connected = "Connected"
    case retrying = "Reconnecting…"
    case needsKey = "Pair this phone first"
    case confirmKey = "Confirm in car with key card, then tap Connect"
    case pairingEnded = "Pairing window ended. If approved, tap Connect with existing key."
    case pairingFailed = "Pairing failed · Check Bluetooth"
    case waitingForGPS = "Waiting for GPS"
    case gpsPermission = "Enable location in Settings"
    case weakGPS = "Weak GPS"
    case gpsActive = "GPS active"
    case gpsUnavailable = "GPS unavailable"
  }

  private(set) var session = DriveSession()
  private(set) var source = Source.tesla
  private(set) var status: Status?
  private var gpsStarted: Date?
  private var lastFixTime: Date?

  func beginDemo() -> Bool {
    guard !pairing else { return false }
    return session.beginDemo(at: ProcessInfo.processInfo.systemUptime)
  }

  func endDemo() { session.endDemo() }
  private(set) var vin = UserDefaults.standard.string(forKey: "vehicle") ?? ""
  private var teslaPaused: Bool { UserDefaults.standard.bool(forKey: "teslaPaused") }
  private(set) var pairing = false
  var canDisconnect: Bool {
    guard let status, !pairing else { return false }
    return [.connecting, .waitingForData, .connected, .retrying].contains(status)
  }

  func choose(_ input: Source) {
    guard !session.motionLocked, input != source else { return }
    source = input
    UserDefaults.standard.set(input.rawValue, forKey: "input")
    start()
  }

  func pauseTesla() {
    guard source == .tesla, !session.motionLocked else { return }
    stop()
    UserDefaults.standard.set(true, forKey: "teslaPaused")
    status = .disconnected
  }

  func updateVIN(_ value: String) {
    guard !session.motionLocked else { return }
    pauseTesla()
    vin = value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
  }

  func connectTesla(enroll: Bool = false) {
    guard source == .tesla, valid, !session.motionLocked else { return }
    UserDefaults.standard.removeObject(forKey: "teslaPaused")
    start(enroll: enroll)
  }

  var valid: Bool { vin.range(of: "^[A-HJ-NPR-Z0-9]{17}$", options: .regularExpression) != nil }
  override init() {
    super.init()
    gps.delegate = self
    gps.activityType = .automotiveNavigation
    gps.desiredAccuracy = kCLLocationAccuracyBestForNavigation
    source = Source(rawValue: UserDefaults.standard.string(forKey: "input") ?? "") ?? .tesla
  }
  func stop() {
    gpsStarted = nil
    lastFixTime = nil
    gps.stopUpdatingLocation()
    previous = nil
    work?.cancel()
    work = nil
    session.suspend()
    status = nil
    pairing = false
  }
  func resume() { if status == nil { start() } }

  private func start(enroll: Bool = false) {
    stop()
    if source == .gps {
      gpsStarted = Date()
      status = .waitingForGPS
      if gps.authorizationStatus == .notDetermined { gps.requestWhenInUseAuthorization() }
      locationManagerDidChangeAuthorization(gps)
      return
    }
    guard !teslaPaused else { status = .disconnected; return }
    guard valid else {
      status = .needsVIN
      return
    }
    pairing = enroll
    let vehicle = vin
    UserDefaults.standard.set(vehicle, forKey: "vehicle")
    status = .connecting
    work = Task {
      defer { if !Task.isCancelled { pairing = false } }
      let store = KeychainTeslaKeyStore(service: "studio.lewisliu.Apex.vehicle")
      var delay = 2
      while !Task.isCancelled {
        let car = TeslaVehicleClient(vin: vehicle, keyStore: store)
        defer { Task { await car.disconnect() } }
        do {
          if enroll {
            let existing = try store.loadPrivateKey(forVIN: vehicle)
            let key = existing ?? KeyPairFactory.generateKeyPair()
            if existing == nil { try store.savePrivateKey(key, forVIN: vehicle) }
            try await car.connect(mode: .pairing)
            try Task.checkCancellation()
            try await car.send(
              .security(
                .addKey(
                  publicKey: KeyPairFactory.publicKeyBytes(of: key), role: .driver,
                  formFactor: .iosDevice)))
            try Task.checkCancellation()
            status = .confirmKey
            try await Task.sleep(for: .seconds(45))
            try Task.checkCancellation()
            status = .pairingEnded
            return
          }
          guard try store.loadPrivateKey(forVIN: vehicle) != nil else {
            status = .needsKey
            return
          }
          try await car.connect()
          try Task.checkCancellation()
          status = .waitingForData
          var unknownGearStops = 0
          while !Task.isCancelled {
            let sent = ProcessInfo.processInfo.systemUptime
            let requestedAt = ProcessInfo.processInfo.systemUptime
            let state = try await car.fetchDrive()
            try Task.checkCancellation()
            let gear: String =
              switch state.shiftState {
              case .drive: "D"
              case .park: "P"
              case .reverse: "R"
              case .neutral: "N"
              case nil: "–"
              }
            let now = ProcessInfo.processInfo.systemUptime
            let sample = Sample(mph: state.speedMph, gear: gear, power: state.powerKW,
                                time: requestedAt)
            let validSpeed = session.receive(sample, at: now)
            if validSpeed { delay = 2 }
            status = validSpeed ? .connected : .waitingForData
            // Back off only after verified zero. An absent or expired speed
            // can't count toward the idle threshold.
            let stopped = validSpeed && sample.mph == 0
            unknownGearStops = gear == "–" && stopped ? min(3, unknownGearStops + 1) : 0
            let idle = (gear == "P" && stopped) || unknownGearStops == 3
            try await Task.sleep(for: .milliseconds(idle ? 1_000 : 250))
          }
        } catch {
          if !Task.isCancelled {
            invalidateReading()
            if enroll { status = .pairingFailed; return }
            await car.disconnect()
            guard !Task.isCancelled else { return }
            status = .retrying
            try? await Task.sleep(for: .seconds(delay))
            delay = min(30, delay * 2)
          }
        }
      }
    }
  }
  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    guard gpsStarted != nil else { return }
    switch manager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse: manager.startUpdatingLocation()
    case .restricted, .denied:
      status = .gpsPermission
      invalidateReading()
    default: break
    }
  }
  func locationManager(_ manager: CLLocationManager, didUpdateLocations fixes: [CLLocation]) {
    guard let gpsStarted, let fix = fixes.last, fix.timestamp >= gpsStarted,
      lastFixTime.map({ fix.timestamp > $0 }) ?? true else { return }
    lastFixTime = fix.timestamp
    let age = -fix.timestamp.timeIntervalSinceNow
    guard age >= -0.5, age < 2, fix.horizontalAccuracy >= 0, fix.horizontalAccuracy < 40,
      fix.speed >= 0, fix.speed < 175, fix.speedAccuracy >= 0, fix.speedAccuracy < 4
    else {
      invalidateReading()
      status = .weakGPS
      return
    }
    var turn = 0.0
    if let last = previous, fix.speed > 3, fix.course >= 0, last.course >= 0,
      fix.timestamp > last.timestamp, fix.timestamp.timeIntervalSince(last.timestamp) < 2
    {
      turn = max(
        -1,
        min(1, ((fix.course - last.course + 540).truncatingRemainder(dividingBy: 360) - 180) / 16))
    }
    previous = fix
    status = .gpsActive
    let now = ProcessInfo.processInfo.systemUptime
    session.receive(Sample(mph: fix.speed * 2.23693629, bend: turn,
                           time: now - max(0, age)), at: now)
  }
  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    if gpsStarted != nil {
      invalidateReading()
      status = .gpsUnavailable
    }
  }
  private func invalidateReading() {
    previous = nil
    let now = ProcessInfo.processInfo.systemUptime
    session.receive(Sample(time: now), at: now)
  }
}
