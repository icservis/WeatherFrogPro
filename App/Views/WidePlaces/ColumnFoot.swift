import SwiftUI
import WeatherFrogKit

/// The other ways to a place, and on an iPad the settings.
struct ColumnWays: View {
    /// `nil` while the page beside the list has them.
    let way: LocationWay?
    let palette: Palette
    /// The Mac has them in its menu.
    var settings: (() -> Void)?
    let ask: () -> Void
    let showMap: () -> Void
    /// Under the list, where the map and the road are pictures. Beside a search there is only the map, as a row.
    var showRoad: (() -> Void)?
    /// On a phone on its side the pictures are lower, or no second place could be seen over them.
    var isLow = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let sentence = way?.sentence {
                Text(sentence)
                    .wideText(.subheadline)
                    .foregroundStyle(Color(palette.ink2))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
            }
            if let way {
                LocationWayButton(way: way, ask: ask)
                if let showRoad {
                    let tile = isLow ? PlacesColumn.lowTile : PlacesColumn.tile
                    WayTiles(
                        palette: palette, picture: tile.picture, words: tile.words, gap: 8, font: .wide(.body),
                        showMap: showMap, showRoad: showRoad)
                        .padding(.horizontal, PlacesColumn.end - PlacesColumn.margin)
                        .padding(.bottom, PlacesColumn.tileFoot)
                } else {
                    MapWayButton(action: showMap)
                }
            }
            if let settings { Button("Settings", systemImage: "gearshape.fill", action: settings) }
        }
        .buttonStyle(WayButtonStyle(palette: palette, symbolWidth: 19, font: .wide(.body).weight(.medium)))
        .padding(.horizontal, PlacesColumn.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The low sheet under the last strip, or at the foot of the window: the ways to a place, or the new name of a pin.
struct ColumnFoot: View {
    let services: AppServices
    let column: PlacesColumn
    let palette: Palette
    let ways: ColumnWays
    @Binding var renaming: Place?
    /// What was typed for it before a phone was turned.
    let typed: String?
    /// Something lies over the window.
    let isCovered: Bool
    let remember: (String) -> Void
    let measure: (CGFloat) -> Void

    var body: some View {
        Group {
            if column.hasScrollingFoot {
                ScrollView { rows.frame(maxWidth: .infinity, alignment: .topLeading) }
                    .contentMargins(.bottom, column.keyboard, for: .scrollContent)
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)
                    .plainScrollEdge()
                    .clipShape(.rect(
                        topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular))
            } else {
                rows
            }
        }
        .frame(
            width: column.size.width, height: max(0, column.size.height - column.floor), alignment: .topLeading)
        .contentShape(.rect)
        .background { PaperSheet(palette: palette).padding(.bottom, -80) }
        .accessibilityElement(children: .contain)
    }

    private var rows: some View {
        ZStack(alignment: .topLeading) {
            if let renaming {
                RenameForm(
                    pin: renaming, places: services.places, palette: palette,
                    titleFont: .wide(.subheadline).weight(.semibold), hasTitle: !column.hasFormAlone, typed: typed,
                    isCovered: isCovered, remember: remember
                ) { self.renaming = nil }
                    .padding(.horizontal, PlacesColumn.margin)
                    .padding(.top, 20)
                    .padding(.bottom, column.keyboard > 0 ? 16 : 24)
                    .id(renaming.id)
            } else {
                ways
                    .padding(.top, column.lowTop)
                    .padding(.bottom, column.lowFoot)
            }
        }
        .padding(.leading, column.lead)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measure($0) }
    }
}

/// The towns that were found, on paper over the strips. The best comes first, and one of them is marked for Return.
struct ColumnAnswers: View {
    let answer: TownAnswer?
    let marked: Place.ID?
    let pinned: Set<Place.ID>
    let column: PlacesColumn
    let palette: Palette
    let ways: ColumnWays
    let choose: (Place) -> Void
    let pin: (Place) -> Void

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                content
                    .padding(.leading, column.lead)
                    .padding(.top, column.hasTightAnswers ? 8 : 22)
                    .padding(.bottom, column.answersFoot)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            // So that the keyboard does not leave large text a single row.
            .scrollDismissesKeyboard(.immediately)
            .plainScrollEdge()
            .onChange(of: marked) { if let marked { reader.scrollTo(marked) } }
        }
        .frame(width: column.size.width, height: column.answersHeight)
        .background { paper }
        .clipShape(.rect(topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var content: some View {
        switch answer {
        case nil: ways
        case .found(let hits):
            VStack(spacing: 0) {
                ForEach(hits) { hit in
                    TownHitRow(
                        hit: hit, isPinned: pinned.contains(hit.id), palette: palette, isColumn: true,
                        isTight: column.hasTightAnswers, isMarked: hit.id == marked, choose: choose, pin: pin)
                }
            }
            .padding(.horizontal, 6)
        case .nothing?, .unread?:
            VStack(alignment: .leading, spacing: 8) {
                if let sentence = answer?.sentence {
                    Text(sentence)
                        .wideText(.body)
                        .foregroundStyle(Color(palette.ink2))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, PlacesColumn.margin)
                        .padding(.top, 6)
                }
                MapWayButton(action: ways.showMap)
                    .buttonStyle(WayButtonStyle(
                        palette: palette, symbolWidth: 19, font: .wide(.body).weight(.medium)))
                    .padding(.horizontal, PlacesColumn.margin)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var paper: some View {
        ZStack(alignment: .top) {
            Color(palette.paper)
            LinearGradient(
                colors: [Color(palette.lit), Color(palette.paper)], startPoint: .top, endPoint: .bottom)
                .frame(height: 120)
            SheetEdge(palette: palette)
        }
        .accessibilityHidden(true)
    }
}
