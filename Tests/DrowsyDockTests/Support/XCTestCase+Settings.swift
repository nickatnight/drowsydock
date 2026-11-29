import DrowsyDockCore
import Foundation
import XCTest

extension XCTestCase {
  func scratchSettings() -> (store: SettingsStore, defaults: UserDefaults) {
    // Named after this checkout and this test: each run reuses the test's one plist in
    // ~/Library/Preferences, and no other checkout or parallel test shares the suite.
    let checkout = "\(#filePath)".components(separatedBy: "/Tests/")[0]
    let suiteName = ["DrowsyDockTests", checkout, name]
      .map { $0.filter { $0.isLetter || $0.isNumber } }
      .joined(separator: ".")
    // Only `NSGlobalDomain` and the app's own bundle identifier make it return nil.
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: suiteName) }
    return (SettingsStore(defaults: defaults), defaults)
  }
}
