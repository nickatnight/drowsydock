import DrowsyDockCore
import Foundation
import XCTest

extension XCTestCase {
  func scratchSettings() -> (store: SettingsStore, defaults: UserDefaults) {
    // The same suite name scheme as SettingsStoreTests.setUpWithError(); change both together.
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
