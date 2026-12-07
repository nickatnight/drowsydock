import CoreGraphics
import DockOverlayKit
import DrowsyDockCore
import XCTest

@testable import DrowsyDock

@MainActor
final class AppLogTests: XCTestCase {
  private var logged: [String] = []

  private func recordTheUnifiedLog() {
    let realUnifiedLog = MirroredLogger.unifiedLog
    MirroredLogger.unifiedLog = { [unowned self] _, _, message in logged.append(message) }
    addTeardownBlock { MirroredLogger.unifiedLog = realUnifiedLog }
  }

  private func coordinator(showing presentation: OverlayPresentation) -> AppCoordinator {
    let tracker = FakeDockTracker()
    let coordinator = AppCoordinator(
      makeBattery: { thresholds in
        BatteryMonitor(
          source: FakePowerSource(
            BatteryReading(clampingPercentage: 46, powerState: .discharging)),
          clock: TestClock(),
          thresholds: thresholds
        )
      },
      overlay: MascotOverlay(catScene: MascotScene(clock: TestClock())),
      readsAccessibilityGrant: { true },
      settingsStore: scratchSettings().store,
      makeDockTracker: { onPresentationChange in
        tracker.onPresentationChange = onPresentationChange
        return tracker
      }
    )
    addTeardownBlock { coordinator.overlay.show(nil) }
    KeepAlive.keep(coordinator)
    coordinator.startDockTracking()
    tracker.present(presentation)
    return coordinator
  }

  func testLaunchingAndFallingAsleepWithTheDockHiddenLogTheChecklistsLines() {
    recordTheUnifiedLog()

    let coordinator = coordinator(showing: .hidden)
    coordinator.battery.simulate(.discharging(percentage: 15))
    coordinator.battery.simulate(.discharging(percentage: 5))

    XCTAssertEqual(
      logged,
      [
        "Started: 46% · Discharging · Drowsy (real)",
        "Accessibility granted: true",
        "Changed: 15% · Discharging · Nodding off (simulated 15%)",
        "Changed: 5% · Discharging · Asleep (simulated 5%)",
        "The whole Dock would nod off, but the overlay isn't showing",
      ]
    )
  }

  func testFallingAsleepWithTheCatShownLogsTheWave() {
    recordTheUnifiedLog()
    let dock = DockFixture.left

    let coordinator = coordinator(
      showing: .shown(dock.perch(for: MascotOverlay.spriteSize), on: dock))
    coordinator.battery.simulate(.discharging(percentage: 15))
    coordinator.battery.simulate(.discharging(percentage: 5))

    XCTAssertEqual(logged.last, "The whole Dock nods off")
  }

  func testTheGrantLineSaysWhetherAccessibilityIsGranted() {
    XCTAssertEqual(
      AppCoordinator.accessibilityMessage(isGranted: true), "Accessibility granted: true")
    XCTAssertEqual(
      AppCoordinator.accessibilityMessage(isGranted: false), "Accessibility granted: false")
  }

  func testOnlyAnAutoHiddenDocksGeometryLineSaysHiddenTrue() {
    let autoHiddenDock = DockGeometry(
      listFrame: AXRect(
        CGRect(x: DockFixture.offscreenOffset + 373, y: 982, width: 766, height: 79)
      ),
      iconFrames: [],
      layout: DisplayLayout(primary: DockFixture.display)
    )

    XCTAssertTrue(AppCoordinator.dockGeometryMessage(autoHiddenDock).contains("hidden: true"))
    XCTAssertTrue(AppCoordinator.dockGeometryMessage(DockFixture.left).contains("hidden: false"))
  }
}
