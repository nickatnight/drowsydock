import DrowsyDockCore
import XCTest

final class QuietHoursTests: XCTestCase {
  private var calendar = Calendar(identifier: .gregorian)

  override func setUpWithError() throws {
    // Berlin, for a daylight saving change to test against.
    calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Berlin"))
  }

  private func at(
    _ hour: Int,
    _ minute: Int,
    second: Int = 0,
    day: Int = 28,
    month: Int = 11
  ) throws -> Date {
    try XCTUnwrap(
      calendar.date(
        from: DateComponents(
          year: 2026, month: month, day: day, hour: hour, minute: minute, second: second)
      )
    )
  }

  private func quietHours(from start: Int, to end: Int, isOn: Bool = true) throws -> QuietHours {
    try XCTUnwrap(QuietHours(isOn: isOn, start: start, end: end))
  }

  // MARK: - Contains

  func testTheStartMinuteIsQuietAndTheMinuteBeforeIsNot() throws {
    let night = try quietHours(from: 22 * 60, to: 7 * 60)

    XCTAssertTrue(night.contains(try at(22, 0), in: calendar))
    XCTAssertFalse(night.contains(try at(21, 59, second: 59), in: calendar))
  }

  func testTheEndMinuteIsNotQuietAndTheMinuteBeforeIs() throws {
    let night = try quietHours(from: 22 * 60, to: 7 * 60)

    XCTAssertTrue(night.contains(try at(6, 59, second: 59), in: calendar))
    XCTAssertFalse(night.contains(try at(7, 0), in: calendar))
  }

  func testHoursThatWrapPastMidnightCoverBothSidesOfIt() throws {
    let night = try quietHours(from: 22 * 60, to: 7 * 60)

    for (hour, minute) in [(23, 30), (0, 0), (3, 0)] {
      XCTAssertTrue(night.contains(try at(hour, minute), in: calendar), "\(hour):\(minute)")
    }
    for (hour, minute) in [(7, 30), (12, 0), (21, 0)] {
      XCTAssertFalse(night.contains(try at(hour, minute), in: calendar), "\(hour):\(minute)")
    }
  }

  func testHoursWithinOneDayCoverOnlyThatStretch() throws {
    let afternoon = try quietHours(from: 13 * 60, to: 15 * 60)

    XCTAssertFalse(afternoon.contains(try at(12, 59), in: calendar))
    XCTAssertTrue(afternoon.contains(try at(13, 0), in: calendar))
    XCTAssertTrue(afternoon.contains(try at(14, 59), in: calendar))
    XCTAssertFalse(afternoon.contains(try at(15, 0), in: calendar))
    XCTAssertFalse(afternoon.contains(try at(0, 0), in: calendar))
  }

  func testTheSameStartAndEndMeanNoQuietHours() throws {
    let none = try quietHours(from: 9 * 60, to: 9 * 60)

    for minute in stride(from: 0, to: 24 * 60, by: 1) {
      XCTAssertFalse(none.contains(try at(minute / 60, minute % 60), in: calendar), "\(minute)")
    }
  }

  func testQuietHoursThatAreOffAreNeverQuiet() throws {
    let off = try quietHours(from: 22 * 60, to: 7 * 60, isOn: false)

    XCTAssertFalse(off.contains(try at(23, 0), in: calendar))
  }

  func testTheDefaultIsOffFromTenAtNightToSevenInTheMorning() {
    XCTAssertEqual(QuietHours.default, QuietHours(isOn: false, start: 22 * 60, end: 7 * 60))
  }

  func testTimesOutsideTheDayAreRejected() {
    XCTAssertNil(QuietHours(isOn: true, start: -1, end: 7 * 60))
    XCTAssertNil(QuietHours(isOn: true, start: 22 * 60, end: 24 * 60))
    XCTAssertNotNil(QuietHours(isOn: true, start: 0, end: 24 * 60 - 1))
  }

  // MARK: - Next change

  func testTheNextChangeBeforeTheStartIsTheStart() throws {
    let night = try quietHours(from: 22 * 60, to: 7 * 60)

    XCTAssertEqual(night.nextChange(after: try at(21, 0, second: 30), in: calendar), try at(22, 0))
  }

  func testTheNextChangeDuringQuietHoursIsTheEndTheNextMorning() throws {
    let night = try quietHours(from: 22 * 60, to: 7 * 60)

    XCTAssertEqual(night.nextChange(after: try at(22, 0), in: calendar), try at(7, 0, day: 29))
    XCTAssertEqual(night.nextChange(after: try at(3, 0), in: calendar), try at(7, 0))
  }

  func testTheNextChangeAtTheEndIsTheStartThatEvening() throws {
    let night = try quietHours(from: 22 * 60, to: 7 * 60)

    XCTAssertEqual(night.nextChange(after: try at(7, 0), in: calendar), try at(22, 0))
  }

  func testAnEndThatDaylightSavingSkipsComesAtTheFirstMinuteAfterTheGap() throws {
    // On 29 March 2026 Berlin's clocks go from 02:00 straight to 03:00.
    let night = try quietHours(from: 22 * 60, to: 2 * 60 + 30)
    let before = try at(1, 0, day: 29, month: 3)

    let next = try XCTUnwrap(night.nextChange(after: before, in: calendar))

    XCTAssertEqual(next, try at(3, 0, day: 29, month: 3))
    XCTAssertFalse(night.contains(next, in: calendar))
  }

  func testNoQuietHoursMeanNoChange() throws {
    let off = try quietHours(from: 22 * 60, to: 7 * 60, isOn: false)
    let none = try quietHours(from: 9 * 60, to: 9 * 60)

    XCTAssertNil(off.nextChange(after: try at(12, 0), in: calendar))
    XCTAssertNil(none.nextChange(after: try at(12, 0), in: calendar))
  }
}
