import CoreGraphics
import Foundation
import ImageIO
import Metal
import UniformTypeIdentifiers
import simd

// air cumulus|cirrus|roof|veil <out, without its ending> [name=value]…    see README.md

struct Setup { var size, form, more, sun, frame, view: SIMD4<Float> }
struct Failure: Error, CustomStringConvertible { let description: String }

/// Scattered numbers from 0 to 1, the same at every start.
struct Dice {
    var state: Int
    mutating func next() -> Float {
        state = state * 16807 % 2_147_483_647
        return Float(Double(state) / 2_147_483_647)
    }
    mutating func next(_ from: Float, _ to: Float) -> Float { from + (to - from) * next() }
}

/// - Parameter most: the thickest alpha.
func save(
    _ pixels: [SIMD4<Float>], _ width: Int, _ height: Int, _ path: String, _ type: UTType, _ quality: Double,
    most: Float = 255
) throws {
    var dice = Dice(state: 977)
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    for (index, pixel) in pixels.enumerated() {
        // A grain of less than one step hides the steps of a slow gradient.
        let grain = dice.next() - 0.5
        let alpha = min(most, max(0, (pixel.w * 255 + (pixel.w > 0.002 && pixel.w < 0.996 ? grain : 0)).rounded()))
        bytes[index * 4 + 3] = UInt8(alpha)
        for channel in 0..<3 {
            bytes[index * 4 + channel] = UInt8(min(alpha, max(0, (pixel[channel] * 255 + grain).rounded())))
        }
    }
    guard let space = CGColorSpace(name: CGColorSpace.sRGB), let data = CGDataProvider(data: Data(bytes) as CFData),
          let image = CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: data,
            decode: nil, shouldInterpolate: false, intent: .defaultIntent),
          let file = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, type.identifier as CFString, 1, nil)
    else { throw Failure(description: "cannot write \(path)") }
    CGImageDestinationAddImage(file, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    guard CGImageDestinationFinalize(file) else { throw Failure(description: "cannot write \(path)") }
    let size = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int) ?? 0
    print("\(path)  \(width)x\(height)  \(size / 1024) kB")
}

/// Out of focus, as what is far behind a pane: `blur` pixels is where the bell curve bends.
/// - Parameter wraps: the picture goes on from its right side on the left, and beyond its upper and lower edge as it
///   is there. Any other has nothing around it.
func soften(_ pixels: [SIMD4<Float>], _ width: Int, _ height: Int, blur: Float, wraps: Bool) -> [SIMD4<Float>] {
    let reach = Int((blur * 3.5).rounded(.up))
    var bell = (-reach...reach).map { exp(-Float($0 * $0) / (2 * blur * blur)) }
    let all = bell.reduce(0, +)
    for index in bell.indices { bell[index] /= all }
    func pass(
        _ from: [SIMD4<Float>], along: Int, lines: Int, step: Int, line: Int, _ place: (Int) -> Int?
    ) -> [SIMD4<Float>] {
        var out = from
        let places = (-reach..<(along + reach)).map(place)
        for row in 0..<lines {
            let strip = places.map { $0.map { from[row * line + $0 * step] } ?? .zero }
            for at in 0..<along {
                var sum = SIMD4<Float>.zero
                for index in bell.indices { sum += bell[index] * strip[at + index] }
                out[row * line + at * step] = sum
            }
        }
        return out
    }
    let across = pass(pixels, along: width, lines: height, step: 1, line: width) {
        (0..<width).contains($0) ? $0 : wraps ? ($0 + width) % width : nil
    }
    return pass(across, along: height, lines: width, step: width, line: 1) {
        (0..<height).contains($0) ? $0 : wraps ? min(height - 1, max(0, $0)) : nil
    }
}

func hex(_ text: String) -> SIMD3<Float> {
    let value = UInt32(text, radix: 16) ?? 0
    return SIMD3(Float(value >> 16 & 255), Float(value >> 8 & 255), Float(value & 255)) / 255
}

func run() throws {
    let words = Array(CommandLine.arguments.dropFirst())
    let kinds = ["veil", "roof", "cumulus", "cirrus"]
    guard words.count >= 2, let kind = kinds.firstIndex(of: words[0]) else {
        throw Failure(description: "air cumulus|cirrus|roof|veil <out, without its ending> [name=value]…, see README.md")
    }
    var asked: [String: String] = [:]
    for word in words.dropFirst(2) {
        let parts = word.split(separator: "=", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { throw Failure(description: "not name=value: \(word)") }
        asked[parts[0]] = parts[1]
    }
    var used: Set<String> = []
    func text(_ name: String, _ usual: String) -> String { used.insert(name); return asked[name] ?? usual }
    func number(_ name: String, _ usual: Float) throws -> Float {
        guard let value = Float(text(name, "\(usual)")) else { throw Failure(description: "no number: \(name)") }
        return value
    }
    let size = text("size", "1024x640").split(separator: "x").compactMap { Int($0) }
    guard size.count == 2, size[0] > 0, size[1] > 0 else { throw Failure(description: "size=<wide>x<high>") }
    /// Spreads the lights, writes the picture and one in colours to look at.
    func develop(_ lights: [SIMD4<Float>], tones: SIMD3<Float>) throws {
        var pixels = lights
        let quality = Double(try number("quality", 0.75))
        let paint = (hex(text("base", "8f9dae")), hex(text("light", "5a5248")), hex(text("shade", "1c2430")), hex(text("back", "101010")))
        let ground = [hex(text("top", "4f93d8")), hex(text("bottom", "bcd9ee"))]
        // Which share of the solid parts is as bright as it gets, the rest of them brighter still.
        let bright = Double(try number("bright", 0.992))
        let blur = try number("blur", 0)
        let unknown = Set(asked.keys).subtracting(used)
        guard unknown.isEmpty else { throw Failure(description: "unknown: \(unknown.sorted().joined(separator: ", "))") }
        // Every light is spread from its darkest to its brightest part, so that the app's colours say what comes out.
        let solid = pixels.filter { $0.w > 0.9 }
        for channel in 0..<3 where !solid.isEmpty {
            let light = solid.map { $0[channel] / $0.w }.sorted()
            func at(_ share: Double) -> Float { light[Int(share * Double(light.count - 1))] }
            let (low, high) = (at(0.01), at(bright))
            print("\(["red, sun", "green, sky", "blue, back"][channel]): " + [0.01, 0.25, 0.5, 0.75, bright]
                .map { String(format: "%.2f", at($0)) }.joined(separator: " "))
            guard high > low else { continue }
            for index in pixels.indices where pixels[index].w > 0 {
                let alpha = pixels[index].w
                pixels[index][channel] = alpha * pow(min(1, max(0, (pixels[index][channel] / alpha - low) / (high - low))), tones[channel])
            }
        }
        // Only now, or its lights would be spread to be as hard again.
        if blur > 0 { pixels = soften(pixels, size[0], size[1], blur: blur, wraps: kind < 2) }
        // A roof is never quite closed: Xcode stores a picture without alpha in RGB555, large and in steps.
        try save(pixels, size[0], size[1], words[1] + ".heic", .heic, quality, most: kind < 2 ? 254 : 255)
        try save(pixels, size[0], size[1], words[1] + ".png", .png, 1)
        if kind < 2 {
            // For `AirRows` of the app: what each eighth of the height holds on the whole, in thousandths.
            let rows = (0..<8).map { eighth in
                let part = pixels[(eighth * size[1] / 8 * size[0])..<((eighth + 1) * size[1] / 8 * size[0])]
                let sum = part.reduce(SIMD4<Double>()) { $0 + SIMD4<Double>($1) } / Double(part.count) * 1000
                return "[\((0..<4).map { String(Int(sum[$0].rounded())) }.joined(separator: ", "))]"
            }
            print("rows: \(rows.joined(separator: ", "))")
        }
        let times = kind < 2 ? 2 : 1
        var shown: [SIMD4<Float>] = []
        for y in 0..<size[1] {
            let sky = simd_mix(ground[0], ground[1], SIMD3(repeating: Float(y) / Float(size[1])))
            for x in 0..<(size[0] * times) {
                let p = pixels[y * size[0] + x % size[0]]
                let color = simd_min(p.w * paint.0 + p.x * paint.1 + p.y * paint.2 + p.z * paint.3, SIMD3(repeating: p.w))
                shown.append(SIMD4(color + sky * (1 - p.w), 1))
            }
        }
        try save(shown, size[0] * times, size[1], words[1] + "-look.png", .png, 1)
    }
    if kind == 2 {
        let pixels = try cumulus(size: size, masses: text("masses", "0.8,0.6,0.25"), number: number) { name, usual in
            let parts = text(name, "\(usual.x),\(usual.y),\(usual.z)").split(separator: ",").compactMap { Float($0) }
            guard parts.count == 3 else { throw Failure(description: "\(name)=<right>,<down>,<away>") }
            return SIMD3(parts[0], parts[1], parts[2])
        }
        let tones = SIMD3(try number("sunTone", 1), try number("openTone", 1), try number("backTone", 1))
        return try develop(pixels, tones: tones)
    }
    let width = Float(size[0]) / Float(size[1])
    if kind == 3 {
        let ice = Cirrus(seed: Int(try number("seed", 1)), cover: try number("cover", 0.5), lean: try number("lean", -0.16))
        let pixels = (0..<(size[0] * size[1])).map { index in
            let x = (Float(index % size[0]) + 0.5) / Float(size[1]), y = (Float(index / size[0]) + 0.5) / Float(size[1])
            return SIMD4(0, 0, 0, ice.thickness(x, y, width: width))
        }
        return try develop(pixels, tones: SIMD3(1, 1, 1))
    }
    let towards = text("sun", "-0.7,-0.6,-0.4").split(separator: ",").compactMap { Float($0) }
    guard towards.count == 3 else { throw Failure(description: "sun=<right>,<down>,<away>") }
    let isRoof = kind == 1
    var setup = Setup(
        size: SIMD4(width, try number("depth", 0.5), Float(kind), 0),
        form: SIMD4(
            try number("cover", 0.5), try number("billows", 1), try number("density", isRoof ? 60 : 9),
            try number("soft", isRoof ? 0.02 : 0.05)),
        more: SIMD4(
            try number("foot", 1), try number("wisps", 1), try number("seed", 1),
            try number("lumps", isRoof ? 1.6 : 1.5)),
        sun: SIMD4(towards[0], towards[1], towards[2], try number("reach", 2)),
        frame: SIMD4(Float(size[0]), Float(size[1]), 0, try number("steps", 170)),
        view: SIMD4(try number("low", 9), try number("high", 58), try number("thick", 0.55), 0))
    setup.view.w = (setup.view.y - setup.view.x) * .pi / 180
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
        throw Failure(description: "no graphics chip")
    }
    let library = try device.makeLibrary(source: airSource, options: MTLCompileOptions())
    guard let function = library.makeFunction(name: "look"),
          let out = device.makeBuffer(length: size[0] * size[1] * 16, options: .storageModeShared)
    else { throw Failure(description: "no room for the picture") }
    let state = try device.makeComputePipelineState(function: function)
    // In strips, so that the screen is never kept waiting.
    let strip = 16
    for row in stride(from: 0, to: size[1], by: strip) {
        setup.frame.z = Float(row)
        guard let buffer = queue.makeCommandBuffer(), let encoder = buffer.makeComputeCommandEncoder() else {
            throw Failure(description: "the chip refuses")
        }
        encoder.setComputePipelineState(state)
        encoder.setBytes(&setup, length: MemoryLayout<Setup>.stride, index: 0)
        encoder.setBuffer(out, offset: row * size[0] * 16, index: 1)
        encoder.dispatchThreads(
            MTLSize(width: size[0], height: min(strip, size[1] - row), depth: 1),
            threadsPerThreadgroup: MTLSize(width: state.threadExecutionWidth, height: 8, depth: 1))
        encoder.endEncoding()
        buffer.commit()
        buffer.waitUntilCompleted()
        if let error = buffer.error { throw error }
    }
    let raw = out.contents().bindMemory(to: SIMD4<Float>.self, capacity: size[0] * size[1])
    try develop(Array(UnsafeBufferPointer(start: raw, count: size[0] * size[1])), tones: SIMD3(1, 1, 1))
}

do { try run() } catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
