import DrowsyDockCore
import XCTest

final class SettingsStoreTests: XCTestCase {
  private var suiteName = ""
  private var defaults = UserDefaults()

  override func setUpWithError() throws {
    // The same suite name scheme as DrowsyDockTests' scratchSettings(); change both together.
    let checkout = "\(#filePath)".components(separatedBy: "/Tests/")[0]
    suiteName = ["SettingsStoreTests", checkout, name]
      .map { $0.filter { $0.isLetter || $0.isNumber } }
      .joined(separator: ".")
    defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    defaults.removePersistentDomain(forName: suiteName)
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
    XCTAssertEqual(settings.quietHours, .default)
  }

  func testSavedSettingsSurviveARelaunch() throws {
    let saved = AppSettings(
      thresholds: try thresholds(60, 40, 15, 5),
      showsMascot: false,
      playsCrowdEffect: false,
      quietHours: try XCTUnwrap(QuietHours(isOn: true, start: 23 * 60, end: 6 * 60 + 30))
    )
    SettingsStore(defaults: defaults).save(saved)

    let relaunched = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    XCTAssertEqual(SettingsStore(defaults: relaunched).load(), saved)
  }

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

  func testStoredQuietHoursOutsideTheDayLoadAsTheDefault() {
    defaults.set(true, forKey: "quietHoursOn")
    defaults.set(23 * 60, forKey: "quietHoursStart")
    defaults.set(24 * 60, forKey: "quietHoursEnd")

    XCTAssertEqual(SettingsStore(defaults: defaults).load().quietHours, .default)
  }

  func testStoredQuietHoursWithAMissingTimeKeepTheDefaultTime() throws {
    defaults.set(true, forKey: "quietHoursOn")
    defaults.set(23 * 60, forKey: "quietHoursStart")

    XCTAssertEqual(
      SettingsStore(defaults: defaults).load().quietHours,
      try XCTUnwrap(QuietHours(isOn: true, start: 23 * 60, end: 7 * 60))
    )
  }

  func testValidStoredSwitchesAndQuietHoursLoadUnderTheirStoredKeys() throws {
    defaults.set(false, forKey: "showsMascot")
    defaults.set(false, forKey: "playsCrowdEffect")
    defaults.set(true, forKey: "quietHoursOn")
    defaults.set(23 * 60, forKey: "quietHoursStart")
    defaults.set(6 * 60, forKey: "quietHoursEnd")

    let settings = SettingsStore(defaults: defaults).load()

    XCTAssertFalse(settings.showsMascot)
    XCTAssertFalse(settings.playsCrowdEffect)
    XCTAssertEqual(
      settings.quietHours, try XCTUnwrap(QuietHours(isOn: true, start: 23 * 60, end: 6 * 60)))
  }
}
