import SwiftUI

/// The menu-bar app. The Xcode app target's `@main` starts it.
public struct DrowsyDockApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

  /// Creates the app; SwiftUI calls it once at launch.
  public init() {}

  /// The menu-bar extra and the Settings window.
  public var body: some Scene {
    MenuBarExtra {
      MenuContent(coordinator: appDelegate.coordinator)
    } label: {
      Image(nsImage: MenuBarGlyph.image())
        .accessibilityLabel(MenuBarGlyph.accessibilityDescription)
    }

    Settings {
      SettingsView(coordinator: appDelegate.coordinator)
    }
  }
}
