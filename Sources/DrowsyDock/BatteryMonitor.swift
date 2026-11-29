import DockOverlayKit
import DrowsyDockCore
import Observation

@MainActor
protocol PowerSource {
  var isLowPowerModeOn: Bool { get }

  func readBattery() -> BatteryReading?

  func subscribe(
    onChange: @escaping @MainActor @Sendable () -> Void
  ) throws -> PowerSourceSubscription
}

/// Power changes reach `onChange` until the subscription is released.
typealias PowerSourceSubscription = AnyObject

@MainActor
@Observable
final class BatteryMonitor {
  private static let logger = MirroredLogger(
    subsystem: LogSubsystem.app,
    category: "battery"
  )

  private(set) var session: BatterySession
  private(set) var isLowPowerModeOn: Bool

  // The phase is `nil` when the battery shown is gone.
  @ObservationIgnored var onPhaseChange: ((DrowsinessTracker.Phase?, _ isResync: Bool) -> Void)?

  @ObservationIgnored private let source: any PowerSource
  @ObservationIgnored private let clock: any Clock<Duration>
  @ObservationIgnored private var powerChanges: PowerSourceSubscription?
  @ObservationIgnored private var wakingTask: Task<Void, Never>?

  var statusText: String {
    StatusLine.text(for: session.tracker, isLowPowerModeOn: isLowPowerModeOn)
  }

  init(
    source: any PowerSource = IOKitPowerSource(),
    clock: any Clock<Duration> = ContinuousClock(),
    thresholds: Thresholds = .default
  ) {
    self.source = source
    self.clock = clock
    session = BatterySession(realReading: source.readBattery(), thresholds: thresholds)
    isLowPowerModeOn = source.isLowPowerModeOn
    Self.logger.notice("Started: \(logLine)")

    do {
      powerChanges = try source.subscribe { [weak self] in
        self?.powerSourceDidChange()
      }
    } catch {
      Self.logger.error(
        "No power source notifications, so the status will not update: \(error)"
      )
    }
  }

  func simulate(_ simulation: BatterySimulation) {
    changeStatus { session.simulate(simulation) }
  }

  func setThresholds(_ thresholds: Thresholds) {
    changeStatus { session.setThresholds(thresholds) }
  }

  func resync() {
    Self.logger.notice("The Mac woke from sleep")
    let reading = source.readBattery()
    changeStatus(isResync: true) {
      isLowPowerModeOn = source.isLowPowerModeOn
      session.resync(reading)
    }
  }

  private func powerSourceDidChange() {
    Self.logger.debug("Power source notification")
    let reading = source.readBattery()
    changeStatus {
      isLowPowerModeOn = source.isLowPowerModeOn
      session.receive(reading)
    }
  }

  private func changeStatus(isResync: Bool = false, _ change: () -> Void) {
    let previousPhase = session.tracker?.phase
    let previousLogLine = logLine
    change()
    scheduleEndOfWakingIfEntered(from: previousPhase)
    logStatusIfChanged(from: previousLogLine)
    if session.tracker?.phase != previousPhase {
      onPhaseChange?(session.tracker?.phase, isResync)
    }
  }

  private func scheduleEndOfWakingIfEntered(from previousPhase: DrowsinessTracker.Phase?) {
    guard session.tracker?.phase == .waking, previousPhase != .waking else { return }
    wakingTask?.cancel()
    wakingTask = Task { [weak self, clock] in
      guard (try? await clock.sleep(for: DrowsinessTracker.wakingDuration)) != nil, let self else {
        return
      }
      changeStatus { session.finishWaking() }
    }
  }

  private func logStatusIfChanged(from previousLogLine: String) {
    guard logLine != previousLogLine else { return }
    Self.logger.notice("Changed: \(logLine)")
  }

  private var logLine: String {
    let source = session.simulation == .real ? "real" : "simulated \(session.simulation.title)"
    return "\(statusText) (\(source))"
  }
}
