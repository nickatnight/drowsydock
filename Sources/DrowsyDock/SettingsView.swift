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
    }
    .formStyle(.grouped)
    .frame(width: 420)
    .fixedSize()
    .onAppear { edit(saved) }
  }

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

  private func setting(_ keyPath: WritableKeyPath<AppSettings, Bool>) -> Binding<Bool> {
    Binding(
      get: { coordinator.settings[keyPath: keyPath] },
      set: { isOn in change { $0[keyPath: keyPath] = isOn } }
    )
  }
}
