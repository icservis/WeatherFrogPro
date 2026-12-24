import SwiftUI

#if os(macOS)
/// The Mac's settings window.
struct SettingsView: View {
    var body: some View {
        VStack(spacing: 0) {
            FrogView(isAwake: true)
                .frame(maxWidth: 200)
                .padding(.top)
            Form {
                UnitSettingsSection()
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
        }
        .frame(width: 420, height: 300)
        .foregroundStyle(Color(.ink))
        .background(Color(.page))
        .tint(Color(.leaf))
    }
}
#else
/// Settings and about, over the places.
struct SettingsSheet: View {
    let credit: CreditModel

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    FrogView(isAwake: true)
                        .frame(maxWidth: 220)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
                UnitSettingsSection()
                    .listRowBackground(Color(.card))
                Section {
                    NavigationLink("About WeatherFrog") {
                        AboutView(credit: credit)
                    }
                }
                .listRowBackground(Color(.card))
            }
            .scrollContentBackground(.hidden)
            .background(Color(.page))
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .foregroundStyle(Color(.ink))
        .tint(Color(.leaf))
    }
}
#endif
