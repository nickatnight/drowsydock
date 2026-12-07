import DockOverlayKit
import XCTest

@MainActor
final class MirroredLoggerTests: XCTestCase {
  func testEachLevelReachesTheUnifiedLogWithTheSameText() {
    var unified: [(level: MirroredLogger.Level, message: String)] = []
    let realUnifiedLog = MirroredLogger.unifiedLog
    MirroredLogger.unifiedLog = { _, level, message in unified.append((level, message)) }
    addTeardownBlock { MirroredLogger.unifiedLog = realUnifiedLog }
    let logger = MirroredLogger(subsystem: "app.drowsydock.tests", category: "dock")

    logger.debug("Overlay: hidden")
    logger.notice("The Dock relaunched")
    logger.error("Dock geometry unavailable: noDock")

    XCTAssertEqual(
      unified.map(\.message),
      ["Overlay: hidden", "The Dock relaunched", "Dock geometry unavailable: noDock"]
    )
    XCTAssertEqual(unified.map(\.level), [.debug, .notice, .error])
  }

  // Only an administrator can read the unified log back, so this only runs each level's call.
  func testTheRealUnifiedLogTakesEveryLevel() {
    let logger = MirroredLogger(subsystem: "app.drowsydock.tests", category: "battery")

    logger.debug("Power source notification")
    logger.notice("Changed: 80%")
    logger.error("No power source notifications")
  }
}
