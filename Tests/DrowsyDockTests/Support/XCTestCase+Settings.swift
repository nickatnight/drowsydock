import DrowsyDockCore
import Foundation
import XCTest

extension XCTestCase {
  func scratchSettings() -> (store: SettingsStore, defaults: UserDefaults) {
    // One fixed name: an emptied suite still leaves its plist in ~/Library/Preferences, so a name
    // per test would leave a file per test. `swift test` runs the tests one at a time.
    let suiteName = "DrowsyDockTests.settings"
    // Only `NSGlobalDomain` and the app's own bundle identifier make it return nil.
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: suiteName) }
    return (SettingsStore(defaults: defaults), defaults)
  }
}
