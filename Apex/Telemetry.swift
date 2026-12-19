import CoreLocation
import SwiftUI
import TeslaBLE

enum Source: String, CaseIterable {
  case demo = "Demo"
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
    guard now >= time, now - time < 2 else { return Sample() }
    var result = self
    result.mph = mph.flatMap { $0.isFinite && $0 >= 0 && $0 < 400 ? $0 : nil }
    return result
  }
  static func demo(_ t: Double) -> Sample {
    Sample(
      mph: 52 + 11 * sin(t / 5) + 4 * sin(t / 2), gear: "D", power: Int(22 + 34 * cos(t / 5)),
      bend: sin(t / 6 + 0.6))
  }
}
@MainActor @Observable final class Telemetry: NSObject, @preconcurrency CLLocationManagerDelegate {
  private let gps = CLLocationManager()
  private var work: Task<Void, Never>?
  private var previous: CLLocation?
  var sample = Sample()
  var source = Source.demo
  var status = ""
  var vin = UserDefaults.standard.string(forKey: "vehicle") ?? ""
  private var teslaPaused: Bool { UserDefaults.standard.bool(forKey: "teslaPaused") }
  private(set) var pairing = false
  var canDisconnect: Bool {
    ["Connecting…", "Waiting for vehicle data", "Connected", "Reconnecting…"].contains(status) && !pairing
  }

  func choose(_ input: Source) {
    if input == .tesla && teslaPaused {
      stop()
      source = input
      UserDefaults.standard.set(input.rawValue, forKey: "input")
      status = "Disconnected"
    } else {
      select(input)
    }
  }

  func pauseTesla() {
    stop()
    UserDefaults.standard.set(true, forKey: "teslaPaused")
    status = "Disconnected"
  }

  var valid: Bool { vin.range(of: "^[A-HJ-NPR-Z0-9]{17}$", options: .regularExpression) != nil }
  override init() {
    super.init()
    gps.delegate = self
    gps.activityType = .automotiveNavigation
    gps.desiredAccuracy = kCLLocationAccuracyBestForNavigation
    source = Source(rawValue: UserDefaults.standard.string(forKey: "input") ?? "") ?? .demo
  }
  func stop() {
    gps.stopUpdatingLocation()
    previous = nil
    work?.cancel()
    work = nil
    sample = Sample()
    status = ""
    pairing = false
  }
  func select(_ input: Source, enroll: Bool = false) {
    stop()
    source = input
    UserDefaults.standard.set(input.rawValue, forKey: "input")
    if input == .gps {
      status = "Waiting for GPS"
      if gps.authorizationStatus == .notDetermined { gps.requestWhenInUseAuthorization() }
      locationManagerDidChangeAuthorization(gps)
    }
    guard input == .tesla else { return }
    guard valid else {
      status = "Enter a valid VIN"
      return
    }
    UserDefaults.standard.removeObject(forKey: "teslaPaused")
    pairing = enroll
    let vehicle = vin
    UserDefaults.standard.set(vehicle, forKey: "vehicle")
    status = "Connecting…"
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
            status = "Confirm in car with key card, then tap Connect"
            try await Task.sleep(for: .seconds(45))
            try Task.checkCancellation()
            status = "Pairing window ended. If approved, tap Connect with existing key."
            return
          }
          guard try store.loadPrivateKey(forVIN: vehicle) != nil else {
            status = "Pair this phone first"
            return
          }
          try await car.connect()
          try Task.checkCancellation()
          status = "Waiting for vehicle data"
          var unknownGearStops = 0
          while !Task.isCancelled {
            let sent = ProcessInfo.processInfo.systemUptime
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
            sample = Sample(
              mph: state.speedMph.flatMap { $0 >= 0 && $0.isFinite ? $0 : nil }, gear: gear,
              power: state.powerKW, time: sent)
            delay = 2
            status = "Connected"
            // Some cars report speed without gear. Back off only after three
            // confirmed zero readings; missing speed never counts as a stop.
            unknownGearStops = gear == "–" && sample.mph == 0 ? min(3, unknownGearStops + 1) : 0
            let idle = (gear == "P" && sample.mph == 0) || unknownGearStops == 3
            try await Task.sleep(for: .milliseconds(idle ? 1_000 : 250))
          }
        } catch {
          if !Task.isCancelled {
            sample = Sample()
            if enroll { status = "Pairing failed · Check Bluetooth"; return }
            await car.disconnect()
            guard !Task.isCancelled else { return }
            status = "Reconnecting…"
            try? await Task.sleep(for: .seconds(delay))
            delay = min(30,delay*2)
          }
        }
      }
    }
  }
  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    guard source == .gps else { return }
    switch manager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse: manager.startUpdatingLocation()
    case .restricted, .denied:
      status = "Enable location in Settings"
      sample = Sample()
    default: break
    }
  }
  func locationManager(_ manager: CLLocationManager, didUpdateLocations fixes: [CLLocation]) {
    guard source == .gps, let fix = fixes.last else { return }
    let age = -fix.timestamp.timeIntervalSinceNow
    guard age >= -0.5, age < 2, fix.horizontalAccuracy >= 0, fix.horizontalAccuracy < 40,
      fix.speed >= 0, fix.speed < 175, fix.speedAccuracy >= 0, fix.speedAccuracy < 4
    else {
      sample = Sample()
      status = "Weak GPS"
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
    status = "GPS active"
    sample = Sample(
      mph: fix.speed * 2.23693629, bend: turn,
      time: ProcessInfo.processInfo.systemUptime - max(0, age))
  }
  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    if source == .gps {
      sample = Sample()
      status = "GPS unavailable"
    }
  }
}
