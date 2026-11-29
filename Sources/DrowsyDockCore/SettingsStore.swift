import Foundation

/// Keeps `AppSettings` in `UserDefaults`, so they survive a relaunch.
///
/// Anyone can change the stored values with `defaults write`, so `load()` checks them: a value
/// that is missing, of the wrong type or, for the thresholds, not strictly descending in 1...99
/// loads as its default.
public struct SettingsStore {
  // The keys are the stored format: renaming one loses what users saved under it.
  private enum Key {
    static let drowsyBelow = "drowsyBelow"
    static let yawningBelow = "yawningBelow"
    static let noddingOffBelow = "noddingOffBelow"
    static let asleepBelow = "asleepBelow"
    static let showsMascot = "showsMascot"
    static let playsCrowdEffect = "playsCrowdEffect"
  }

  private let defaults: UserDefaults

  /// Creates a store over `defaults`.
  ///
  /// - Parameter defaults: The app's `UserDefaults`, or a scratch suite in tests.
  public init(defaults: UserDefaults) {
    self.defaults = defaults
  }

  /// Returns the stored settings, with the default for any value that is missing or invalid.
  public func load() -> AppSettings {
    let fallback = AppSettings()
    return AppSettings(
      thresholds: storedThresholds ?? fallback.thresholds,
      showsMascot: defaults.object(forKey: Key.showsMascot) as? Bool ?? fallback.showsMascot,
      playsCrowdEffect: defaults.object(forKey: Key.playsCrowdEffect) as? Bool
        ?? fallback.playsCrowdEffect
    )
  }

  /// Stores `settings`.
  ///
  /// - Parameter settings: The settings to store.
  public func save(_ settings: AppSettings) {
    defaults.set(settings.thresholds.drowsyBelow, forKey: Key.drowsyBelow)
    defaults.set(settings.thresholds.yawningBelow, forKey: Key.yawningBelow)
    defaults.set(settings.thresholds.noddingOffBelow, forKey: Key.noddingOffBelow)
    defaults.set(settings.thresholds.asleepBelow, forKey: Key.asleepBelow)
    defaults.set(settings.showsMascot, forKey: Key.showsMascot)
    defaults.set(settings.playsCrowdEffect, forKey: Key.playsCrowdEffect)
  }

  private var storedThresholds: Thresholds? {
    guard
      let drowsyBelow = defaults.object(forKey: Key.drowsyBelow) as? Int,
      let yawningBelow = defaults.object(forKey: Key.yawningBelow) as? Int,
      let noddingOffBelow = defaults.object(forKey: Key.noddingOffBelow) as? Int,
      let asleepBelow = defaults.object(forKey: Key.asleepBelow) as? Int
    else { return nil }
    return Thresholds(
      drowsyBelow: drowsyBelow,
      yawningBelow: yawningBelow,
      noddingOffBelow: noddingOffBelow,
      asleepBelow: asleepBelow
    )
  }
}
