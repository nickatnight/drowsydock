import DrowsyDockCore
import Foundation
import XCTest

extension XCTestCase {
  func scratchSettings() -> (store: SettingsStore, defaults: UserDefaults) {
    let suiteName = "DrowsyDockTests.\(UUID().uuidString)"
    // Only `NSGlobalDomain` and the app's own bundle identifier make it return nil.
    let defaults = UserDefaults(suiteName: suiteName)!
    addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: suiteName) }
    return (SettingsStore(defaults: defaults), defaults)
  }
}
