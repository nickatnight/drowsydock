import DrowsyDockCore
import Foundation
import XCTest

extension XCTestCase {
  /// Returns a settings store over a `UserDefaults` suite of its own, deleted when the test ends,
  /// so no test reads or writes the real settings.
  func scratchSettings() -> (store: SettingsStore, defaults: UserDefaults) {
    let suiteName = "DrowsyDockTests.\(UUID().uuidString)"
    // Only `NSGlobalDomain` and the app's own bundle identifier make it return nil.
    let defaults = UserDefaults(suiteName: suiteName)!
    addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: suiteName) }
    return (SettingsStore(defaults: defaults), defaults)
  }
}
