import SwiftUI
#if os(macOS)
import AppKit
#endif

struct ContentView: View {
    let model: WeatherModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    PlacePicker(model: model)
                    FrogView(isAwake: isAwake)
                    WeatherStateView(model: model)
                }
                .padding()
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            #if SAMPLE_WEATHER
            .safeAreaInset(edge: .top, spacing: 0) { SampleBanner() }
            #endif
            .navigationTitle("WeatherFrog")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
        }
        .modifier(ActivityObserver(model: model))
    }

    private var isAwake: Bool {
        if case .forecast = model.state { true } else { false }
    }
}

/// Tells the model when the app is in use, and when the Mac wakes up.
private struct ActivityObserver: ViewModifier {
    let model: WeatherModel

    #if os(iOS)
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onAppear { model.start() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    model.becameActive()
                } else {
                    model.resignedActive()
                }
            }
    }
    #else
    func body(content: Content) -> some View {
        content
            .onAppear { model.start() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                model.becameActive()
            }
            // A window behind another app can still be read, so only a covered or hidden one counts as away.
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeOcclusionStateNotification)) { _ in
                if NSApplication.shared.occlusionState.contains(.visible) {
                    model.becameActive()
                } else {
                    model.resignedActive()
                }
            }
            .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
                .receive(on: DispatchQueue.main)) { _ in
                    // Drops what expired during sleep and asks again.
                    model.becameActive()
                }
    }
    #endif
}
