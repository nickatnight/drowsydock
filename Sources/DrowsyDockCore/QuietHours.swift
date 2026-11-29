import Foundation

/// A daily stretch of time in which the cat holds a still pose: no transitions, no ambient
/// gestures or loops, and no wave over the Dock.
///
/// The stretch starts at `start`, inclusive, and ends at `end`, exclusive. When `end` comes before
/// `start` it wraps past midnight, so 22:00 to 07:00 is one night. When they are equal there are no
/// quiet hours.
public struct QuietHours: Sendable, Equatable {
  /// Whether the user has quiet hours turned on.
  public var isOn: Bool

  /// The first quiet minute, in minutes after midnight.
  public let start: Int

  /// The first minute after the quiet hours, in minutes after midnight.
  public let end: Int

  private static let minutesPerDay = 24 * 60

  /// Off, from 22:00 to 07:00.
  public static let `default` = QuietHours(isOn: false, validatedStart: 22 * 60, end: 7 * 60)

  /// Creates quiet hours, or returns `nil` unless `start` and `end` lie within one day.
  ///
  /// - Parameters:
  ///   - isOn: Whether quiet hours are on.
  ///   - start: The first quiet minute, in minutes after midnight.
  ///   - end: The first minute after the quiet hours, in minutes after midnight.
  public init?(isOn: Bool, start: Int, end: Int) {
    let day = 0..<Self.minutesPerDay
    guard day.contains(start), day.contains(end) else { return nil }
    self.init(isOn: isOn, validatedStart: start, end: end)
  }

  private init(isOn: Bool, validatedStart start: Int, end: Int) {
    self.isOn = isOn
    self.start = start
    self.end = end
  }

  /// Returns whether `date` falls within the quiet hours.
  ///
  /// - Parameters:
  ///   - date: The moment to check.
  ///   - calendar: The calendar and time zone that give `date` its time of day.
  /// - Returns: `false` whenever quiet hours are off or `start` equals `end`.
  public func contains(_ date: Date, in calendar: Calendar) -> Bool {
    guard isOn, start != end else { return false }
    let minute =
      calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    return start < end ? (start..<end).contains(minute) : minute >= start || minute < end
  }

  /// Returns the first moment after `date` at which `contains(_:in:)` can change: the next start
  /// or end.
  ///
  /// - Parameters:
  ///   - date: The moment to look from.
  ///   - calendar: The calendar and time zone that give the times of day their dates.
  /// - Returns: `nil` when quiet hours never start. A time that daylight saving skips comes at the
  ///   first moment after the gap.
  public func nextChange(after date: Date, in calendar: Calendar) -> Date? {
    guard isOn, start != end else { return nil }
    return [start, end].compactMap { minute in
      calendar.nextDate(
        after: date,
        matching: DateComponents(hour: minute / 60, minute: minute % 60, second: 0),
        matchingPolicy: .nextTime
      )
    }.min()
  }
}
