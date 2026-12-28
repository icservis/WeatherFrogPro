/// What runs on the graphics chip for ceilings and fog. Compiled when the tool starts.
///
/// Nothing is stored in between: every ray asks for the cloud where it is, and from there towards the light. That is
/// slow, some seconds for a picture, and keeps the folds sharp.
let airSource = """
#include <metal_stdlib>
using namespace metal;

struct Setup {
    float4 size;    // width of the picture (its height is 1), depth, kind (0 fog, 1 a roof)
    float4 form;    // cover, billows, density, softness
    float4 more;    // foot, wisps, seed, lumps
    float4 sun;     // towards it: right, down, away from the eye; w how deep its light goes
    float4 frame;   // pixels wide, high, first row of this piece, steps
    // Of a roof: degrees above the horizon at the lower and the upper edge, thickness, and how far a picture as wide
    // as high turns.
    float4 view;
};

static uint mix32(uint h) { h ^= h >> 16; h *= 0x7feb352dU; h ^= h >> 15; h *= 0x846ca68bU; return h ^ (h >> 16); }
static float3 dice(int3 c, uint seed) {
    uint h = mix32(uint(c.x) * 73856093U ^ mix32(uint(c.y) * 19349663U ^ mix32(uint(c.z) * 83492791U ^ seed)));
    uint k = mix32(h + 0x9e3779b9U);
    return float3(h & 0xffff, h >> 16, k & 0xffff) / 65535.0;
}
static int wrap(int x, int period) { int m = x % period; return m < 0 ? m + period : m; }

/// Soft noise around 0, which repeats after `period` cells across.
static float soft(float3 p, int period, uint seed) {
    int3 i = int3(floor(p)); float3 f = p - float3(i);
    float3 u = f * f * f * (f * (f * 6 - 15) + 10);
    float v[8];
    for (int n = 0; n < 8; n++) {
        int3 o = int3(n & 1, (n >> 1) & 1, n >> 2), c = i + o;
        c.x = wrap(c.x, period);
        v[n] = dot(dice(c, seed) * 2 - 1, f - float3(o));
    }
    float4 a = mix(float4(v[0], v[2], v[4], v[6]), float4(v[1], v[3], v[5], v[7]), u.x);
    float2 b = mix(a.xz, a.yw, u.y);
    return mix(b.x, b.y, u.z);
}
/// Round heads: 1 in the middle of each, falling as a ball does, with sharp valleys between them.
static float head(float3 p, int period, uint seed) {
    int3 i = int3(floor(p)); float3 f = p - float3(i); float best = 1;
    for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        int3 o = int3(x, y, z), c = i + o; c.x = wrap(c.x, period);
        float3 d = float3(o) + dice(c, seed) - f;
        best = min(best, dot(d, d));
    }
    return 1 - best;
}
/// Cells across a picture of that width, and the stretch that makes them whole.
static float2 cells(float width, float lumps) { float n = max(1.0, rint(width * lumps)); return float2(n, n / width); }

static float softs(float3 p, float width, float lumps, int octaves, uint seed) {
    float sum = 0, share = 1;
    for (int o = 0; o < octaves; o++) {
        float2 c = cells(width, lumps);
        sum += share * soft(p * float3(c.y, lumps, lumps), int(c.x), seed + uint(o) * 101U);
        lumps *= 2.03; share *= 0.5;
    }
    return sum;
}
/// A roof of cloud in the world itself, seen from below: `p.x` to the right, `p.y` above its foot, `p.z` away, with
/// the eye 1 under it. Dark bellies hang down side by side, between them it is thin and the light comes through.
static float bellies(float3 p, constant Setup &s, int fine) {
    float lumps = s.more.w;
    uint seed = uint(s.more.z);
    const int free = 1 << 20;
    float2 ground = p.xz * lumps;
    // Wide swells, which bend the bellies out of their rows and make some of them large.
    float3 slow = float3(ground.x * 0.45, 3.7, ground.y * 0.45);
    float swell = soft(slow, free, seed + 3), bend = soft(slow + 17, free, seed + 4);
    float2 q = ground + 0.9 * float2(swell, bend);
    float belly = head(float3(q.x, 0.5, q.y), free, seed) * 0.72
        + head(float3(q.x * 2.1 + 5, 0.5, q.y * 2.1), free, seed + 9) * 0.28;
    belly = saturate((belly - 0.62 + (s.form.x - 0.5) * 1.2 + 0.5 * swell) * 1.9);
    float thick = s.view.z;
    float foot = thick * (0.56 - 0.5 * belly), top = thick * (0.60 + 0.40 * belly);
    float body = min(p.y - foot, top - p.y) - 0.05 * thick * (1 - belly);
    // Far from it nothing more is asked.
    if (body < -0.3 * thick) return body;
    float3 r = float3(q.x, p.y * lumps, q.y);
    float skin = 0, share = 1, grow = 3.1;
    for (int o = 0; o < fine; o++) { skin += share * (head(r * grow, free, seed + 40U + uint(o)) - 0.72); grow *= 2.05; share *= 0.5; }
    float torn = 0; share = 1; grow = 4;
    for (int o = 0; o < fine; o++) { torn += share * soft(r * grow, free, seed + 70U + uint(o)); grow *= 2.1; share *= 0.6; }
    // Far away the folds would look like waves.
    skin *= clamp(1.6 / length(p.xz), 0.12, 1.0);
    return body + thick * (s.form.y * 0.17 * skin + s.more.y * 0.22 * torn * (1.25 - belly));
}
static float roof(float3 p, constant Setup &s, int fine) {
    if (p.y < 0 || p.y > s.view.z * 1.1) return 0;
    float width = s.size.x, turn = s.view.w, away = length(float2(1 + p.y, p.z)) * turn;
    float x = p.x / away + width / 2, over = 0.16 * width;
    // A ray towards the light may leave the picture and comes in on the other side.
    p.x -= width * away * floor(x / width);
    x -= width * floor(x / width);
    float body = bellies(p, s, fine);
    // The last piece turns into what stands left of the first, so that it repeats from left to right.
    float blend = smoothstep(width - over, width, x);
    if (blend > 0) body = mix(body, bellies(p - float3(width * away, 0, 0), s, fine), blend);
    return smoothstep(0.0, 1.0, body / (s.form.w * 4 * s.view.z));
}

/// Fog: long, thin, folded.
static float veil(float3 p, constant Setup &s, int fine) {
    float width = s.size.x, lumps = s.more.w;
    uint seed = uint(s.more.z);
    float3 bent = p;
    bent.y += 0.10 * softs(p * float3(1, 1, 1), width, lumps, 2, seed + 3);
    float fold = softs(bent * float3(1, 3.0, 1.3), width, lumps, 3 + fine, seed);
    float edge = smoothstep(0.02, 0.45, p.y) * smoothstep(0.99, 0.72, p.y);
    return smoothstep(0.0, s.form.w * 10, fold * s.form.y + (s.form.x - 0.5) + 0.2 - (1 - edge) * 1.1) * edge;
}

static float cloud(float3 p, constant Setup &s, int fine) {
    if (int(s.size.z) == 1) return roof(p, s, fine);
    float2 wall = smoothstep(0.0, 0.05, min(p.yz, float2(1, s.size.y) - p.yz));
    if (wall.x * wall.y <= 0) return 0;
    return veil(p, s, fine) * wall.x * wall.y;
}

/// How much cloud lies on the way towards `way`.
static float along(float3 p, float3 way, float far, int steps, int fine, constant Setup &s) {
    float sum = 0, before = 0;
    for (int n = 1; n <= steps; n++) {
        float t = far * pow(float(n) / steps, 2.0), dt = t - before;
        sum += cloud(p + way * (before + dt * 0.5), s, fine) * dt;
        before = t;
    }
    return sum * s.form.z;
}
/// Light thrown about in the cloud goes farther than the straight ray: each time weaker, wider and deeper.
static float glow(float thick, float reach) {
    float sum = 0, share = 1, all = 0, dim = 1 / reach;
    for (int n = 0; n < 5; n++) { sum += share * exp(-thick * dim); all += share; share *= 0.6; dim *= 0.36; }
    return sum / all;
}

kernel void look(device float4 *out [[buffer(1)]], constant Setup &s [[buffer(0)]],
                 uint2 id [[thread_position_in_grid]]) {
    float2 at = (float2(id.x, id.y + s.frame.z) + 0.5) / s.frame.xy;
    int steps = int(s.frame.w), kind = int(s.size.z);
    float3 from, way; float far;
    if (kind == 1) {
        float angle = mix(s.view.y, s.view.x, at.y) * M_PI_F / 180;
        way = float3((at.x - 0.5) * s.size.x * s.view.w, sin(angle), cos(angle));
        from = way / way.y; from.y = 0;
        far = min(s.view.z * 1.1 / way.y, 5.0);
    } else {
        way = float3(0, 0, 1); from = float3(at.x * s.size.x, at.y, 0); far = s.size.y;
    }
    float ds = far / steps, through = 1;
    // Not all rays ask at the same depths, or they would show as terraces.
    float start = dice(int3(int(id.x), int(id.y + s.frame.z), 5), 99U).x;
    float3 sum = 0;
    float3 sun = normalize(s.sun.xyz);
    for (int n = 0; n < steps && through > 0.004; n++) {
        float3 p = from + way * ((n + start) * ds);
        float d = cloud(p, s, 4);
        if (d <= 0.001) continue;
        float stop = 1 - exp(-d * s.form.z * ds);
        float3 light;
        if (kind == 1) {
            float thick = s.view.z;
            // Every column is lit as if it were in the middle, or the last would not fit the first.
            float2 out = normalize(float2(1 + p.y, p.z));
            float lean = p.x / length(float2(1 + p.y, p.z));
            float3 up = float3(lean * out.x, 1, 0), down = float3(lean * -out.x, -1, 0);
            float3 on = normalize(float3(0, -0.35, 1)), side = sun * float3(1, -1, 1);
            on.x += lean * dot(on.yz, out);
            side.x += lean * dot(side.yz, out);
            float toSun = along(p, side, 1.6 * thick, 8, 3, s);
            float open = 0.5 * glow(along(p, down, 0.7 * thick, 4, 3, s), 1.2)
                + 0.5 * glow(along(p, on, 1.2 * thick, 5, 3, s), 1.2);
            light = float3(glow(toSun, s.sun.w), open, glow(along(p, up, thick, 6, 3, s), 1.6));
        } else {
            float toSun = along(p, sun, 0.75, 9, 3, s);
            float open = 0.4 * glow(along(p, float3(0, -1, 0), 0.5, 5, 2, s), 1.4)
                + 0.3 * glow(along(p, normalize(float3(-0.4, -0.3, -1)), 0.4, 4, 2, s), 1.4)
                + 0.3 * glow(along(p, normalize(float3(0.6, -0.5, -0.6)), 0.4, 4, 2, s), 1.4);
            float back = glow(along(p, normalize(float3(0, -0.1, 1)), s.size.y, 6, 2, s), 1.0);
            light = float3(glow(toSun, s.sun.w), open, back);
        }
        sum += through * stop * light;
        through *= 1 - stop;
    }
    // A closed roof has another, thin and bright, above it.
    if (kind == 1 && s.more.x > 0) {
        float3 above = way / way.y * 1.6;
        float fold = 0.88 + 0.5 * softs(float3(above.x, 9, above.z), 1 << 16, 1.1, 4, uint(s.more.z) + 90U);
        sum += through * float3(0.45, 0.8, 1) * saturate(fold) * s.more.x; through = 0;
    }
    out[id.y * uint(s.frame.x) + id.x] = float4(sum, 1 - through);
}
"""
