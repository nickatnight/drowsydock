import CoreGraphics
import XCTest

@testable import DockOverlayKit

@MainActor
final class DockTrackerLogTests: XCTestCase {
  private var logged: [String] = []

  private var bottomDock: DockGeometry {
    DockGeometry(
      listFrame: AXRect(CGRect(x: 370, y: 830, width: 700, height: 70)),
      iconFrames: [AXRect(CGRect(x: 1000, y: 834, width: 60, height: 60))],
      layout: DisplayLayout(primary: CGRect(x: 0, y: 0, width: 1440, height: 900))
    )
  }

  func testEveryOverlayChangeLogsItsState() {
    let realUnifiedLog = MirroredLogger.unifiedLog
    MirroredLogger.unifiedLog = { [unowned self] _, _, message in logged.append(message) }
    addTeardownBlock { MirroredLogger.unifiedLog = realUnifiedLog }
    let tracker = DockTracker(spriteSize: CGSize(width: 64, height: 64)) { _ in }
    let perch = bottomDock.perch(for: CGSize(width: 64, height: 64))

    tracker.present(.shown(perch, on: bottomDock))
    tracker.present(.fadedOut(perch, on: bottomDock))
    tracker.present(.hidden)

    XCTAssertEqual(logged.count, 3, "\(logged)")
    XCTAssertTrue(logged[0].hasPrefix("Overlay: shown("), logged[0])
    XCTAssertTrue(logged[1].hasPrefix("Overlay: fadedOut("), logged[1])
    XCTAssertEqual(logged[2], "Overlay: hidden")
  }

  func testTheDockListLinesReadAsTheChecklistQuotesThem() {
    XCTAssertEqual(
      DockTracker.observingListMessage(["AXCreated", "AXUIElementDestroyed"]),
      #"Observing the Dock list for: ["AXCreated", "AXUIElementDestroyed"]"#
    )
    XCTAssertEqual(DockTracker.dockRelaunched, "The Dock relaunched")
    XCTAssertEqual(DockTracker.listDestroyed, "The Dock list was destroyed")
  }
}
