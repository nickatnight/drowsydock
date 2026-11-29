/// What the user chooses in the Settings window.
public struct AppSettings: Sendable, Equatable {
  /// The battery percentages at which the cat gets sleepier.
  public var thresholds: Thresholds

  /// Whether the cat and its veil show on the Dock.
  public var showsMascot: Bool

  /// Whether the whole Dock nods off as the cat first falls asleep.
  public var playsCrowdEffect: Bool

  /// Creates settings, with the spec's defaults for anything left out.
  public init(
    thresholds: Thresholds = .default,
    showsMascot: Bool = true,
    playsCrowdEffect: Bool = true
  ) {
    self.thresholds = thresholds
    self.showsMascot = showsMascot
    self.playsCrowdEffect = playsCrowdEffect
  }
}
