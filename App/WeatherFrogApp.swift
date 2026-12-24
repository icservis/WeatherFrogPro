import SwiftUI

@main
struct WeatherFrogApp: App {
    @State private var model = WeatherModel.standard()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
            #if os(macOS)
                .frame(minWidth: 360, minHeight: 480)
            #endif
        }
        #if os(macOS)
        .defaultSize(width: 520, height: 820)
        .windowResizability(.contentMinSize)
        #endif
    }
}
