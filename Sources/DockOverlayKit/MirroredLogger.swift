import os

/// Writes each log line to the unified log, with every message public.
///
/// Every line the app and this library log goes through a `MirroredLogger`, so tests can read
/// them all through one seam. It is named after the QA log file it used to mirror lines to.
@MainActor
public struct MirroredLogger {
  /// A line's severity. Each level is the `Logger` method of the same name.
  public enum Level: String, Sendable {
    case debug
    case notice
    case error
  }

  package typealias UnifiedLog = @MainActor (Logger, Level, String) -> Void

  // Only an administrator can read the unified log back, so tests replace this to see what
  // reaches it.
  package static var unifiedLog: UnifiedLog = { logger, level, message in
    switch level {
    case .debug: logger.debug("\(message, privacy: .public)")
    case .notice: logger.notice("\(message, privacy: .public)")
    case .error: logger.error("\(message, privacy: .public)")
    }
  }

  private let logger: Logger

  /// Creates a logger whose lines carry `subsystem` and `category` in the unified log.
  public init(subsystem: String, category: String) {
    logger = Logger(subsystem: subsystem, category: category)
  }

  /// Logs `message` at debug level, which the unified log keeps only while it is streamed.
  public func debug(_ message: String) {
    write(message, at: .debug)
  }

  /// Logs `message` at notice level.
  public func notice(_ message: String) {
    write(message, at: .notice)
  }

  /// Logs `message` at error level.
  public func error(_ message: String) {
    write(message, at: .error)
  }

  private func write(_ message: String, at level: Level) {
    Self.unifiedLog(logger, level, message)
  }
}
