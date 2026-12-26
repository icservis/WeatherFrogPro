import SwiftUI

/// Whose data the app uses.
struct CreditsView: View {
    let credit: CreditModel

    var body: some View {
        ScrollView {
            CreditsContent(credit: credit)
            .padding()
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(Color(.ink))
        .background(Color(.page))
        #if os(iOS)
        .navigationTitle("Credits")
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

struct CreditsContent: View {
    let credit: CreditModel

    var body: some View {
        VStack(spacing: 16) {
            Card(title: "Towns") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Town list from GeoNames, CC BY 4.0, changed")
                    if let site = URL(string: "https://www.geonames.org") {
                        Link(destination: site) { Text(verbatim: "geonames.org") }
                            .foregroundStyle(Color(.leafText))
                            .accessibilityLabel(Text("GeoNames website", comment: "Spoken name of the link geonames.org."))
                    }
                    if let licence = URL(string: "https://creativecommons.org/licenses/by/4.0/") {
                        Link("Licence CC BY 4.0", destination: licence)
                            .foregroundStyle(Color(.leafText))
                    }
                }
            }
            Card(title: "Weather") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Forecasts, current weather and official warnings come from Apple Weather.")
                    Link("Weather data sources", destination: credit.credit.legalPageURL)
                        .foregroundStyle(Color(.leafText))
                }
            }
        }
    }
}
