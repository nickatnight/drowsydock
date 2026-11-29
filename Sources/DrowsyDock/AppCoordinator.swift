import AppKit
import DockOverlayKit
import DrowsyDockCore
import Observation

@MainActor
protocol DockTracking: AnyObject {
  func accessibilityChanged(isGranted: Bool)
}

@MainActor
@Observable
final class AppCoordinator {
  private static let logger = MirroredLogger(
    subsystem: LogSubsystem.app,
    category: "accessibility"
  )

  private static let dockLogger = MirroredLogger(
    subsystem: LogSubsystem.app,
    category: "dock"
  )

  private static let mascotLogger = MirroredLogger(
    subsystem: LogSubsystem.app,
    category: "mascot"
  )

  private static let settingsLogger = MirroredLogger(
    subsystem: LogSubsystem.app,
    category: "settings"
  )

  // macOS posts this, undocumented, whenever an app's Accessibility grant changes. It is a hint:
  // TCC may not report the new grant at once, so the grant is checked again a moment later.
  private static let accessibilityListChanged = Notification.Name("com.apple.accessibility.api")
  private static let grantRecheckDelay = Duration.seconds(1)

  let battery: BatteryMonitor
  private(set) var isAccessibilityGranted: Bool
  private(set) var settings: AppSettings

  @ObservationIgnored let overlay: MascotOverlay
  @ObservationIgnored private var menuObserver: (any NSObjectProtocol)?
  @ObservationIgnored private var accessibilityObserver: (any NSObjectProtocol)?
  @ObservationIgnored private var wakeObserver: (any NSObjectProtocol)?
  @ObservationIgnored private var clockObservers: [any NSObjectProtocol] = []
  @ObservationIgnored private var grantRecheck: Task<Void, Never>?
  @ObservationIgnored private let readsAccessibilityGrant: @MainActor () -> Bool
  @ObservationIgnored private let dockTracker: any DockTracking
  @ObservationIgnored private var crowdEffect: CrowdEffectRule
  @ObservationIgnored private let settingsStore: SettingsStore
  @ObservationIgnored private let clock: any Clock<Duration>
  @ObservationIgnored private let now: @MainActor () -> Date
  @ObservationIgnored private var isQuiet = false
  @ObservationIgnored private var quietHoursCheck: Task<Void, Never>?

  convenience init(
    arguments: [String] = CommandLine.arguments,
    qaLogFolder: URL? = QALogFile.folder
  ) {
    // First, so the file gets BatteryMonitor's "Started:" and the grant line, which the live script
    // waits for.
    QALogFile.startIfRequested(by: arguments, in: qaLogFolder)
    self.init(
      makeBattery: { BatteryMonitor(thresholds: $0) },
      overlay: MascotOverlay(),
      readsAccessibilityGrant: { AccessibilityPermission.isGranted },
      settingsStore: SettingsStore(defaults: .standard),
      makeDockTracker: { onPresentationChange in
        DockTracker(
          spriteSize: MascotOverlay.spriteSize,
          onPresentationChange: onPresentationChange
        )
      }
    )
  }

  init(
    makeBattery: (Thresholds) -> BatteryMonitor,
    overlay: MascotOverlay,
    readsAccessibilityGrant: @escaping @MainActor () -> Bool,
    workspaceNotifications: NotificationCenter = NSWorkspace.shared.notificationCenter,
    systemNotifications: NotificationCenter = .default,
    settingsStore: SettingsStore,
    clock: any Clock<Duration> = ContinuousClock(),
    now: @escaping @MainActor () -> Date = { Date() },
    makeDockTracker: (@escaping @MainActor (OverlayPresentation) -> Void) -> any DockTracking
  ) {
    let settings = settingsStore.load()
    self.settings = settings
    let battery = makeBattery(settings.thresholds)
    self.battery = battery
    self.overlay = overlay
    self.readsAccessibilityGrant = readsAccessibilityGrant
    self.settingsStore = settingsStore
    self.clock = clock
    self.now = now
    isAccessibilityGranted = readsAccessibilityGrant()
    crowdEffect = CrowdEffectRule(startingIn: battery.session.tracker?.phase)
    dockTracker = makeDockTracker { [overlay] presentation in
      overlay.present(presentation)
    }
    overlay.show(mood(for: battery.session.tracker?.phase))
    battery.onPhaseChange = { [weak self] phase, isResync in
      self?.batteryPhaseDidChange(phase, isResync: isResync)
    }
    Self.logger.notice(Self.accessibilityMessage(isGranted: isAccessibilityGranted))

    // NSMenu posts this for the MenuBarExtra's menu, too.
    menuObserver = NotificationCenter.default.addObserver(
      forName: NSMenu.didBeginTrackingNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.refreshAccessibility() }
    }
    accessibilityObserver = DistributedNotificationCenter.default().addObserver(
      forName: Self.accessibilityListChanged,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.accessibilityListDidChange() }
    }
    wakeObserver = workspaceNotifications.addObserver(
      forName: NSWorkspace.didWakeNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        self?.checkQuietHours()
        self?.battery.resync()
      }
    }
    let clockChanges: [Notification.Name] = [.NSSystemClockDidChange, .NSSystemTimeZoneDidChange]
    clockObservers = clockChanges.map { change in
      systemNotifications.addObserver(forName: change, object: nil, queue: .main) { [weak self] _ in
        // Foundation drops its cached time zone on this notification too, in no set order.
        NSTimeZone.resetSystemTimeZone()
        MainActor.assumeIsolated { self?.checkQuietHours() }
      }
    }
    checkQuietHours()
  }

  func startDockTracking() {
    dockTracker.accessibilityChanged(isGranted: isAccessibilityGranted)
  }

  func grantAccessibility() {
    AccessibilityPermission.requestAndOpenSettings()
  }

  func saveAndApply(_ settings: AppSettings) {
    let previous = self.settings
    guard settings != previous else { return }
    self.settings = settings
    settingsStore.save(settings)
    Self.settingsLogger.notice(Self.settingsMessage(settings))
    battery.setThresholds(settings.thresholds)
    if settings.showsMascot != previous.showsMascot {
      overlay.show(mood(for: battery.session.tracker?.phase), animated: false)
    }
    if settings.quietHours != previous.quietHours {
      checkQuietHours()
    }
  }

  func logDockGeometry() {
    do {
      Self.dockLogger.notice(Self.dockGeometryMessage(try DockReader.read()))
    } catch {
      Self.dockLogger.error("Dock geometry unavailable: \(error)")
    }
  }

  private func mood(for phase: DrowsinessTracker.Phase?) -> MascotMood? {
    settings.showsMascot ? phase?.mood : nil
  }

  private func batteryPhaseDidChange(_ phase: DrowsinessTracker.Phase?, isResync: Bool) {
    overlay.show(mood(for: phase), animated: !isResync)
    guard !isResync else {
      crowdEffect.resynced(to: phase)
      return
    }
    guard
      crowdEffect.phaseChanged(
        to: phase,
        isEnabled: settings.playsCrowdEffect,
        quietHours: isQuiet
      )
    else { return }
    if overlay.playCrowdEffect() {
      Self.mascotLogger.notice(Self.waveMessage)
    } else {
      Self.mascotLogger.notice(Self.waveWithoutOverlayMessage)
    }
  }

  // Applies the quiet hours as they are now and checks again when they next start or end.
  private func checkQuietHours() {
    let now = now()
    let calendar = Calendar.autoupdatingCurrent
    setQuiet(settings.quietHours.contains(now, in: calendar))
    quietHoursCheck?.cancel()
    guard let change = settings.quietHours.nextChange(after: now, in: calendar) else { return }
    quietHoursCheck = Task { [weak self, clock] in
      guard (try? await clock.sleep(for: .seconds(change.timeIntervalSince(now)))) != nil else {
        return
      }
      self?.checkQuietHours()
    }
  }

  private func setQuiet(_ isQuiet: Bool) {
    guard isQuiet != self.isQuiet else { return }
    self.isQuiet = isQuiet
    Self.mascotLogger.notice(isQuiet ? Self.quietHoursBeganMessage : Self.quietHoursEndedMessage)
    overlay.setQuiet(isQuiet)
  }

  // Any process can post this notification, so this handler must never prompt or open System
  // Settings: it only re-reads the grant, which `AccessibilityPermission.isGranted` does silently.
  private func accessibilityListDidChange() {
    refreshAccessibility()
    grantRecheck?.cancel()
    grantRecheck = Task { [weak self] in
      guard (try? await Task.sleep(for: Self.grantRecheckDelay)) != nil else { return }
      self?.refreshAccessibility()
    }
  }

  private func refreshAccessibility() {
    let isGranted = readsAccessibilityGrant()
    guard isGranted != isAccessibilityGranted else { return }
    isAccessibilityGranted = isGranted
    Self.logger.notice(Self.accessibilityMessage(isGranted: isGranted))
    dockTracker.accessibilityChanged(isGranted: isGranted)
  }
}

// MARK: - Log messages

// scripts/qa-live.sh waits for these lines in the QA log (ADR 0020); QALogMessageTests checks its
// patterns against them.
extension AppCoordinator {
  static let waveMessage = "The whole Dock nods off"
  static let waveWithoutOverlayMessage =
    "The whole Dock would nod off, but the overlay isn't showing"

  static let quietHoursBeganMessage = "Quiet hours began: the cat holds still"
  static let quietHoursEndedMessage = "Quiet hours ended"

  static func accessibilityMessage(isGranted: Bool) -> String {
    "Accessibility granted: \(isGranted)"
  }

  static func settingsMessage(_ settings: AppSettings) -> String {
    let thresholds = settings.thresholds
    let percentages = [
      thresholds.drowsyBelow, thresholds.yawningBelow, thresholds.noddingOffBelow,
      thresholds.asleepBelow,
    ]
    return "Settings changed: thresholds \(percentages.map(String.init).joined(separator: "/")),"
      + " cat shown: \(settings.showsMascot), crowd effect: \(settings.playsCrowdEffect),"
      + " quiet hours: \(settings.quietHours.isOn)"
  }

  static func dockGeometryMessage(_ geometry: DockGeometry) -> String {
    let perch = geometry.perch(for: MascotOverlay.spriteSize)
    return "Dock geometry: \(geometry) hidden: \(geometry.isHidden) perch: \(perch)"
  }
}
