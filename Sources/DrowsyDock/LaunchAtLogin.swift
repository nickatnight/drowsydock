import DockOverlayKit
import Foundation
import Observation
import ServiceManagement

@MainActor
@Observable
final class LaunchAtLogin {
  enum Status {
    case off
    case on
    case awaitingApproval
    case unavailable
  }

  private static let logger = MirroredLogger(
    subsystem: LogSubsystem.app,
    category: "settings"
  )

  private(set) var status = Status.off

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
    let state = isOn ? "on" : "off"
    do {
      if isOn {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      Self.logger.notice("Launch at login turned \(state)")
    } catch {
      Self.logger.error("Launch at login couldn't be turned \(state): \(Self.redacted(error))")
    }
    refresh()
  }

  // Never the error's text: it can name the app's path, which holds the user's name.
  static func redacted(_ error: any Error) -> String {
    let error = error as NSError
    return "\(error.domain) \(error.code)"
  }

  func openLoginItemsSettings() {
    SMAppService.openSystemSettingsLoginItems()
  }
}
