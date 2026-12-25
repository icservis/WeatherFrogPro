import CoreGraphics
import Foundation
import SwiftUI
import Testing
import WeatherFrogKit

/// The readout of the largest texts stays above the chart, so it must fit and leave the chart its room.
struct GraphHeadlineTests {
    private static let sizes: [DynamicTypeSize] = [
        .accessibility1, .accessibility2, .accessibility3, .accessibility4, .accessibility5,
    ]

    private func readings(_ look: GraphLayoutTests.Look, _ outlook: String?) throws -> [GraphReading] {
        let layout = try GraphLayoutTests.layout(look.mood, language: look.language, stage: GraphLayoutTests.stages[0])
        let zone = try #require(TimeZone(identifier: GraphLayoutTests.towns[look.mood.townKey]?.zone ?? ""))
        return layout.spots.map { spot in
            GraphReading(
                spot.hour, isFirst: spot.slot == 0, current: nil, layout: layout, outlook: outlook, timeZone: zone,
                format: WeatherFormat(locale: Locale(identifier: look.language)))
        }
    }

    @Test(arguments: GraphLayoutTests.Look.all)
    func everyHourFitsWithoutMovingTheChart(_ look: GraphLayoutTests.Look) throws {
        let readings = try readings(look, "Dry for the next 7 days")
        for size in Self.sizes {
            let type = GraphType(size)
            for (width, isLow) in [(280.0, false), (362, false), (750, true), (611, true), (1154, false)] {
                let headline = GraphHeadline(readings, width: width, isLow: isLow, type: type)
                let title = GraphFont(size: headline.titleSize, weight: .semibold, tracking: -0.02 * headline.titleSize)
                let word = GraphFont(size: headline.bodySize, weight: .regular)
                let value = GraphFont(size: headline.bodySize, weight: .semibold)
                func row(_ row: GraphReading.Row) -> CGFloat {
                    word.width(row.name) + GraphHeadline.nameSpace + value.width(row.value)
                }
                for reading in readings {
                    let hour = title.width("\(reading.time) \(reading.temperature)")
                    let condition = word.width(reading.condition)
                    let wind = reading.wind.map(row) ?? 0
                    // Each width is rounded up, and the time is measured here in the wider letters throughout.
                    let room = width + 8
                    if headline.isHourBeside {
                        #expect(hour + GraphHeadline.hourSpace + condition <= room, "\(reading.time) in \(width)")
                    } else {
                        #expect(max(hour, condition) <= room, "\(reading.time) in \(width)")
                    }
                    if reading.rain.name.isEmpty {
                        #expect(word.lines(reading.rain.value, width: headline.rainWidth + 4) <= headline.rainLines)
                    } else {
                        #expect(row(reading.rain) <= headline.rainWidth + 4, "\(reading.rain) in \(width)")
                    }
                    let start = headline.areRowsBeside ? headline.rainWidth + GraphHeadline.rowSpace : 0
                    #expect(start + wind <= room, "\(String(describing: reading.wind)) in \(width)")
                }
            }
        }
    }

    /// On the phone held upright the whole chart is seen under the readout, on its side most of the line.
    @Test(arguments: GraphLayoutTests.Look.all)
    func theChartKeepsItsRoom(_ look: GraphLayoutTests.Look) throws {
        for outlook in [nil, "Dry for the next 7 days"] {
            let readings = try readings(look, outlook)
            for size in Self.sizes {
                let type = GraphType(size)
                let upright = GraphHeadline(readings, width: 362, isLow: false, type: type)
                // Without the margin of the last row. The row itself is empty when all is dry.
                let chart = GraphStage.stackedHeight(size) - (outlook == nil ? 24 : 50)
                #expect(874 - 62 - 24 - upright.height >= chart, "\(size)")
                let side = GraphHeadline(readings, width: 750, isLow: true, type: type)
                #expect(402 - 24 - side.height >= 180, "\(size)")
            }
        }
    }
}
