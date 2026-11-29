import Foundation
import XCTest

@testable import DrowsyDock

@MainActor
final class LaunchAtLoginTests: XCTestCase {
  func testAFailureIsLoggedAsItsDomainAndCodeOnly() {
    let error = NSError(
      domain: "SMAppServiceErrorDomain",
      code: 1,
      userInfo: [
        NSLocalizedDescriptionKey: "Operation not permitted",
        NSFilePathErrorKey: "/Users/someone/Applications/DrowsyDock.app",
      ]
    )

    XCTAssertEqual(LaunchAtLogin.redacted(error), "SMAppServiceErrorDomain 1")
  }
}
