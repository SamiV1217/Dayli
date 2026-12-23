import SwiftUI
import DayliDesignSystem

/// Keys for settings stored on this device with `@AppStorage`.
enum AppSettings {
    /// Draws each tracker level's number on top of its color, so levels never
    /// depend on color alone.
    static let showColorNumbersKey = "dayli.showColorNumbers"
}

/// App-wide settings. For now: accessibility.
struct AppSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppSettings.showColorNumbersKey) private var showColorNumbers = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Show numbers on colors", isOn: $showColorNumbers)
                } header: {
                    Text("Accessibility")
                } footer: {
                    Text("Writes 1, 2 or 3 on each tracker color, so you can tell levels apart without relying on color.")
                }
            }
            .font(DayliFont.body())
            .tint(DayliColor.teal)
            .scrollContentBackground(.hidden)
            .dayliBackground()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Label("Done", systemImage: "checkmark") }
                }
            }
        }
    }
}
