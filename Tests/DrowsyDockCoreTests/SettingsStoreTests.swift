import DrowsyDockCore
import XCTest

final class SettingsStoreTests: XCTestCase {
  private var suiteName = ""
  private var defaults = UserDefaults()

  override func setUpWithError() throws {
    suiteName = "SettingsStoreTests.\(UUID().uuidString)"
    defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
  }

  override func tearDown() {
    defaults.removePersistentDomain(forName: suiteName)
  }

  private func thresholds(_ values: Int...) throws -> Thresholds {
    try XCTUnwrap(
      Thresholds(
        drowsyBelow: values[0],
        yawningBelow: values[1],
        noddingOffBelow: values[2],
        asleepBelow: values[3]
      )
    )
  }

  func testAFreshStoreLoadsTheDefaults() {
    let settings = SettingsStore(defaults: defaults).load()

    XCTAssertEqual(settings.thresholds, .default)
    XCTAssertTrue(settings.showsMascot)
    XCTAssertTrue(settings.playsCrowdEffect)
  }

  func testSavedSettingsSurviveARelaunch() throws {
    let saved = AppSettings(
      thresholds: try thresholds(60, 40, 15, 5),
      showsMascot: false,
      playsCrowdEffect: false
    )
    SettingsStore(defaults: defaults).save(saved)

    let relaunched = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    XCTAssertEqual(SettingsStore(defaults: relaunched).load(), saved)
  }

  // Anyone can edit the stored values with `defaults write`, so they are checked on the way in.
  func testStoredThresholdsThatAreNotDescendingLoadAsTheDefaults() {
    defaults.set(50, forKey: "drowsyBelow")
    defaults.set(30, forKey: "yawningBelow")
    defaults.set(40, forKey: "noddingOffBelow")
    defaults.set(10, forKey: "asleepBelow")

    XCTAssertEqual(SettingsStore(defaults: defaults).load().thresholds, .default)
  }

  func testAMissingStoredThresholdLoadsTheDefaults() {
    defaults.set(60, forKey: "drowsyBelow")
    defaults.set(40, forKey: "yawningBelow")
    defaults.set(15, forKey: "noddingOffBelow")

    XCTAssertEqual(SettingsStore(defaults: defaults).load().thresholds, .default)
  }

  func testAStoredThresholdThatIsNotANumberLoadsTheDefaults() {
    defaults.set("60", forKey: "drowsyBelow")
    defaults.set(40, forKey: "yawningBelow")
    defaults.set(15, forKey: "noddingOffBelow")
    defaults.set(5, forKey: "asleepBelow")

    XCTAssertEqual(SettingsStore(defaults: defaults).load().thresholds, .default)
  }

  func testValidStoredThresholdsLoad() throws {
    defaults.set(60, forKey: "drowsyBelow")
    defaults.set(40, forKey: "yawningBelow")
    defaults.set(15, forKey: "noddingOffBelow")
    defaults.set(5, forKey: "asleepBelow")

    XCTAssertEqual(
      SettingsStore(defaults: defaults).load().thresholds, try thresholds(60, 40, 15, 5))
  }

  func testStoredSwitchesThatAreNotBooleansLoadAsTheDefaults() {
    defaults.set("no", forKey: "showsMascot")
    defaults.set("no", forKey: "playsCrowdEffect")

    let settings = SettingsStore(defaults: defaults).load()

    XCTAssertTrue(settings.showsMascot)
    XCTAssertTrue(settings.playsCrowdEffect)
  }
}
