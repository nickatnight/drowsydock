import AppKit
import Combine
import DrowsyDockCore
import SwiftUI

/// The Settings window. The switches apply at once; the thresholds apply on Save, which stays
/// disabled until the four values are strictly descending.
struct SettingsView: View {
  let coordinator: AppCoordinator

  @State private var drowsyBelow = Thresholds.default.drowsyBelow
  @State private var yawningBelow = Thresholds.default.yawningBelow
  @State private var noddingOffBelow = Thresholds.default.noddingOffBelow
  @State private var asleepBelow = Thresholds.default.asleepBelow
  @State private var launchAtLogin = LaunchAtLogin()

  private var saved: Thresholds { coordinator.settings.thresholds }

  // `nil` while the values aren't strictly descending, so an invalid draft can't be saved.
  private var draft: Thresholds? {
    Thresholds(
      drowsyBelow: drowsyBelow,
      yawningBelow: yawningBelow,
      noddingOffBelow: noddingOffBelow,
      asleepBelow: asleepBelow
    )
  }

  var body: some View {
    Form {
      Section {
        percentageStepper("Drowsy below", value: $drowsyBelow)
        percentageStepper("Yawning below", value: $yawningBelow)
        percentageStepper("Nodding off below", value: $noddingOffBelow)
        percentageStepper("Asleep below", value: $asleepBelow)
        if draft == nil {
          Text("Each value must be lower than the one above it.")
            .foregroundStyle(.red)
        }
        HStack {
          Button("Reset to Defaults") {
            edit(.default)
            change { $0.thresholds = .default }
          }
          .disabled(saved == .default && draft == .default)
          Spacer()
          Button("Save") {
            guard let draft else { return }
            change { $0.thresholds = draft }
          }
          .disabled(draft == nil || draft == saved)
          .keyboardShortcut(.defaultAction)
        }
      } header: {
        Text("Battery levels")
      } footer: {
        Text("On battery, the cat gets sleepier as the charge falls below each level.")
          .foregroundStyle(.secondary)
      }

      Section("On the Dock") {
        Toggle("Show the cat", isOn: setting(\.showsMascot))
        Toggle("Nod off the whole Dock as the cat falls asleep", isOn: setting(\.playsCrowdEffect))
      }

      Section {
        Toggle("Quiet hours", isOn: setting(\.quietHours.isOn))
        Group {
          DatePicker("From", selection: quietTime(\.start), displayedComponents: .hourAndMinute)
          DatePicker("Until", selection: quietTime(\.end), displayedComponents: .hourAndMinute)
        }
        .disabled(!coordinator.settings.quietHours.isOn)
      } footer: {
        Text(
          "The cat holds still: it changes pose without animating, and the Dock doesn't nod off."
            + " The same start and end time means no quiet hours."
        )
        .foregroundStyle(.secondary)
      }

      Section("Login") {
        Toggle(
          "Open DrowsyDock at login",
          isOn: Binding(get: { launchAtLogin.isOn }, set: { launchAtLogin.setOn($0) })
        )
        if launchAtLogin.status == .awaitingApproval {
          Text("macOS needs your approval in System Settings ▸ General ▸ Login Items.")
            .foregroundStyle(.secondary)
          Button("Open Login Items Settings…") {
            launchAtLogin.openLoginItemsSettings()
          }
        } else if launchAtLogin.status == .unavailable {
          Text("macOS can't find DrowsyDock to open it at login.")
            .foregroundStyle(.secondary)
        }
        if !launchAtLogin.isInApplicationsFolder {
          Text("Move DrowsyDock to your Applications folder first, so macOS can find it at login.")
            .foregroundStyle(.secondary)
        }
      }
    }
    .formStyle(.grouped)
    .frame(width: 420)
    .fixedSize()
    .onAppear {
      edit(saved)
      launchAtLogin.refresh()
    }
    // The user may have approved or removed the login item in System Settings meanwhile.
    .onReceive(Self.appBecameActive) { _ in
      launchAtLogin.refresh()
    }
  }

  private static let appBecameActive = NotificationCenter.default.publisher(
    for: NSApplication.didBecomeActiveNotification
  )

  private func percentageStepper(_ title: String, value: Binding<Int>) -> some View {
    Stepper(value: value, in: 1...99) {
      LabeledContent(title, value: "\(value.wrappedValue)%")
    }
  }

  private func edit(_ thresholds: Thresholds) {
    drowsyBelow = thresholds.drowsyBelow
    yawningBelow = thresholds.yawningBelow
    noddingOffBelow = thresholds.noddingOffBelow
    asleepBelow = thresholds.asleepBelow
  }

  private func change(_ edit: (inout AppSettings) -> Void) {
    var settings = coordinator.settings
    edit(&settings)
    coordinator.apply(settings)
  }

  // A time of day as a date today, which is all a DatePicker showing hours and minutes needs.
  private func quietTime(_ keyPath: KeyPath<QuietHours, Int>) -> Binding<Date> {
    Binding(
      get: {
        let minute = coordinator.settings.quietHours[keyPath: keyPath]
        return Calendar.current.date(
          bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date()) ?? Date()
      },
      set: { date in
        let time = Calendar.current.dateComponents([.hour, .minute], from: date)
        let minute = (time.hour ?? 0) * 60 + (time.minute ?? 0)
        let current = coordinator.settings.quietHours
        guard
          let quietHours = QuietHours(
            isOn: current.isOn,
            start: keyPath == \.start ? minute : current.start,
            end: keyPath == \.end ? minute : current.end
          )
        else { return }
        change { $0.quietHours = quietHours }
      }
    )
  }

  private func setting(_ keyPath: WritableKeyPath<AppSettings, Bool>) -> Binding<Bool> {
    Binding(
      get: { coordinator.settings[keyPath: keyPath] },
      set: { isOn in change { $0[keyPath: keyPath] = isOn } }
    )
  }
}
