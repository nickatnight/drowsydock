import DockOverlayKit
import Foundation
import Observation
import ServiceManagement

/// Opens DrowsyDock at login, through `SMAppService.mainApp`. macOS keeps the setting, so this
/// only reads and changes it.
@MainActor
@Observable
final class LaunchAtLogin {
  /// What macOS reports about the login item.
  enum Status {
    case off
    case on
    /// Registered, but the user has to allow it in System Settings ▸ General ▸ Login Items.
    case awaitingApproval
    /// macOS can't find the app to register, which happens when it runs from a folder macOS
    /// doesn't treat as an install location.
    case unavailable
  }

  private static let logger = MirroredLogger(
    subsystem: LogSubsystem.app,
    category: "settings"
  )

  private(set) var status = Status.off

  /// Whether the app runs from `/Applications` or `~/Applications`, where macOS finds login items
  /// reliably.
  let isInApplicationsFolder: Bool = {
    let folder = Bundle.main.bundleURL.deletingLastPathComponent().standardizedFileURL
    return FileManager.default.urls(
      for: .applicationDirectory,
      in: [.localDomainMask, .userDomainMask]
    ).contains { $0.standardizedFileURL == folder }
  }()

  init() {
    refresh()
  }

  /// Whether the toggle shows on: registered, even while awaiting approval.
  var isOn: Bool {
    status == .on || status == .awaitingApproval
  }

  func refresh() {
    switch SMAppService.mainApp.status {
    case .enabled: status = .on
    case .requiresApproval: status = .awaitingApproval
    case .notFound: status = .unavailable
    case .notRegistered: status = .off
    @unknown default: status = .off
    }
  }

  func setOn(_ isOn: Bool) {
    do {
      if isOn {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      Self.logger.notice("Launch at login turned \(isOn ? "on" : "off")")
    } catch {
      // Only the domain and code: the error's text can name the app's path, which holds the
      // user's name.
      let error = error as NSError
      Self.logger.error(
        "Launch at login couldn't be turned \(isOn ? "on" : "off"): \(error.domain) \(error.code)"
      )
    }
    refresh()
  }

  func openLoginItemsSettings() {
    SMAppService.openSystemSettingsLoginItems()
  }
}
