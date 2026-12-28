import Foundation
import Metal
import UniformTypeIdentifiers
import simd

/// A fair weather cloud, painted by following light: from every point of the picture many rays go into the cloud, are
/// thrown about in it as light is by droplets, and are asked at each turn how much of the sun is seen from there and,
/// where they leave, which part of the sky they have reached. So the heads stand out as they do in the open air: firm
/// and bright towards the light, soft in the hollows, and with an edge that burns where the sun stands behind it.
let cumulusSource = """
#include <metal_stdlib>
using namespace metal;

struct Setup {
    float4 size;    // width, 1, depth of the room; balls
    uint4 pixels;   // of the picture; first row; round
    uint4 cells;    // of the lists of balls
    float4 form;    // foot, softness of the edge, how torn, bend
    float4 skin;    // height of the heads on the skin, heads across 1, seed, how far the lee is torn
    float4 key;     // towards the light on this side; w density
    float4 rear;    // towards the light behind; w how far droplets throw light ahead
    float4 more;    // how far one ball melts into the next, how torn the side away from the light is
};

static uint mix32(uint h) { h ^= h >> 16; h *= 0x7feb352dU; h ^= h >> 15; h *= 0x846ca68bU; return h ^ (h >> 16); }
static float3 dice(int3 c, uint seed) {
    uint h = mix32(uint(c.x) * 73856093U ^ mix32(uint(c.y) * 19349663U ^ mix32(uint(c.z) * 83492791U ^ seed)));
    uint k = mix32(h + 0x9e3779b9U);
    return float3(h & 0xffff, h >> 16, k & 0xffff) / 65535.0;
}
static float soft(float3 p, uint seed) {
    int3 i = int3(floor(p)); float3 f = p - float3(i);
    float3 u = f * f * f * (f * (f * 6 - 15) + 10);
    float v[8];
    for (int n = 0; n < 8; n++) {
        int3 o = int3(n & 1, (n >> 1) & 1, n >> 2);
        v[n] = dot(dice(i + o, seed) * 2 - 1, f - float3(o));
    }
    float4 a = mix(float4(v[0], v[2], v[4], v[6]), float4(v[1], v[3], v[5], v[7]), u.x);
    float2 b = mix(a.xz, a.yw, u.y);
    return mix(b.x, b.y, u.z);
}
static float softs(float3 p, int octaves, uint seed) {
    float sum = 0, share = 1;
    for (int o = 0; o < octaves; o++) { sum += share * soft(p, seed + uint(o) * 101U); p *= 2.03; share *= 0.5; }
    return sum;
}
static float head(float3 p, uint seed) {
    int3 i = int3(floor(p)); float3 f = p - float3(i); float best = 1;
    for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        int3 o = int3(x, y, z);
        float3 d = float3(o) + dice(i + o, seed) - f;
        best = min(best, dot(d, d));
    }
    return 1 - best;
}

/// How far it is to the cloud, negative inside.
static float outside(float3 p, constant Setup &s, device const float4 *balls, device const uint2 *lists,
                     device const uint *members, bool isFine) {
    uint seed = uint(s.skin.z);
    float bend = s.form.w;
    float3 q = p + bend * float3(softs(p * 4.3, 2, seed + 7), softs(p * 4.3, 2, seed + 8), softs(p * 4.3, 2, seed + 9))
        + 0.3 * bend * float3(softs(p * 15, 2, seed + 17), softs(p * 15, 2, seed + 18), softs(p * 15, 2, seed + 19));
    uint3 cell = uint3(clamp(q / s.size.xyz, 0.0, 0.9999) * float3(s.cells.xyz));
    uint2 list = lists[(cell.z * s.cells.y + cell.y) * s.cells.x + cell.x];
    float shape = 0.12;
    for (uint n = 0; n < list.y; n++) {
        float4 ball = balls[members[list.x + n]];
        float to = length(q - ball.xyz) - ball.w, k = s.more.x * ball.w;
        float h = max(k - abs(shape - to), 0.0) / k;
        shape = min(shape, to) - h * h * k * 0.25;
    }
    float slow = softs(p * 3.1, 2, seed + 31);
    // The foot: where the air is moist enough, so all at one height, a little uneven.
    float foot = p.y - s.form.x + 0.028 * slow + 0.016 * softs(p * 9, 3, seed + 77);
    float h = max(0.05 - abs(shape - foot), 0.0) / 0.05;
    shape = max(shape, foot) + h * h * 0.05 * 0.25;
    if (!isFine || abs(shape) > 0.09) return shape;
    float low = smoothstep(s.form.x - 0.20, s.form.x, p.y);
    float3 r = p * s.skin.y;
    float heads = (head(r, seed) - 0.72) + 0.52 * (head(r * 2.1 + 5, seed + 211) - 0.72)
        + 0.28 * (head(r * 4.3 + 9, seed + 422) - 0.72);
    shape -= s.skin.x * heads * (1 - 0.75 * low) * (0.55 + 0.9 * saturate(0.5 + 1.6 * slow));
    float away = s.key.x > 0 ? p.x / s.size.x : 1 - p.x / s.size.x;
    float torn = saturate(
        s.form.z * low + s.skin.w * smoothstep(0.05, 0.4, slow) + s.more.y * smoothstep(0.62, 0.15, away));
    shape += torn * 0.05 * (softs(p * float3(9, 13, 9), 5, seed + 57) + 0.10);
    return shape;
}

kernel void grow(texture3d<float, access::write> room [[texture(0)]], constant Setup &s [[buffer(0)]],
                 device const float4 *balls [[buffer(1)]], device const uint2 *lists [[buffer(2)]],
                 device const uint *members [[buffer(3)]], constant uint &first [[buffer(4)]],
                 uint3 id [[thread_position_in_grid]]) {
    id.z += first;
    float3 p = (float3(id) + 0.5) / float3(room.get_width(), room.get_height(), room.get_depth()) * s.size.xyz;
    float shape = outside(p, s, balls, lists, members, true);
    float low = smoothstep(s.form.x - 0.16, s.form.x, p.y);
    room.write(float4(smoothstep(0.0, 1.0, -shape / (s.form.y * (1 + 3 * low)))), id);
}
/// Coarse: how far a ray may go at least without meeting the cloud.
kernel void clear(texture3d<float, access::write> room [[texture(0)]], constant Setup &s [[buffer(0)]],
                  device const float4 *balls [[buffer(1)]], device const uint2 *lists [[buffer(2)]],
                  device const uint *members [[buffer(3)]], constant uint &first [[buffer(4)]],
                  uint3 id [[thread_position_in_grid]]) {
    id.z += first;
    float3 p = (float3(id) + 0.5) / float3(room.get_width(), room.get_height(), room.get_depth()) * s.size.xyz;
    room.write(float4(outside(p, s, balls, lists, members, false)), id);
}

constexpr sampler smooth(filter::linear, address::clamp_to_edge);

struct Luck {
    uint state;
    float next() { state = state * 747796405U + 2891336453U; uint w = ((state >> ((state >> 28U) + 4U)) ^ state) * 277803737U;
        return float((w >> 22U) ^ w) / 4294967296.0; }
};
static float ahead(float c, float g) { float d = 1 + g * g - 2 * g * c; return (1 - g * g) / (d * sqrt(d)); }

/// To the next droplet on the way, or -1 when the ray leaves.
static float meet(float3 p, float3 way, float density, texture3d<float> room, texture3d<float> gaps, float3 size,
                  thread Luck &luck) {
    float3 a = (0 - p) / way, b = (size - p) / way, m = max(a, b);
    float end = min(m.x, min(m.y, m.z)), t = 0;
    for (int n = 0; n < 700; n++) {
        if (t >= end) return -1;
        float3 at = (p + way * t) / size;
        float gap = gaps.sample(smooth, at).x - 0.045;
        if (gap > 0.004) { t += gap * 0.75; continue; }
        t -= log(1 - luck.next()) / density;
        if (t >= end) return -1;
        if (luck.next() < room.sample(smooth, (p + way * t) / size).x) return t;
    }
    return -1;
}

kernel void follow(device float4 *lights [[buffer(1)]], device float *cover [[buffer(2)]], constant Setup &s [[buffer(0)]],
                   texture3d<float> room [[texture(0)]], texture3d<float> gaps [[texture(1)]],
                   uint2 id [[thread_position_in_grid]]) {
    uint row = id.y + s.pixels.z, index = row * s.pixels.x + id.x;
    Luck luck { mix32(index * 2654435761U ^ mix32(s.pixels.w * 40503U + 77U)) };
    float3 size = s.size.xyz, key = normalize(s.key.xyz), rear = normalize(s.rear.xyz);
    float4 sum = 0; float met = 0;
    for (int ray = 0; ray < 8; ray++) {
        float2 at = (float2(id.x, row) + float2(luck.next(), luck.next())) / float2(s.pixels.xy);
        float3 p = float3(at.x * size.x, at.y, 0.0001), way = float3(0, 0, 1);
        float density = s.key.w, g = s.rear.w;
        for (int turn = 0; turn < 160; turn++) {
            // After a few turns nobody can tell any more in which steps the light came: wide ones are as good.
            if (turn == 3) { density *= 1 - g; g = 0; }
            float t = meet(p, way, density, room, gaps, size, luck);
            if (t < 0) {
                if (turn > 0) {
                    // Bright above, a little brighter low over the land in front, and dim from the land itself.
                    float up = -way.y;
                    sum.y += up > 0 ? 0.55 + 0.45 * up : 0.55 * exp(up * 3.0) + 0.10;
                }
                break;
            }
            if (turn == 0) met += 1;
            p += way * t;
            if (meet(p, key, density, room, gaps, size, luck) < 0) sum.x += ahead(dot(way, key), g);
            if (meet(p, rear, density, room, gaps, size, luck) < 0) sum.z += ahead(dot(way, rear), g);
            float u = luck.next(), c;
            if (g < 0.01) c = 1 - 2 * u;
            else { float q = (1 - g * g) / (1 - g + 2 * g * u); c = (1 + g * g - q * q) / (2 * g); }
            float turned = luck.next() * 2 * M_PI_F, wide = sqrt(max(0.0, 1 - c * c));
            float3 side = normalize(abs(way.y) < 0.9 ? cross(way, float3(0, 1, 0)) : cross(way, float3(1, 0, 0)));
            way = normalize(way * c + (side * cos(turned) + cross(way, side) * sin(turned)) * wide);
        }
    }
    lights[index] += sum;
    cover[index] += met;
}
"""

private struct CumulusSetup {
    var size: SIMD4<Float>, pixels: SIMD4<UInt32>, cells: SIMD4<UInt32>, form, skin, key, rear, more: SIMD4<Float>
}

/// The large masses are said by hand, for they are the composition. On each grow smaller heads, on those smaller ones.
private func crowd(_ masses: [SIMD4<Float>], foot: Float, room: SIMD3<Float>, seed: Int, many: [Int]) -> [SIMD4<Float>] {
    var dice = Dice(state: seed * 7919 + 13), all = masses, parents = masses
    for (level, count) in many.enumerated() {
        var children: [SIMD4<Float>] = []
        for parent in parents {
            let start = dice.next(0, 6.28)
            for index in 0..<count {
                // Evenly over the ball, then shaken.
                let up = 1 - (Float(index) + dice.next()) / Float(count) * (level == 0 ? 1.35 : 1.7)
                let turn = start + Float(index) * 2.39996 + dice.next(-0.5, 0.5)
                let flat = max(0, 1 - up * up).squareRoot()
                // Many small ones and a few large ones. All of one size would look like beads on a string.
                let share = dice.next()
                let radius = parent.w * (level == 0 ? 0.24 + 0.38 * share : 0.15 + 0.42 * pow(share, 1.5))
                let out = parent.w * dice.next(0.80, 1.0)
                let ball = SIMD4(
                    parent.x + cos(turn) * flat * out, parent.y - up * out, parent.z + sin(turn) * flat * out, radius)
                let edge: Float = 0.03
                guard ball.x - radius > edge, ball.x + radius < room.x - edge, ball.y - radius > edge, ball.y < foot,
                      ball.z - radius > edge, ball.z + radius < room.z - edge else { continue }
                // Those that are swallowed by another change nothing.
                let isHidden = all.contains {
                    simd_length(SIMD3(ball.x - $0.x, ball.y - $0.y, ball.z - $0.z)) + ball.w * 0.75 < $0.w
                }
                if !isHidden { children.append(ball) }
            }
        }
        all += children
        parents = children
    }
    return all
}

/// - Parameters:
///   - number: a value that was asked for, or the usual one.
func cumulus(
    size: [Int], masses text: String, number: (String, Float) throws -> Float, vector: (String, SIMD3<Float>) throws -> SIMD3<Float>
) throws -> [SIMD4<Float>] {
    let (wide, high) = (size[0], size[1])
    let depth = try number("depth", 0.8), foot = try number("foot", 0.8), seed = Int(try number("seed", 1))
    let room = SIMD3(Float(wide) / Float(high), 1, depth)
    let masses = text.split(separator: "/").map { $0.split(separator: ",").compactMap { Float($0) } }.map { mass in
        SIMD4(mass[0], mass[1], depth / 2 + (mass.count > 3 ? mass[3] : 0), mass[2])
    }
    let balls = crowd(
        masses, foot: foot, room: room, seed: seed, many: [Int(try number("heads", 26)), Int(try number("small", 15))])
    // Which balls can be met from each cell.
    let cells = SIMD3(Int(room.x * 14), 14, max(1, Int(depth * 14)))
    var lists: [SIMD2<UInt32>] = [], members: [UInt32] = []
    for z in 0..<cells.z { for y in 0..<cells.y { for x in 0..<cells.x {
        let step = room / SIMD3<Float>(Float(cells.x), Float(cells.y), Float(cells.z))
        let low = SIMD3(Float(x), Float(y), Float(z)) * step, from = members.count
        for (index, ball) in balls.enumerated() {
            let center = SIMD3(ball.x, ball.y, ball.z)
            if simd_length(center - simd_clamp(center, low, low + step)) < ball.w + 0.125 { members.append(UInt32(index)) }
        }
        lists.append(SIMD2(UInt32(from), UInt32(members.count - from)))
    } } }
    if members.isEmpty { members = [0] }
    print("\(balls.count) balls")

    let key = try vector("key", SIMD3(0.55, -0.62, -0.55)), rear = try vector("rear", SIMD3(0.18, -0.55, 0.8))
    var setup = CumulusSetup(
        size: SIMD4(room, Float(balls.count)), pixels: SIMD4(UInt32(wide), UInt32(high), 0, 0),
        cells: SIMD4(UInt32(cells.x), UInt32(cells.y), UInt32(cells.z), 0),
        form: SIMD4(foot, try number("soft", 0.006), try number("torn", 0.9), try number("bend", 0.05)),
        skin: SIMD4(try number("skin", 0.013), try number("lumps", 17), Float(seed), try number("lee", 0.25)),
        key: SIMD4(key, try number("density", 260)), rear: SIMD4(rear, try number("ahead", 0.8)),
        more: SIMD4(try number("melt", 0.16), try number("fray", 0), 0, 0))
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
        throw Failure(description: "no graphics chip")
    }
    let library = try device.makeLibrary(source: cumulusSource, options: MTLCompileOptions())
    func state(_ name: String) throws -> MTLComputePipelineState {
        guard let function = library.makeFunction(name: name) else { throw Failure(description: "no \(name)") }
        return try device.makeComputePipelineState(function: function)
    }
    func box(_ share: Float, _ format: MTLPixelFormat) throws -> MTLTexture {
        let form = MTLTextureDescriptor()
        (form.textureType, form.pixelFormat, form.usage, form.storageMode) = (.type3D, format, [.shaderRead, .shaderWrite], .private)
        (form.width, form.height, form.depth) = (Int(room.x * share), Int(share), max(1, Int(depth * share)))
        guard let texture = device.makeTexture(descriptor: form) else { throw Failure(description: "no room for the cloud") }
        return texture
    }
    func submit(_ work: (MTLComputeCommandEncoder) -> Void) throws {
        guard let buffer = queue.makeCommandBuffer(), let encoder = buffer.makeComputeCommandEncoder() else {
            throw Failure(description: "the chip refuses")
        }
        work(encoder)
        encoder.endEncoding()
        buffer.commit()
        buffer.waitUntilCompleted()
        if let error = buffer.error { throw error }
    }
    let grain = try number("grain", Float(high) * 0.8), group = MTLSize(width: 8, height: 8, depth: 4)
    let whole = try box(grain, .r8Unorm), gaps = try box(max(64, grain / 7), .r16Float)
    guard let ballStore = device.makeBuffer(bytes: balls, length: balls.count * 16),
          let listStore = device.makeBuffer(bytes: lists, length: lists.count * 8),
          let memberStore = device.makeBuffer(bytes: members, length: members.count * 4),
          let lights = device.makeBuffer(length: wide * high * 16), let cover = device.makeBuffer(length: wide * high * 4)
    else { throw Failure(description: "no room for the picture") }
    let begin = Date()
    for (texture, name) in [(gaps, "clear"), (whole, "grow")] {
        let state = try state(name)
        for from in stride(from: 0, to: texture.depth, by: 12) {
            var first = UInt32(from)
            try submit { encoder in
                encoder.setComputePipelineState(state)
                encoder.setTexture(texture, index: 0)
                encoder.setBytes(&setup, length: MemoryLayout<CumulusSetup>.stride, index: 0)
                for (index, store) in [ballStore, listStore, memberStore].enumerated() {
                    encoder.setBuffer(store, offset: 0, index: index + 1)
                }
                encoder.setBytes(&first, length: 4, index: 4)
                encoder.dispatchThreads(
                    MTLSize(width: texture.width, height: texture.height, depth: min(12, texture.depth - from)),
                    threadsPerThreadgroup: group)
            }
        }
    }
    print(String(format: "grown in %.1f s", Date().timeIntervalSince(begin)))
    let follow = try state("follow"), rounds = Int(try number("rays", 64) / 8), strip = 64
    for round in 0..<rounds {
        for row in stride(from: 0, to: high, by: strip) {
            (setup.pixels.z, setup.pixels.w) = (UInt32(row), UInt32(round))
            try submit { encoder in
                encoder.setComputePipelineState(follow)
                encoder.setTexture(whole, index: 0)
                encoder.setTexture(gaps, index: 1)
                encoder.setBytes(&setup, length: MemoryLayout<CumulusSetup>.stride, index: 0)
                encoder.setBuffer(lights, offset: 0, index: 1)
                encoder.setBuffer(cover, offset: 0, index: 2)
                encoder.dispatchThreads(
                    MTLSize(width: wide, height: min(strip, high - row), depth: 1),
                    threadsPerThreadgroup: MTLSize(width: 16, height: 8, depth: 1))
            }
        }
    }
    print(String(format: "lit after %.1f s", Date().timeIntervalSince(begin)))
    let sums = lights.contents().bindMemory(to: SIMD4<Float>.self, capacity: wide * high)
    let hits = cover.contents().bindMemory(to: Float.self, capacity: wide * high)
    let all = Float(max(1, rounds) * 8)
    return (0..<(wide * high)).map { index in
        let light = sums[index] / all
        return SIMD4(light.x, light.y, light.z, hits[index] / all)
    }
}
