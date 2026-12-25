import SwiftUI
import WeatherFrogKit
import WidgetKit

@main
struct WeatherFrogWidgets: WidgetBundle {
    var body: some Widget {
        PlaceWidget()
    }
}

/// The weather of one place, held by the frog.
struct PlaceWidget: Widget {
    /// Part of what the system stores for every placed widget. It must never change.
    static let kind = "PlaceWidget"

    private static let families: [WidgetFamily] = {
        #if os(iOS)
        // The round and the one-line widget have no room for the mark of the weather service.
        [.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular]
        #else
        [.systemSmall, .systemMedium, .systemLarge]
        #endif
    }()

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind, intent: PlaceWidgetIntent.self, provider: WidgetProvider()) { entry in
            PlacedWidget(content: entry.content)
        }
        .configurationDisplayName(Text("Weather", comment: "Name of the widget in the system's gallery."))
        .description(Text(
            "The weather of a place you choose.",
            comment: "Description of the widget in the system's gallery."))
        .supportedFamilies(Self.families)
        // The drawing goes up to the edge and keeps its own distances.
        .contentMarginsDisabled()
    }
}

/// A widget where the system has put it.
private struct PlacedWidget: View {
    let content: WidgetContent

    @Environment(\.widgetFamily) private var systemFamily
    @Environment(\.showsWidgetContainerBackground) private var hasGround

    private var family: WidgetLine.Family {
        switch systemFamily {
        case .systemMedium: .medium
        case .systemLarge, .systemExtraLarge: .large
        case .accessoryRectangular: .rectangular
        default: .small
        }
    }

    var body: some View {
        WidgetView(content: content, family: family)
            .containerBackground(for: .widget) { WidgetGround(content: content, family: family) }
            .environment(\.widgetHasGround, hasGround)
            // A small one is one link as a whole. In the larger ones the warning has a link of its own.
            .widgetURL(family == .small || family == .rectangular ? content.warningLink ?? content.link : content.link)
    }
}
