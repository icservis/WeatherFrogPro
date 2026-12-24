import SwiftUI

struct PlacePicker: View {
    @Bindable var model: WeatherModel

    var body: some View {
        Picker("Place", selection: $model.selection) {
            ForEach(Place.allCases) { place in
                Text(place.name).tag(place)
            }
        }
        .pickerStyle(.menu)
        .fixedSize()
    }
}
