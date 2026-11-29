/// What the user chooses in the Settings window.
public struct AppSettings: Sendable, Equatable {
  /// The battery percentages at which the cat gets sleepier.
  public var thresholds: Thresholds

  /// Whether the cat and its veil show on the Dock.
  public var showsMascot: Bool

  /// Whether the whole Dock nods off as the cat first falls asleep.
  public var playsCrowdEffect: Bool

  /// When the cat holds still.
  public var quietHours: QuietHours

  /// Creates settings, with the spec's defaults for anything left out.
  public init(
    thresholds: Thresholds = .default,
    showsMascot: Bool = true,
    playsCrowdEffect: Bool = true,
    quietHours: QuietHours = .default
  ) {
    self.thresholds = thresholds
    self.showsMascot = showsMascot
    self.playsCrowdEffect = playsCrowdEffect
    self.quietHours = quietHours
  }
}
