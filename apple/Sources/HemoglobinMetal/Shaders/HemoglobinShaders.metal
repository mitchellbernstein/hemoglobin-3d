#include <metal_stdlib>
using namespace metal;

struct Vertex3D {
    float4 pos_u;
    float4 norm_v;
    float4 color;
};
static_assert(sizeof(Vertex3D) == 48, "Vertex3D: size");
static_assert(alignof(Vertex3D) == 16, "Vertex3D: align");
static_assert(__builtin_offsetof(Vertex3D, pos_u) == 0, "Vertex3D.pos_u: offset");
static_assert(__builtin_offsetof(Vertex3D, norm_v) == 16, "Vertex3D.norm_v: offset");
static_assert(__builtin_offsetof(Vertex3D, color) == 32, "Vertex3D.color: offset");

struct MeshInstance {
    float4 model_col0;
    float4 model_col1;
    float4 model_col2;
    float4 model_col3;
    float4 albedo_roughness;
    float4 emissive_metallic;
    float4 params;
};
static_assert(sizeof(MeshInstance) == 112, "MeshInstance: size");
static_assert(alignof(MeshInstance) == 16, "MeshInstance: align");
static_assert(__builtin_offsetof(MeshInstance, model_col0) == 0, "MeshInstance.model_col0: offset");
static_assert(__builtin_offsetof(MeshInstance, model_col1) == 16, "MeshInstance.model_col1: offset");
static_assert(__builtin_offsetof(MeshInstance, model_col2) == 32, "MeshInstance.model_col2: offset");
static_assert(__builtin_offsetof(MeshInstance, model_col3) == 48, "MeshInstance.model_col3: offset");
static_assert(__builtin_offsetof(MeshInstance, albedo_roughness) == 64, "MeshInstance.albedo_roughness: offset");
static_assert(__builtin_offsetof(MeshInstance, emissive_metallic) == 80, "MeshInstance.emissive_metallic: offset");
static_assert(__builtin_offsetof(MeshInstance, params) == 96, "MeshInstance.params: offset");

struct GrassInstance {
    float4 pos_scale;
    float4 dir_phase_kind;
};
static_assert(sizeof(GrassInstance) == 32, "GrassInstance: size");
static_assert(alignof(GrassInstance) == 16, "GrassInstance: align");
static_assert(__builtin_offsetof(GrassInstance, pos_scale) == 0, "GrassInstance.pos_scale: offset");
static_assert(__builtin_offsetof(GrassInstance, dir_phase_kind) == 16, "GrassInstance.dir_phase_kind: offset");

struct PointLight {
    float4 pos_radius;
    float4 color_intensity;
};
static_assert(sizeof(PointLight) == 32, "PointLight: size");
static_assert(alignof(PointLight) == 16, "PointLight: align");
static_assert(__builtin_offsetof(PointLight, pos_radius) == 0, "PointLight.pos_radius: offset");
static_assert(__builtin_offsetof(PointLight, color_intensity) == 16, "PointLight.color_intensity: offset");

struct FrameUniforms {
    float4 vp_col0;
    float4 vp_col1;
    float4 vp_col2;
    float4 vp_col3;
    float4 inv_vp_col0;
    float4 inv_vp_col1;
    float4 inv_vp_col2;
    float4 inv_vp_col3;
    float4 camera_pos_time;
    float4 sun_dir_intensity;
    float4 sky_zenith_fog;
    float4 sky_horizon_bloom;
    float4 ground_ambient_exposure;
    float4 viewport_wind;
    float4 fog_color_near;
    float4 bloom_tint_far;
    float4 cursor_world_radius;
    float4 cloud_pull_pos_morph;
};
static_assert(sizeof(FrameUniforms) == 288, "FrameUniforms: size");
static_assert(alignof(FrameUniforms) == 16, "FrameUniforms: align");
static_assert(__builtin_offsetof(FrameUniforms, vp_col0) == 0, "FrameUniforms.vp_col0: offset");
static_assert(__builtin_offsetof(FrameUniforms, vp_col1) == 16, "FrameUniforms.vp_col1: offset");
static_assert(__builtin_offsetof(FrameUniforms, vp_col2) == 32, "FrameUniforms.vp_col2: offset");
static_assert(__builtin_offsetof(FrameUniforms, vp_col3) == 48, "FrameUniforms.vp_col3: offset");
static_assert(__builtin_offsetof(FrameUniforms, inv_vp_col0) == 64, "FrameUniforms.inv_vp_col0: offset");
static_assert(__builtin_offsetof(FrameUniforms, inv_vp_col1) == 80, "FrameUniforms.inv_vp_col1: offset");
static_assert(__builtin_offsetof(FrameUniforms, inv_vp_col2) == 96, "FrameUniforms.inv_vp_col2: offset");
static_assert(__builtin_offsetof(FrameUniforms, inv_vp_col3) == 112, "FrameUniforms.inv_vp_col3: offset");
static_assert(__builtin_offsetof(FrameUniforms, camera_pos_time) == 128, "FrameUniforms.camera_pos_time: offset");
static_assert(__builtin_offsetof(FrameUniforms, sun_dir_intensity) == 144, "FrameUniforms.sun_dir_intensity: offset");
static_assert(__builtin_offsetof(FrameUniforms, sky_zenith_fog) == 160, "FrameUniforms.sky_zenith_fog: offset");
static_assert(__builtin_offsetof(FrameUniforms, sky_horizon_bloom) == 176, "FrameUniforms.sky_horizon_bloom: offset");
static_assert(__builtin_offsetof(FrameUniforms, ground_ambient_exposure) == 192, "FrameUniforms.ground_ambient_exposure: offset");
static_assert(__builtin_offsetof(FrameUniforms, viewport_wind) == 208, "FrameUniforms.viewport_wind: offset");
static_assert(__builtin_offsetof(FrameUniforms, fog_color_near) == 224, "FrameUniforms.fog_color_near: offset");
static_assert(__builtin_offsetof(FrameUniforms, bloom_tint_far) == 240, "FrameUniforms.bloom_tint_far: offset");
static_assert(__builtin_offsetof(FrameUniforms, cursor_world_radius) == 256, "FrameUniforms.cursor_world_radius: offset");
static_assert(__builtin_offsetof(FrameUniforms, cloud_pull_pos_morph) == 272, "FrameUniforms.cloud_pull_pos_morph: offset");

struct DrawCommand {
    uint mesh_id;
    uint pipeline_kind;
    uint first_index;
    uint index_count;
    uint first_instance;
    uint instance_count;
    int base_vertex;
    uint sort_key;
};
static_assert(sizeof(DrawCommand) == 32, "DrawCommand: size");
static_assert(alignof(DrawCommand) == 4, "DrawCommand: align");
static_assert(__builtin_offsetof(DrawCommand, mesh_id) == 0, "DrawCommand.mesh_id: offset");
static_assert(__builtin_offsetof(DrawCommand, pipeline_kind) == 4, "DrawCommand.pipeline_kind: offset");
static_assert(__builtin_offsetof(DrawCommand, first_index) == 8, "DrawCommand.first_index: offset");
static_assert(__builtin_offsetof(DrawCommand, index_count) == 12, "DrawCommand.index_count: offset");
static_assert(__builtin_offsetof(DrawCommand, first_instance) == 16, "DrawCommand.first_instance: offset");
static_assert(__builtin_offsetof(DrawCommand, instance_count) == 20, "DrawCommand.instance_count: offset");
static_assert(__builtin_offsetof(DrawCommand, base_vertex) == 24, "DrawCommand.base_vertex: offset");
static_assert(__builtin_offsetof(DrawCommand, sort_key) == 28, "DrawCommand.sort_key: offset");

struct ScreenAnchor {
    uint entity_id;
    uint visible;
    float screen_x;
    float screen_y;
    float ndc_depth;
    float talking_weight;
    uint color_rgba;
    uint archetype;
};
static_assert(sizeof(ScreenAnchor) == 32, "ScreenAnchor: size");
static_assert(alignof(ScreenAnchor) == 4, "ScreenAnchor: align");
static_assert(__builtin_offsetof(ScreenAnchor, entity_id) == 0, "ScreenAnchor.entity_id: offset");
static_assert(__builtin_offsetof(ScreenAnchor, visible) == 4, "ScreenAnchor.visible: offset");
static_assert(__builtin_offsetof(ScreenAnchor, screen_x) == 8, "ScreenAnchor.screen_x: offset");
static_assert(__builtin_offsetof(ScreenAnchor, screen_y) == 12, "ScreenAnchor.screen_y: offset");
static_assert(__builtin_offsetof(ScreenAnchor, ndc_depth) == 16, "ScreenAnchor.ndc_depth: offset");
static_assert(__builtin_offsetof(ScreenAnchor, talking_weight) == 20, "ScreenAnchor.talking_weight: offset");
static_assert(__builtin_offsetof(ScreenAnchor, color_rgba) == 24, "ScreenAnchor.color_rgba: offset");
static_assert(__builtin_offsetof(ScreenAnchor, archetype) == 28, "ScreenAnchor.archetype: offset");

struct EngineStats {
    uint frame_index;
    uint total_entities;
    uint visible_entities;
    uint culled_entities;
    uint grass_total;
    uint grass_visible;
    uint flower_visible;
    uint draw_calls;
    uint triangle_count;
    uint light_count;
    uint step_time_ns;
    uint encode_time_ns;
};
static_assert(sizeof(EngineStats) == 48, "EngineStats: size");
static_assert(alignof(EngineStats) == 4, "EngineStats: align");
static_assert(__builtin_offsetof(EngineStats, frame_index) == 0, "EngineStats.frame_index: offset");
static_assert(__builtin_offsetof(EngineStats, total_entities) == 4, "EngineStats.total_entities: offset");
static_assert(__builtin_offsetof(EngineStats, visible_entities) == 8, "EngineStats.visible_entities: offset");
static_assert(__builtin_offsetof(EngineStats, culled_entities) == 12, "EngineStats.culled_entities: offset");
static_assert(__builtin_offsetof(EngineStats, grass_total) == 16, "EngineStats.grass_total: offset");
static_assert(__builtin_offsetof(EngineStats, grass_visible) == 20, "EngineStats.grass_visible: offset");
static_assert(__builtin_offsetof(EngineStats, flower_visible) == 24, "EngineStats.flower_visible: offset");
static_assert(__builtin_offsetof(EngineStats, draw_calls) == 28, "EngineStats.draw_calls: offset");
static_assert(__builtin_offsetof(EngineStats, triangle_count) == 32, "EngineStats.triangle_count: offset");
static_assert(__builtin_offsetof(EngineStats, light_count) == 36, "EngineStats.light_count: offset");
static_assert(__builtin_offsetof(EngineStats, step_time_ns) == 40, "EngineStats.step_time_ns: offset");
static_assert(__builtin_offsetof(EngineStats, encode_time_ns) == 44, "EngineStats.encode_time_ns: offset");


// ============================================================================
// Hemoglobin-3D v8 Metal 3.1 Shaders
// Directional 2048px PCF Shadow Map + Botanical Leaf Cards + 4-Octave Cumulus
// + 4-Knot Elastic Drag + Halton TAA + Dual-Kawase Bloom + Hex Bokeh + Shafts + AgX
// ============================================================================

constant float BEND_X_MIN = -10.5f;
constant float BEND_X_SPAN = 21.0f;
constant float BEND_Z_MIN = -9.5f;
constant float BEND_Z_SPAN = 18.0f;

constant float3 CLOUD_ORIGIN = float3(0.0f, 26.0f, -98.0f);
constant float3 CLOUD_SPAN = float3(196.0f, 38.0f, 66.0f);
constant float3 SUN_DIRECT = float3(3.45f, 2.55f, 1.72f);
constant float3 SKY_BELOW = float3(0.18f, 0.30f, 0.48f);

constexpr sampler linearClampSampler(
    coord::normalized,
    address::clamp_to_edge,
    filter::linear
);

constexpr sampler nearestClampSampler(
    coord::normalized,
    address::clamp_to_edge,
    filter::nearest
);

constexpr sampler shadowSampler(
    coord::normalized,
    address::clamp_to_edge,
    filter::linear,
    compare_func::less_equal
);

constexpr sampler linearRepeatSampler3D(
    coord::normalized,
    address::repeat,
    filter::linear,
    mip_filter::linear
);

constexpr sampler linearClampSampler3D(
    coord::normalized,
    address::clamp_to_edge,
    filter::linear,
    mip_filter::linear
);

struct PostParams {
    float4 values;
};

struct PostExtra {
    float4 prev_vp_col0;
    float4 prev_vp_col1;
    float4 prev_vp_col2;
    float4 prev_vp_col3;
    float4 curr_inv_vp_col0;
    float4 curr_inv_vp_col1;
    float4 curr_inv_vp_col2;
    float4 curr_inv_vp_col3;
    float4 jitter_reset;
    float4 sun_uv_info;
};

struct SceneMRTOut {
    float4 color [[color(0)]];
    // rgb = emissive energy routed to bloom; a = eye pupil protection mask (1.0 = protect).
    float4 emissiveAndEyeMask [[color(1)]];
};

// MARK: - Math & Noise Helpers (Safe-Math Friendly)

static inline float3 safeNormalize(float3 v) {
    float lenSq = dot(v, v);
    return v * rsqrt(max(lenSq, 1.0e-10f));
}

static inline float2 safeNormalize2(float2 v) {
    float lenSq = dot(v, v);
    return v * rsqrt(max(lenSq, 1.0e-10f));
}

static inline float safePow(float base, float exponent) {
    return pow(max(base, 1.0e-5f), exponent);
}

static inline float4x4 makeVP(constant FrameUniforms& u) {
    return float4x4(u.vp_col0, u.vp_col1, u.vp_col2, u.vp_col3);
}

static inline float4x4 makeInvVP(constant FrameUniforms& u) {
    return float4x4(u.inv_vp_col0, u.inv_vp_col1, u.inv_vp_col2, u.inv_vp_col3);
}

static inline float4x4 makeModel(MeshInstance inst) {
    return float4x4(inst.model_col0, inst.model_col1, inst.model_col2, inst.model_col3);
}

static inline float3 transformNormalSafe(MeshInstance inst, float3 n) {
    float3 c0 = inst.model_col0.xyz;
    float3 c1 = inst.model_col1.xyz;
    float3 c2 = inst.model_col2.xyz;
    float3 r0 = cross(c1, c2);
    float3 r1 = cross(c2, c0);
    float3 r2 = cross(c0, c1);
    float det = dot(c0, r0);
    float sign = (det >= 0.0f) ? 1.0f : -1.0f;
    float3 transformed = r0 * n.x + r1 * n.y + r2 * n.z;
    return safeNormalize(transformed * sign);
}

static inline float hash21(float2 p) {
    float3 p3 = fract(float3(p.xyx) * 0.1031f);
    p3 += dot(p3, p3.yzx + 33.33f);
    return fract((p3.x + p3.y) * p3.z);
}

static inline float2 hash22(float2 p) {
    float3 p3 = fract(float3(p.x, p.y, p.x) * float3(0.1031f, 0.1030f, 0.0973f));
    p3 += dot(p3, p3.yzx + 33.33f);
    return fract((p3.xx + p3.yz) * p3.zy) * 2.0f - 1.0f;
}

static inline float gradNoise2(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u2 = f * f * f * (f * (f * 6.0f - 15.0f) + 10.0f);
    float g00 = dot(hash22(i + float2(0.0f, 0.0f)), f - float2(0.0f, 0.0f));
    float g10 = dot(hash22(i + float2(1.0f, 0.0f)), f - float2(1.0f, 0.0f));
    float g01 = dot(hash22(i + float2(0.0f, 1.0f)), f - float2(0.0f, 1.0f));
    float g11 = dot(hash22(i + float2(1.0f, 1.0f)), f - float2(1.0f, 1.0f));
    return mix(mix(g00, g10, u2.x), mix(g01, g11, u2.x), u2.y) * 0.5f + 0.5f;
}

static inline float valueNoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u = f * f * (3.0f - 2.0f * f);
    float a = hash21(i + float2(0.0f, 0.0f));
    float b = hash21(i + float2(1.0f, 0.0f));
    float c = hash21(i + float2(0.0f, 1.0f));
    float d = hash21(i + float2(1.0f, 1.0f));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

static inline float hash31(float3 p) {
    p = fract(p * 0.1031f);
    p += dot(p, p.zyx + 31.32f);
    return fract((p.x + p.y) * p.z);
}

static inline float valueNoise3D(float3 x) {
    float3 i = floor(x);
    float3 f = fract(x);
    float3 u = f * f * (3.0f - 2.0f * f);
    return mix(
        mix(mix(hash31(i + float3(0,0,0)), hash31(i + float3(1,0,0)), u.x),
            mix(hash31(i + float3(0,1,0)), hash31(i + float3(1,1,0)), u.x), u.y),
        mix(mix(hash31(i + float3(0,0,1)), hash31(i + float3(1,0,1)), u.x),
            mix(hash31(i + float3(0,1,1)), hash31(i + float3(1,1,1)), u.x), u.y),
        u.z
    );
}

static inline float fbm3(float3 p) {
    float sum = 0.0f;
    float amp = 0.54f;
    for (int i = 0; i < 3; ++i) {
        sum += amp * valueNoise3D(p);
        p = p * 2.04f + float3(7.1f, 3.7f, 11.3f);
        amp *= 0.48f;
    }
    return sum;
}

static inline float ignJitter(float2 px) {
    return fract(52.9829189f * fract(dot(px, float2(0.06711056f, 0.00583715f))));
}

static inline float cloudShadow(float2 xz, float time) {
    float2 uv = xz * 0.056f + float2(time * 0.020f, time * 0.009f);
    float n = gradNoise2(uv) * 0.62f + gradNoise2(uv * 2.15f + float2(4.3f, -2.1f)) * 0.38f;
    return mix(0.58f, 1.0f, smoothstep(0.30f, 0.72f, n));
}

static inline float evalWindGust(float2 xz, float timeSec, float wind) {
    float warp = gradNoise2(xz * 0.04f) * 2.2f;
    float wave = sin(dot(xz, float2(0.76f, 0.65f)) * 0.14f - timeSec * 1.45f + warp);
    return safePow(wave * 0.5f + 0.5f, 2.6f) * wind;
}

static inline float3 sunLightCoords(float3 worldP, float3 sunDir) {
    float3 l = safeNormalize(sunDir);
    float3 c = float3(0.0f, 2.0f, -10.0f);
    float3 upRef = (abs(l.y) > 0.95f) ? float3(0.0f, 0.0f, 1.0f) : float3(0.0f, 1.0f, 0.0f);
    float3 xAx = safeNormalize(cross(upRef, l));
    float3 yAx = cross(l, xAx);
    float3 d = worldP - c;
    return float3(dot(d, xAx) / 34.0f, dot(d, yAx) / 32.0f, (75.0f - dot(d, l)) / 150.0f);
}

static inline float sampleSunShadow4(
    depth2d<float, access::sample> shadowTex,
    float3 worldP, float3 worldN, float3 sunDir
) {
    float3 l = safeNormalize(sunDir);
    float3 pB = worldP + worldN * 0.08f + l * 0.06f;
    float3 sc = sunLightCoords(pB, l);
    float2 uv = float2(sc.x * 0.5f + 0.5f, 0.5f - sc.y * 0.5f);
    float refZ = clamp(sc.z - 0.0014f, 0.0f, 1.0f);
    float edge = max(abs(uv.x - 0.5f), abs(uv.y - 0.5f)) * 2.0f;
    float borderFade = smoothstep(0.88f, 1.0f, max(edge, abs(sc.z - 0.5f) * 2.0f));
    float rad = 2.0f / 2048.0f;
    float2 o0 = float2(0.707f, 0.707f) * rad;
    float2 o1 = float2(-0.707f, 0.707f) * rad;
    float sh0 = shadowTex.sample_compare(shadowSampler, clamp(uv + o0, float2(0.001f), float2(0.999f)), refZ, level(0.0f));
    float sh1 = shadowTex.sample_compare(shadowSampler, clamp(uv - o0, float2(0.001f), float2(0.999f)), refZ, level(0.0f));
    float sh2 = shadowTex.sample_compare(shadowSampler, clamp(uv + o1, float2(0.001f), float2(0.999f)), refZ, level(0.0f));
    float sh3 = shadowTex.sample_compare(shadowSampler, clamp(uv - o1, float2(0.001f), float2(0.999f)), refZ, level(0.0f));
    float mapSh = (sh0 + sh1 + sh2 + sh3) * 0.25f;
    return mix(mix(0.24f, 1.0f, mapSh), 1.0f, borderFade);
}

static inline float sampleSunShadow12(
    depth2d<float, access::sample> shadowTex,
    float3 worldP, float3 worldN, float3 sunDir, float2 px
) {
    float3 l = safeNormalize(sunDir);
    float3 pB = worldP + worldN * 0.08f + l * 0.06f;
    float3 sc = sunLightCoords(pB, l);
    float2 uv = float2(sc.x * 0.5f + 0.5f, 0.5f - sc.y * 0.5f);
    float refZ = clamp(sc.z - 0.0014f, 0.0f, 1.0f);
    float edge = max(abs(uv.x - 0.5f), abs(uv.y - 0.5f)) * 2.0f;
    float borderFade = smoothstep(0.88f, 1.0f, max(edge, abs(sc.z - 0.5f) * 2.0f));
    float rot = ignJitter(px) * 6.2831853f;
    float rad = 2.4f / 2048.0f;
    float acc = 0.0f;
    for (int i = 0; i < 12; ++i) {
        float fi = float(i) + 0.5f;
        float r = sqrt(fi / 12.0f) * rad;
        float ang = fi * 2.39996323f + rot;
        float2 suv = clamp(uv + float2(cos(ang), sin(ang)) * r, float2(0.001f), float2(0.999f));
        acc += shadowTex.sample_compare(shadowSampler, suv, refZ, level(0.0f));
    }
    return mix(mix(0.22f, 1.0f, acc / 12.0f), 1.0f, borderFade);
}

static inline float leafOvalSdf(float2 p, float2 center, float rot, float rx, float ry) {
    float2 d = p - center;
    float c = cos(rot);
    float s = sin(rot);
    float2 q = float2(d.x * c - d.y * s, d.x * s + d.y * c);
    float taper = clamp(1.0f - max(q.y / max(ry, 1.0e-4f), 0.0f) * 0.35f, 0.55f, 1.0f);
    float2 lq = float2(q.x / max(rx * taper, 1.0e-4f), q.y / max(ry, 1.0e-4f));
    float ang = atan2(lq.y, lq.x);
    return 1.0f - length(lq) + 0.12f * sin(ang * 7.0f);
}

static inline float2 evalFoliageAlpha(float2 uv, float hueVar, float matId) {
    if (matId >= 2.5f) {
        float2 q = float2(uv.x * 2.0f - 1.0f, uv.y);
        float envW = mix(0.92f, 0.08f, safePow(q.y, 0.9f));
        float needles = abs(sin(q.y * 19.0f - abs(q.x) * 9.5f + hueVar * 6.0f));
        float edge = envW * (0.64f + 0.36f * needles) - abs(q.x);
        float spine = 0.08f - abs(q.x) * (1.0f - q.y * 0.3f);
        float mask = smoothstep(-0.02f, 0.04f, max(edge, spine)) * smoothstep(0.0f, 0.06f, q.y) * smoothstep(1.0f, 0.92f, q.y);
        float shade = clamp(0.42f + 0.42f * q.y + 0.24f * (abs(q.x) / max(envW, 0.15f)), 0.35f, 1.12f);
        return float2(mask, shade);
    }
    float2 q0 = uv * 2.0f - float2(1.0f);
    float cr = cos(hueVar * 6.2831853f);
    float sr = sin(hueVar * 6.2831853f);
    float2 q = float2(q0.x * cr - q0.y * sr, q0.x * sr + q0.y * cr);
    float best = 0.055f - abs(q.x + sin(q.y * 3.0f) * 0.04f) - max(abs(q.y) - 0.56f, 0.0f) * 4.0f;
    float shade = 0.55f;
    float d = leafOvalSdf(q, float2(0.0f, 0.42f), 0.0f, 0.24f, 0.42f);
    if (d > best) { best = d; shade = 1.02f; }
    d = leafOvalSdf(q, float2(-0.34f, 0.20f), 0.72f, 0.23f, 0.36f);
    if (d > best) { best = d; shade = 0.88f; }
    d = leafOvalSdf(q, float2(0.34f, 0.20f), -0.72f, 0.23f, 0.36f);
    if (d > best) { best = d; shade = 0.96f; }
    d = leafOvalSdf(q, float2(-0.42f, -0.14f), 1.05f, 0.22f, 0.34f);
    if (d > best) { best = d; shade = 0.74f; }
    d = leafOvalSdf(q, float2(0.42f, -0.14f), -1.05f, 0.22f, 0.34f);
    if (d > best) { best = d; shade = 0.84f; }
    d = leafOvalSdf(q, float2(-0.24f, -0.46f), 0.85f, 0.20f, 0.30f);
    if (d > best) { best = d; shade = 0.64f; }
    d = leafOvalSdf(q, float2(0.24f, -0.46f), -0.85f, 0.20f, 0.30f);
    if (d > best) { best = d; shade = 0.70f; }
    return float2((best > 0.0f) ? 1.0f : 0.0f, shade);
}

static inline float approxValleyHeight(float2 xz) {
    float r = length(xz);
    float flank = smoothstep(18.0f, 62.0f, abs(xz.x)) * (6.0f + 18.0f * smoothstep(46.0f, 125.0f, r));
    float passDip = 1.0f - 0.56f * exp(-(xz.x * xz.x) * 0.00055f);
    float ring = smoothstep(44.0f, 145.0f, r) * (20.0f + 14.0f * gradNoise2(xz * 0.015f)) * passDip;
    return flank + ring;
}

static inline float3 displaceTreeVertex(float3 wpIn, float swayW, float phase, float matId, float t, float wind) {
    float3 wp = wpIn;
    if (matId >= 0.5f) {
        float gust = evalWindGust(wp.xz, t, wind);
        float ph = (matId >= 1.5f) ? (wp.x * 0.23f + wp.z * 0.19f) : phase;
        float sway = (sin(t * 1.15f + ph) * 0.18f + cos(t * 0.65f + wp.x * 0.08f) * 0.12f + gust * 0.28f) * swayW * swayW * wind;
        wp.x += sway;
        wp.z += sway * 0.52f;
        if (matId >= 1.5f) {
            float flutter = (sin(t * 3.2f + wp.x * 1.7f + wp.y * 1.4f) * 0.048f + cos(t * 2.4f + wp.z * 2.1f) * 0.032f) * (0.6f + 0.7f * gust) * swayW;
            wp.x += flutter;
            wp.y += flutter * 0.45f;
            wp.z -= flutter * 0.62f;
        }
    }
    return wp;
}

static inline float evalSunShadow(const device PointLight* lights, uint lightCount, float3 worldP, float3 sunDir) {
    float minShadow = 1.0f;
    uint cnt = min(lightCount, 16u);
    for (uint i = 0u; i < cnt; ++i) {
        float3 oc = lights[i].pos_radius.xyz - worldP;
        float t = dot(oc, sunDir);
        if (t > 0.02f) {
            float3 perp = oc - sunDir * t;
            float d = length(perp);
            float sh = smoothstep(0.26f, 0.62f, d);
            minShadow = min(minShadow, sh);
        }
    }
    return mix(0.22f, 1.0f, minShadow);
}

static inline float3 evalPointLightsShadowed(
    const device PointLight* lights,
    uint lightCount,
    float3 worldPos,
    float3 worldNormal,
    float upBoost
) {
    float3 acc = float3(0.0f);
    uint cnt = min(lightCount, 16u);
    for (uint i = 0u; i < cnt; ++i) {
        PointLight pl = lights[i];
        float3 delta = pl.pos_radius.xyz - worldPos;
        float radius = max(pl.pos_radius.w, 0.1f);
        float d2 = dot(delta, delta);
        if (d2 < radius * radius * 2.4f) {
            float dist = sqrt(d2 + 0.06f);
            float fall = clamp(1.0f - dist / (radius * 1.32f), 0.0f, 1.0f);
            float att = (fall * fall) / (0.44f + d2 * 1.18f);
            float3 ldir = delta / dist;

            float occ = 1.0f;
            for (uint j = 0u; j < cnt; ++j) {
                if (j == i) continue;
                float3 oc = lights[j].pos_radius.xyz - worldPos;
                float t = dot(oc, ldir);
                if (t > 0.05f && t < dist - 0.18f) {
                    float dPerp = length(oc - ldir * t);
                    occ = min(occ, smoothstep(0.22f, 0.56f, dPerp));
                }
            }
            occ = mix(0.12f, 1.0f, occ);

            float ndl = clamp(dot(worldNormal, ldir), 0.0f, 1.0f);
            float wrap = clamp(ndl * 0.72f + upBoost, 0.0f, 1.0f);
            float intensity = pl.color_intensity.w * att * wrap * occ;
            acc += pow(max(pl.color_intensity.rgb, float3(1.0e-5f)), float3(2.15f)) * intensity;
        }
    }
    return acc;
}

static inline float evalContactAO(const device PointLight* lights, uint lightCount, float2 xz) {
    float ao = 1.0f;
    uint clampedCount = min(lightCount, 16u);
    for (uint i = 0u; i < clampedCount; ++i) {
        float2 d = xz - lights[i].pos_radius.xz;
        float dist2 = dot(d, d);
        ao *= mix(0.28f, 1.0f, smoothstep(0.05f, 0.84f, dist2));
    }
    return ao;
}

static inline float lumaHdr(float3 c) {
    return dot(max(c, float3(0.0f)), float3(0.2126f, 0.7152f, 0.0722f));
}

static inline float3 rgbToYCoCg(float3 c) {
    return float3(
        dot(c, float3(0.25f, 0.5f, 0.25f)),
        dot(c, float3(0.5f, 0.0f, -0.5f)),
        dot(c, float3(-0.25f, 0.5f, -0.25f))
    );
}

static inline float3 ycocgToRgb(float3 c) {
    return max(float3(c.x + c.y - c.z, c.x + c.z, c.x - c.y - c.z), float3(0.0f));
}

static inline float3 agxContrastPoly(float3 x) {
    float3 x2 = x * x;
    float3 x4 = x2 * x2;
    return 15.5f * x4 * x2 - 40.14f * x4 * x + 31.96f * x4 - 6.868f * x2 * x + 0.4298f * x2 + 0.1191f * x - 0.00232f;
}

static inline float3 agxPunchy(float3 colorIn) {
    const float3x3 inset = float3x3(
        float3(0.842479062253094f, 0.0423282422610123f, 0.0423756549057051f),
        float3(0.0784335999999992f, 0.878468636469772f, 0.0784336f),
        float3(0.0792237451477643f, 0.0791661274605434f, 0.879142973793104f)
    );
    const float3x3 outset = float3x3(
        float3(1.19687900512017f, -0.0528968517574562f, -0.0529716355144438f),
        float3(-0.0980208811401368f, 1.15190312990417f, -0.0980434501171241f),
        float3(-0.0990297440797205f, -0.0989611768448433f, 1.15107367264116f)
    );
    float3 val = max(inset * clamp(colorIn * 1.24f, float3(0.0f), float3(100.0f)), float3(1.0e-10f));
    val = clamp((log2(val) - (-12.47393f)) / (4.026069f - (-12.47393f)), float3(0.0f), float3(1.0f));
    val = agxContrastPoly(val);
    val = max(outset * val, float3(0.0f));
    // Display-referred Punchy look -> return linear for bgra8Unorm_srgb swapchain encoding.
    float lum = dot(val, float3(0.2126f, 0.7152f, 0.0722f));
    val = max(mix(float3(lum), pow(max(val, float3(1.0e-5f)), float3(1.18f)), 1.28f), float3(0.0f));
    return clamp(pow(max(val, float3(1.0e-5f)), float3(2.2f)), float3(0.0f), float3(1.0f));
}

static inline float hgPhase(float mu, float g) {
    float g2 = g * g;
    float denom = max(1.0f + g2 - 2.0f * g * mu, 0.02f);
    return (1.0f - g2) / (4.0f * 3.14159265f * denom * sqrt(denom));
}

static inline float3 computeSkyAir(float3 rayDir, float3 sunDir, float3 zenith, float3 horizonIn) {
    float3 rd = safeNormalize(rayDir);
    float mu = clamp(dot(rd, sunDir), -1.0f, 1.0f);
    float y = rd.y + 0.025f;
    float fall = sqrt(0.0018f + y * y);
    float3 azureMid = mix(zenith * 1.25f + float3(0.04f, 0.16f, 0.26f), float3(0.20f, 0.50f, 0.92f), 0.55f);
    float3 sunHorizon = horizonIn * float3(1.06f, 0.98f, 0.88f);
    float3 antiHorizon = mix(float3(0.46f, 0.62f, 0.90f), horizonIn * float3(0.86f, 0.88f, 0.95f), 0.45f);
    float3 horizon = mix(antiHorizon, sunHorizon, smoothstep(-0.35f, 0.85f, mu));

    float band = exp(-6.0f * fall);
    float3 upper = mix(zenith, azureMid, exp(-2.2f * max(y, 0.0f)));
    float3 high = mix(upper, horizon, band);
    float3 low = mix(SKY_BELOW, horizon, exp(-5.0f * fall));
    float3 air = mix(low, high, smoothstep(-0.08f, 0.05f, y));

    float a = max(0.0f, 1.0f - mu);
    air += SUN_DIRECT * (0.040f * exp(-3.8f * a) + 0.16f * exp(-22.0f * a));
    air += float3(0.22f, 0.16f, 0.09f) * (exp(-16.0f * abs(y)) * smoothstep(-0.15f, 0.9f, mu) * 0.26f);
    return max(air, float3(0.0f));
}

static inline float4 evalAerialHaze(float dist, float worldY, float3 rd, float3 sunDir, float3 air) {
    float dEff = max(dist - 38.0f, 0.0f);
    float aerial = 1.0f - exp(-dEff * 0.0038f);
    float mistDist = smoothstep(82.0f, 195.0f, dist);
    float valleyMist = exp(-max(worldY + 0.4f, 0.0f) * 0.16f) * mistDist * 0.20f;
    float hazeAmt = clamp(aerial * 0.72f + valleyMist, 0.0f, 0.60f);
    float sunDot = clamp(dot(rd, sunDir), 0.0f, 1.0f);
    float sunGlow = safePow(sunDot, 3.2f) * 0.30f;
    float3 hazeCol = mix(float3(0.26f, 0.50f, 0.88f), air * 0.98f + float3(0.04f, 0.05f, 0.05f), sunGlow + 0.16f);
    return float4(hazeCol, hazeAmt);
}

static inline float4 hoverCloudCenter(uint idx, float timeSec) {
    float3 base = float3(-46.0f, 17.5f, -70.0f);
    float rx = 12.8f;
    float ph = 0.4f;
    if (idx == 1u) { base = float3(48.0f, 16.8f, -68.0f); rx = 12.2f; ph = 1.3f; }
    else if (idx == 2u) { base = float3(-24.5f, 16.0f, -62.0f); rx = 12.6f; ph = 2.2f; }
    else if (idx == 3u) { base = float3(27.5f, 15.6f, -60.0f); rx = 12.2f; ph = 3.4f; }
    else if (idx == 4u) { base = float3(0.8f, 11.6f, -46.0f); rx = 9.2f; ph = 4.6f; }
    else if (idx == 5u) { base = float3(4.0f, 17.2f, 60.0f); rx = 13.5f; ph = 5.5f; }
    else if (idx == 6u) { base = float3(-22.0f, 24.5f, -26.0f); rx = 10.0f; ph = 6.3f; }
    else if (idx == 7u) { base = float3(24.0f, 25.5f, -20.0f); rx = 9.8f; ph = 7.2f; }
    else if (idx >= 8u) { base = float3(-1.5f, 28.0f, 8.0f); rx = 12.0f; ph = 8.1f; }
    float dx = sin(timeSec * 0.14f + ph * 1.7f) * 0.85f;
    float dy = sin(timeSec * 0.32f + ph) * 0.30f;
    return float4(base.x + dx, base.y + dy, base.z, rx);
}

static inline float3 hoverCloudRadii(uint idx) {
    if (idx == 0u) return float3(12.8f, 5.9f, 8.2f);
    if (idx == 1u) return float3(12.2f, 5.6f, 7.8f);
    if (idx == 2u) return float3(12.6f, 6.0f, 8.4f);
    if (idx == 3u) return float3(12.2f, 5.8f, 8.2f);
    if (idx == 4u) return float3(9.2f, 4.5f, 6.0f);
    if (idx == 5u) return float3(13.5f, 6.2f, 8.8f);
    if (idx == 6u) return float3(10.0f, 4.2f, 7.0f);
    if (idx == 7u) return float3(9.8f, 4.0f, 6.8f);
    return float3(12.0f, 4.6f, 8.2f);
}

static inline float cloudSmax(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0f) / max(k, 1.0e-4f);
    return max(a, b) + h * h * k * 0.25f;
}

static inline float3 cloudCoord(float3 p) {
    return (p - CLOUD_ORIGIN) / CLOUD_SPAN + float3(0.5f);
}

static inline float cloudCellVal(float4 c) {
    return dot(c.gba, float3(0.64f, 0.265f, 0.095f)) - 0.485f;
}

static inline float cloudMask(float d) {
    return smoothstep(-0.018f, 0.181f, d);
}

static inline float cloudBoundary(texture3d<float, access::sample> cellsTex, float3 p, float d, float time) {
    float3 scroll = float3(-time * 0.004f, -time * 0.002f, time * 0.001f);
    float4 a = cellsTex.sample(linearRepeatSampler3D, p * 0.042f + scroll, level(0.0f));
    float4 b = cellsTex.sample(linearRepeatSampler3D, p * 0.112f + (a.gbr - float3(0.5f)) * 0.065f + scroll * 1.65f, level(0.0f));
    float ripple = 0.26f * cloudCellVal(a) + 0.12f * (a.r - 0.5f) + 0.16f * cloudCellVal(b);
    return d + ripple * 0.96f;
}

static inline float2 intersectAABB(float3 ro, float3 rd, float3 bmin, float3 bmax) {
    float3 safeRd = float3(
        abs(rd.x) < 1.0e-6f ? (rd.x < 0.0f ? -1.0e-6f : 1.0e-6f) : rd.x,
        abs(rd.y) < 1.0e-6f ? (rd.y < 0.0f ? -1.0e-6f : 1.0e-6f) : rd.y,
        abs(rd.z) < 1.0e-6f ? (rd.z < 0.0f ? -1.0e-6f : 1.0e-6f) : rd.z
    );
    float3 invRd = 1.0f / safeRd;
    float3 t0 = (bmin - ro) * invRd;
    float3 t1 = (bmax - ro) * invRd;
    float3 tlo = min(t0, t1);
    float3 thi = max(t0, t1);
    return float2(max(0.0f, max(tlo.x, max(tlo.y, tlo.z))), min(thi.x, min(thi.y, thi.z)));
}

static inline float2 intersectSphere(float3 ro, float3 rd, float3 c, float r) {
    float3 oc = ro - c;
    float b = dot(oc, rd);
    float cq = dot(oc, oc) - r * r;
    float disc = b * b - cq;
    if (disc <= 0.0f) return float2(1.0e9f, -1.0e9f);
    float sq = sqrt(disc);
    return float2(-b - sq, -b + sq);
}

static inline float2 intersectCapsule(float3 ro, float3 rd, float3 pa, float3 pb, float r) {
    float2 iv = intersectSphere(ro, rd, pa, r);
    float2 sb = intersectSphere(ro, rd, pb, r);
    iv = float2(min(iv.x, sb.x), max(iv.y, sb.y));

    float3 ba = pb - pa;
    float3 oa = ro - pa;
    float baba = max(dot(ba, ba), 1.0e-4f);
    float bard = dot(ba, rd);
    float baoa = dot(ba, oa);
    float rdoa = dot(rd, oa);
    float oaoa = dot(oa, oa);
    float a = baba - bard * bard;
    if (a > 1.0e-4f) {
        float b = baba * rdoa - baoa * bard;
        float cq = baba * oaoa - baoa * baoa - r * r * baba;
        float disc = b * b - a * cq;
        if (disc >= 0.0f) {
            float sq = sqrt(disc);
            float tlo = (-b - sq) / a;
            float thi = (-b + sq) / a;
            if (abs(bard) > 1.0e-4f) {
                float ty0 = -baoa / bard;
                float ty1 = (baba - baoa) / bard;
                tlo = max(tlo, min(ty0, ty1));
                thi = min(thi, max(ty0, ty1));
            } else if (baoa < 0.0f || baoa > baba) {
                thi = -1.0e9f;
            }
            if (thi > tlo) {
                iv = float2(min(iv.x, tlo), max(iv.y, thi));
            }
        }
    }
    return float2(max(0.0f, iv.x), iv.y);
}

// MARK: - Pass 0: Crisp Daylight-Golden Sky + Delicate High Cirrus + Solar Corona

struct SkyOut {
    float4 position [[position]];
    float2 ndc;
    float2 uv;
};

vertex SkyOut sky_vs(uint vid [[vertex_id]]) {
    float2 grid = float2(float((vid << 1) & 2u), float(vid & 2u));
    float2 ndc = grid * 2.0f - 1.0f;
    SkyOut out;
    out.position = float4(ndc, 0.99999f, 1.0f);
    out.ndc = ndc;
    out.uv = float2(grid.x, 1.0f - grid.y);
    return out;
}

fragment SceneMRTOut sky_fs(
    SkyOut in [[stage_in]],
    constant FrameUniforms& u [[buffer(1)]],
    texture3d<float, access::sample> cloudCellsTex [[texture(0)]],
    texture3d<float, access::sample> cloudBakeTex [[texture(1)]]
) {
    float4x4 invVP = makeInvVP(u);
    float4 farWorld = invVP * float4(in.ndc, 1.0f, 1.0f);
    float invW = (abs(farWorld.w) > 1.0e-5f) ? (1.0f / farWorld.w) : 1.0f;
    float3 ro = u.camera_pos_time.xyz;
    float3 rd = safeNormalize(farWorld.xyz * invW - ro);
    float time = u.camera_pos_time.w;
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    float mu = clamp(dot(rd, sunDir), -1.0f, 1.0f);
    float a = max(0.0f, 1.0f - mu);

    float3 air = computeSkyAir(rd, sunDir, u.sky_zenith_fog.rgb, u.sky_horizon_bloom.rgb);
    float3 sky = air;
    float3 skyAmb = u.fog_color_near.rgb;

    if (rd.y > -0.02f && mu > 0.35f) {
        float az = atan2(rd.x - sunDir.x * 0.45f, max(rd.y + 0.08f, 0.05f));
        float shafts = safePow(0.5f + 0.5f * sin(az * 13.0f + time * 0.06f), 4.0f)
                     * safePow(0.5f + 0.5f * cos(az * 7.0f - 0.8f), 2.0f);
        float fanEnv = exp(-5.2f * a) * smoothstep(-0.02f, 0.14f, rd.y) * (1.0f - smoothstep(0.32f, 0.85f, rd.y));
        sky += SUN_DIRECT * (shafts * fanEnv * 0.065f);
    }

    if (rd.y > 0.025f) {
        float tDome = 1.0f / (rd.y + 0.16f);
        float3 dUv = float3(rd.x * tDome * 0.24f - time * 0.0028f, rd.z * tDome * 0.18f + time * 0.0008f, 0.34f);
        float4 c0 = cloudCellsTex.sample(linearRepeatSampler3D, dUv, level(0.0f));
        float4 c1 = cloudCellsTex.sample(linearRepeatSampler3D, dUv * 2.35f + (c0.gbr - float3(0.5f)) * 0.18f, level(0.0f));
        float deckRaw = c0.r * 0.56f + cloudCellVal(c0) * 0.24f + c1.r * 0.28f + 0.10f;
        float deckCov = smoothstep(0.52f, 0.84f, deckRaw) * smoothstep(0.025f, 0.20f, rd.y);
        float3 sunUv = dUv + float3(sunDir.x * 0.075f, sunDir.z * 0.075f, 0.0f);
        float4 cs = cloudCellsTex.sample(linearRepeatSampler3D, sunUv, level(0.0f));
        float sunLit = clamp(1.0f - smoothstep(0.42f, 0.82f, cs.r * 0.72f + c0.g * 0.28f) * 0.78f, 0.22f, 1.0f);
        float3 dWarm = float3(1.02f, 0.98f, 0.93f) * (0.78f + 0.22f * smoothstep(-0.1f, 0.88f, mu)) + SUN_DIRECT * (0.14f * sunLit);
        float3 dCool = float3(0.54f, 0.69f, 0.92f) * (0.78f + 0.22f * rd.y);
        float3 deckCol = mix(dCool, dWarm, clamp(sunLit * 0.82f + smoothstep(0.05f, 0.92f, mu) * 0.24f, 0.0f, 1.0f));
        sky = mix(sky, deckCol, deckCov * (0.04f + 0.05f * smoothstep(0.32f, 0.82f, rd.y)));

        float invY = 1.0f / (max(rd.y, 0.0f) + 0.18f);
        float3 cUv = float3(rd.x * invY * 0.36f - time * 0.0020f, rd.z * invY * 0.24f, 0.18f);
        float4 va0 = cloudCellsTex.sample(linearRepeatSampler3D, cUv, level(0.0f));
        float4 va1 = cloudCellsTex.sample(linearRepeatSampler3D, cUv * 2.5f + (va0.rga - float3(0.5f)) * 0.18f, level(0.0f));
        float cirrus = smoothstep(0.52f, 0.84f, va0.r * 0.58f + va1.r * 0.42f) * smoothstep(0.04f, 0.18f, rd.y) * exp(-1.5f * max(rd.y - 0.30f, 0.0f));
        float3 cTint = mix(float3(0.76f, 0.86f, 0.98f), SUN_DIRECT * 0.34f + float3(0.52f, 0.50f, 0.48f), smoothstep(0.10f, 0.92f, mu));
        sky += cTint * (cirrus * 0.14f);
    }

    float rimEnv = exp(-24.0f * abs(rd.y - 0.05f));
    if (rimEnv > 0.02f && rd.y > -0.01f && rd.y < 0.12f) {
        float rAng = atan2(rd.x, rd.z);
        float rn = gradNoise2(float2(rAng * 4.5f + time * 0.005f, rd.y * 14.0f)) * 0.65f
                 + gradNoise2(float2(rAng * 10.5f - time * 0.004f, rd.y * 26.0f)) * 0.35f;
        float rimCov = smoothstep(0.52f, 0.80f, rn) * rimEnv * smoothstep(-0.01f, 0.04f, rd.y);
        float3 rimCol = mix(skyAmb * 0.72f + float3(0.58f, 0.64f, 0.74f), float3(0.98f, 0.94f, 0.88f), smoothstep(-0.2f, 0.85f, mu));
        sky = mix(sky, rimCol, rimCov * 0.34f);
    }

    sky += SUN_DIRECT * (0.34f * exp(-130.0f * a) + 1.35f * exp(-1100.0f * a));
    float disk = smoothstep(0.99945f, 0.99982f, mu);
    sky += SUN_DIRECT * (14.0f * disk);

    float bakeRef = cloudBakeTex.sample(linearClampSampler3D, float3(0.5f, 0.5f, 0.5f), level(0.0f)).r * 0.0f;
    sky += float3(bakeRef);

    SceneMRTOut out;
    out.color = float4(max(sky, float3(0.0f)), 1.0f);
    out.emissiveAndEyeMask = float4(0.0f);
    return out;
}

// MARK: - Pass 0b: Unified 9 Sky-Scale + Overhead Cumulus Clouds & Seamless Elastic Drag

struct LowCloudOut {
    float4 position [[position]];
    float3 worldPos;
    float4 centerR;
    uint cloudIdx [[flat]];
};

vertex LowCloudOut low_cloud_vs(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    constant FrameUniforms& u [[buffer(1)]]
) {
    LowCloudOut out;
    float t = u.camera_pos_time.w;
    float3 camP = u.camera_pos_time.xyz;
    float4 pull = u.cloud_pull_pos_morph;
    bool isRecoil = pull.w >= 20.5f;
    bool hasTether = pull.w > 1.005f && !isRecoil;
    uint activeIdx = hasTether ? uint(clamp(floor((pull.w - 1.0f) * 0.5f), 0.0f, 8.0f)) : 99u;
    uint recoilIdx = isRecoil ? uint(clamp(floor((pull.w - 21.0f) * 0.5f), 0.0f, 8.0f)) : 99u;
    float recoilT = isRecoil ? clamp(pull.w - (21.0f + float(recoilIdx) * 2.0f), 0.0f, 1.0f) : 0.0f;

    float2 quad[6] = {
        float2(-1.0f, -1.0f), float2( 1.0f, -1.0f), float2(-1.0f,  1.0f),
        float2( 1.0f, -1.0f), float2( 1.0f,  1.0f), float2(-1.0f,  1.0f)
    };
    float2 q = quad[vid];

    if (iid < 9u) {
        if (hasTether && iid == activeIdx) {
            out.position = float4(2.0f, 2.0f, 2.0f, 1.0f);
            out.worldPos = float3(0.0f);
            out.centerR = float4(0.0f);
            out.cloudIdx = iid;
            return out;
        }
        float3 c = hoverCloudCenter(iid, t).xyz;
        float3 rads = hoverCloudRadii(iid);
        if (isRecoil && iid == recoilIdx) {
            float el = 1.0f - recoilT;
            float bounce = sin(el * 16.0f) * exp(-el * 3.8f);
            c.y += bounce * 1.45f;
            rads = float3(rads.x * (1.0f - bounce * 0.07f), rads.y * (1.0f + bounce * 0.14f), rads.z * (1.0f - bounce * 0.07f));
        }
        float3 camFwd = safeNormalize(camP - c);
        float3 camRight = safeNormalize(cross(float3(0.0f, 1.0f, 0.0f), camFwd));
        float3 camUp = safeNormalize(cross(camFwd, camRight));
        float3 wp = c + camRight * (q.x * rads.x * 1.56f) + camUp * (q.y * rads.y * 1.72f);
        out.position = makeVP(u) * float4(wp, 1.0f);
        out.worldPos = wp;
        out.centerR = float4(c, float(iid));
        out.cloudIdx = iid;
        return out;
    }

    bool showPuff = (pull.w > 0.01f && pull.w <= 1.005f) || (isRecoil && pull.y > -50.0f);
    if (!hasTether && !showPuff) {
        out.position = float4(2.0f, 2.0f, 2.0f, 1.0f);
        out.worldPos = float3(0.0f);
        out.centerR = float4(0.0f);
        out.cloudIdx = 9u;
        return out;
    }

    float4x4 vp = makeVP(u);
    float4x4 invVP = makeInvVP(u);
    if (hasTether) {
        float3 anchorC = hoverCloudCenter(activeIdx, t).xyz;
        float3 anchorR = hoverCloudRadii(activeIdx);
        float3 bMin = min(anchorC - anchorR * float3(1.56f, 1.62f, 1.56f), pull.xyz - float3(3.2f));
        float3 bMax = max(anchorC + anchorR * float3(1.56f, 1.62f, 1.56f), pull.xyz + float3(3.2f));
        float2 ndcMin = float2(1.0f, 1.0f);
        float2 ndcMax = float2(-1.0f, -1.0f);
        bool anyBehind = false;
        for (uint ci = 0u; ci < 8u; ++ci) {
            float3 corner = float3(
                ((ci & 1u) != 0u) ? bMax.x : bMin.x,
                ((ci & 2u) != 0u) ? bMax.y : bMin.y,
                ((ci & 4u) != 0u) ? bMax.z : bMin.z
            );
            float4 cl = vp * float4(corner, 1.0f);
            if (cl.w <= 0.1f) {
                anyBehind = true;
            } else {
                float2 pNdc = cl.xy / cl.w;
                ndcMin = min(ndcMin, pNdc);
                ndcMax = max(ndcMax, pNdc);
            }
        }
        if (anyBehind) {
            ndcMin = float2(-1.0f, -1.0f);
            ndcMax = float2(1.0f, 1.0f);
        } else {
            ndcMin = clamp(ndcMin - float2(0.02f), float2(-1.0f), float2(1.0f));
            ndcMax = clamp(ndcMax + float2(0.02f), float2(-1.0f), float2(1.0f));
        }
        float2 ndcXy = mix(ndcMin, ndcMax, q * 0.5f + float2(0.5f));
        float3 toCamTip = safeNormalize(camP - pull.xyz);
        float4 tipCl = vp * float4(pull.xyz + toCamTip * 1.4f, 1.0f);
        float ndcZ = clamp(tipCl.z / max(tipCl.w, 1.0e-4f), 0.0f, 0.9998f);
        float4 wf = invVP * float4(ndcXy, 1.0f, 1.0f);
        out.position = float4(ndcXy, ndcZ, 1.0f);
        out.worldPos = wf.xyz / max(wf.w, 1.0e-5f);
        out.centerR = float4(anchorC, pull.w);
        out.cloudIdx = 9u;
        return out;
    }

    float puffHalf = isRecoil ? 2.5f : 2.2f;
    float3 camFwd = safeNormalize(camP - pull.xyz);
    float3 camRight = safeNormalize(cross(float3(0.0f, 1.0f, 0.0f), camFwd));
    float3 camUp = safeNormalize(cross(camFwd, camRight));
    float3 wp = pull.xyz + camRight * (q.x * puffHalf) + camUp * (q.y * puffHalf);
    out.position = vp * float4(wp, 1.0f);
    out.worldPos = wp;
    out.centerR = float4(pull.xyz, pull.w);
    out.cloudIdx = 9u;
    return out;
}

static inline float evalLowPuffSdf(float3 p, float3 c, float3 rads, uint idx, float3 pullTip, float pullAmt) {
    float3 q = (p - c) / rads;
    if (pullAmt > 0.001f) {
        float belly = smoothstep(0.35f, -0.82f, q.y) * smoothstep(1.35f, 0.0f, length(q.xz));
        float3 tug = clamp((pullTip - c) * float3(0.10f, 0.14f, 0.10f), float3(-0.34f), float3(0.34f));
        q -= tug * (belly * pullAmt);
    }
    float fi = float(idx);
    float s1 = sin(fi * 2.15f + 0.5f);
    float s2 = cos(fi * 1.63f);
    float d0 = 0.98f - length((q - float3(0.0f, -0.26f, 0.0f)) * float3(0.84f, 1.54f, 0.98f));
    float d1 = 0.92f - length((q - float3(s1 * 0.14f, 0.24f, 0.04f)) * float3(1.18f, 1.02f, 1.12f));
    float d2 = 0.82f - length((q - float3(s2 * 0.42f, 0.30f + s1 * 0.08f, -0.06f)) * float3(1.32f, 1.10f, 1.22f));
    float d3 = 0.80f - length((q - float3(-0.56f - s1 * 0.10f, -0.06f, 0.08f)) * float3(1.28f, 1.26f, 1.18f));
    float d4 = 0.78f - length((q - float3(0.58f + s2 * 0.08f, -0.08f, -0.06f)) * float3(1.30f, 1.28f, 1.22f));
    float d5 = 0.68f - length((q - float3(-s2 * 0.80f, -0.20f, -0.10f)) * float3(1.38f, 1.56f, 1.32f));
    float d6 = 0.74f - length((q - float3(-0.18f + s2 * 0.14f, 0.48f, -0.08f)) * float3(1.42f, 1.20f, 1.34f));
    float d7 = 0.66f - length((q - float3(0.76f - s1 * 0.08f, -0.22f, 0.12f)) * float3(1.44f, 1.60f, 1.36f));
    float gBase = cloudSmax(d0, cloudSmax(d3, d4, 0.24f), 0.26f);
    float gTop = cloudSmax(d1, cloudSmax(d2, d6, 0.26f), 0.28f);
    float gWings = cloudSmax(d5, d7, 0.20f);
    return cloudSmax(cloudSmax(gBase, gTop, 0.28f), gWings, 0.24f);
}

static inline float evalCumulusCarve(texture3d<float, access::sample> cellsTex, float3 p, float3 c, float3 rads, uint idx, float t) {
    float fi = float(idx);
    float3 scP = (p - c) / max(rads.y, 1.0f) * 0.42f;
    float3 drift = float3(-t * 0.012f + fi * 1.93f, -t * 0.004f, fi * 0.71f);
    float4 n1 = cellsTex.sample(linearRepeatSampler3D, scP + drift, level(0.0f));
    float4 n2 = cellsTex.sample(linearRepeatSampler3D, scP * 2.66f + (n1.gbr - float3(0.5f)) * 0.14f + drift * 1.5f, level(0.0f));
    float4 n3 = cellsTex.sample(linearRepeatSampler3D, scP * 5.83f + (n2.rbg - float3(0.5f)) * 0.10f - drift * 2.1f, level(0.0f));
    return 0.40f * cloudCellVal(n1) + 0.18f * (n1.r - 0.5f) + 0.28f * cloudCellVal(n2) + 0.16f * cloudCellVal(n3);
}

static inline float evalLowPuffDensity(
    texture3d<float, access::sample> cellsTex,
    float3 p, float3 c, float3 rads, uint idx, float t
) {
    float qY = (p.y - c.y) / max(rads.y, 0.5f);
    float d = evalLowPuffSdf(p, c, rads, idx, c, 0.0f);
    if (d < -0.34f) return 0.0f;
    float billow = evalCumulusCarve(cellsTex, p, c, rads, idx, t);
    float flatBase = smoothstep(-0.56f, -0.06f, qY);
    float env = smoothstep(-0.32f, 0.20f, d);
    return smoothstep(0.08f, 0.28f, (d + billow * 1.05f * env) * (0.52f + 0.48f * flatBase));
}

static inline float evalFusedDragDensity(
    texture3d<float, access::sample> cellsTex,
    float3 p, float3 parentC, float3 rads, uint idx, float3 anchor, float3 tip, float morph, float t
) {
    float pullAmt = smoothstep(0.02f, 0.65f, morph);
    float dParent = evalLowPuffSdf(p, parentC, rads, idx, tip, pullAmt);
    float zScale = clamp((-tip.z) / 14.0f, 1.0f, 2.5f);
    float puffR = mix(0.68f, 1.15f, morph) * mix(1.0f, zScale, smoothstep(0.32f, 0.95f, morph));
    float3 qp = (p - tip) / puffR;
    float l0 = 0.94f - length(qp * float3(0.94f, 1.08f, 1.0f));
    float l1 = 0.80f - length((qp - float3(-0.36f, 0.16f, 0.08f)) * float3(1.16f, 1.14f, 1.14f));
    float l2 = 0.78f - length((qp - float3(0.34f, 0.12f, -0.06f)) * float3(1.16f, 1.16f, 1.14f));
    float dPuff = cloudSmax(l0, cloudSmax(l1, l2, 0.24f), 0.26f);

    float3 seg = tip - anchor;
    float segLen = length(seg);
    float h = clamp(dot(p - anchor, seg) / max(dot(seg, seg), 0.1f), 0.0f, 1.0f);
    float arch = sin(h * 3.14159f);
    float swayAmp = 0.22f * mix(1.0f, 2.2f, smoothstep(4.0f, 32.0f, segLen));
    float3 spine = anchor + seg * h + float3(sin(h * 4.6f + t * 2.1f) * swayAmp, arch * 0.34f * pullAmt, cos(h * 3.8f - t * 1.7f) * swayAmp * 0.72f) * arch;
    float waist = 1.0f - arch * 0.52f * smoothstep(0.18f, 0.56f, morph);
    float neckVis = smoothstep(0.05f, 0.38f, morph);
    float rNeck = (mix(rads.y * 0.74f, max(puffR * 0.52f, 0.44f), safePow(h, 0.76f)) * waist) * (0.50f + 0.50f * neckVis);
    float dStrand = (1.0f - length(p - spine) / max(rNeck, 0.14f)) - (1.0f - neckVis) * 1.5f;

    float3 perpA = safeNormalize(cross(seg, float3(0.0f, 1.0f, 0.0f)));
    float3 perpB = safeNormalize(cross(seg, perpA));
    float dKnots = -2.0f;
    const float hs[4] = { 0.22f, 0.44f, 0.66f, 0.84f };
    for (int ki = 0; ki < 4; ++ki) {
        float kh = hs[ki];
        float fk = float(ki);
        float kArch = sin(kh * 3.14159f);
        float3 kSway = float3(sin(kh * 4.6f + t * 2.1f) * swayAmp, kArch * 0.34f * pullAmt, cos(kh * 3.8f - t * 1.7f) * swayAmp * 0.72f) * kArch;
        float3 kOff = perpA * (sin(fk * 2.7f + t * 1.5f) * 0.34f * kArch) + perpB * (cos(fk * 3.1f - t * 1.2f) * 0.24f * kArch);
        float3 kc = anchor + seg * kh + kSway + kOff;
        float kr = max(mix(rads.y * 0.42f, puffR * 0.72f, kh) * (0.72f + 0.28f * sin(fk * 1.9f + t * 2.6f)) * waist, 0.32f);
        float dk = (1.0f - length(p - kc) / kr) - (1.0f - neckVis) * 1.5f;
        dKnots = cloudSmax(dKnots, dk, 0.38f);
    }

    float dWisps = -2.0f;
    float wispVis = smoothstep(0.18f, 0.55f, morph);
    for (int wi = 0; wi < 3; ++wi) {
        float fw = float(wi);
        float wh = 0.30f + fw * 0.21f;
        float wSide = ((wi & 1) == 0) ? 1.0f : -1.0f;
        float3 wc = anchor + seg * wh
            + perpA * (wSide * (1.15f + 0.55f * fw) * (0.65f + 0.35f * sin(t * 1.9f + fw * 2.1f)))
            + float3(0.0f, 0.35f + sin(t * 2.3f + fw * 3.0f) * 0.28f, 0.0f);
        float wr = max(0.38f + 0.16f * fw, 0.30f) * wispVis;
        float dw = (1.0f - length(p - wc) / max(wr, 0.08f)) - (1.0f - wispVis) * 1.6f;
        dWisps = max(dWisps, dw);
    }

    float dNeck = cloudSmax(dStrand, dKnots, 0.38f);
    float dTip = cloudSmax(dNeck, dPuff, 0.50f);
    float dMain = cloudSmax(dParent, dTip, 0.72f);
    float d = max(dMain, dWisps);
    if (d < -0.34f) return 0.0f;
    float billow = evalCumulusCarve(cellsTex, p, parentC, rads, idx, t);
    float qY = (p.y - parentC.y) / max(rads.y, 0.5f);
    float tetherOverride = smoothstep(-0.35f, 0.18f, max(dTip, dWisps));
    float flatBase = mix(smoothstep(-0.56f, -0.06f, qY), 1.0f, max(tetherOverride, smoothstep(0.15f, 0.55f, h)));
    float carveGain = mix(1.02f, 1.28f, clamp(tetherOverride, 0.0f, 1.0f));
    float env = smoothstep(-0.32f, 0.20f, d);
    return smoothstep(0.08f, 0.28f, (d + billow * carveGain * env) * (0.52f + 0.48f * flatBase));
}

static inline float evalWoolPuffDensity(
    texture3d<float, access::sample> cellsTex,
    float3 p, float3 tip, float puffR, float vis, float t
) {
    float3 q = (p - tip) / max(puffR, 0.25f);
    float l0 = 0.96f - length(q * float3(0.94f, 1.06f, 0.98f));
    float l1 = 0.82f - length((q - float3(-0.38f, 0.14f, 0.08f)) * float3(1.14f, 1.12f, 1.12f));
    float l2 = 0.80f - length((q - float3(0.36f, 0.10f, -0.08f)) * float3(1.14f, 1.14f, 1.12f));
    float l3 = 0.72f - length((q - float3(0.02f, 0.36f, 0.04f)) * float3(1.24f, 1.18f, 1.20f));
    float d = cloudSmax(cloudSmax(l0, l1, 0.24f), cloudSmax(l2, l3, 0.24f), 0.22f);
    if (d < -0.28f || vis <= 0.005f) return 0.0f;
    float3 sc = p * (0.55f / max(puffR, 0.80f));
    float4 n1 = cellsTex.sample(linearRepeatSampler3D, sc + float3(-t * 0.03f, t * 0.06f, 0.0f), level(0.0f));
    float4 n2 = cellsTex.sample(linearRepeatSampler3D, sc * 2.35f + (n1.gbr - float3(0.5f)) * 0.14f, level(0.0f));
    float4 n3 = cellsTex.sample(linearRepeatSampler3D, sc * 4.8f + (n2.rbg - float3(0.5f)) * 0.10f, level(0.0f));
    float erode = 0.38f * cloudCellVal(n1) + 0.16f * (n1.r - 0.5f) + 0.26f * cloudCellVal(n2) + 0.14f * cloudCellVal(n3);
    float env = smoothstep(-0.26f, 0.18f, d);
    return smoothstep(0.08f, 0.34f, d + erode * 0.92f * env) * vis;
}

fragment SceneMRTOut low_cloud_fs(
    LowCloudOut in [[stage_in]],
    constant FrameUniforms& u [[buffer(1)]],
    texture3d<float, access::sample> cloudCellsTex [[texture(0)]]
) {
    float3 ro = u.camera_pos_time.xyz;
    float3 rd = safeNormalize(in.worldPos - ro);
    float t = u.camera_pos_time.w;
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    float mu = clamp(dot(rd, sunDir), -1.0f, 1.0f);
    float3 skyAmb = u.fog_color_near.rgb;
    float phase = 0.20f + 0.40f * hgPhase(mu, 0.78f) + 0.24f * hgPhase(mu, 0.42f) + 0.14f * hgPhase(mu, -0.25f);

    bool isInst9 = in.cloudIdx >= 9u;
    float pullW = u.cloud_pull_pos_morph.w;
    float3 tip = u.cloud_pull_pos_morph.xyz;
    bool isRecoil = pullW >= 20.5f;
    bool hasTether = pullW > 1.005f && !isRecoil;
    uint activeIdx = uint(clamp(floor((pullW - 1.0f) * 0.5f), 0.0f, 8.0f));
    uint recoilIdx = uint(clamp(floor((pullW - 21.0f) * 0.5f), 0.0f, 8.0f));
    float recoilT = isRecoil ? clamp(pullW - (21.0f + float(recoilIdx) * 2.0f), 0.0f, 1.0f) : 0.0f;
    float morph = hasTether ? clamp(pullW - (1.0f + float(activeIdx) * 2.0f), 0.0f, 1.0f) : (isRecoil ? clamp(0.45f + 0.35f * recoilT, 0.2f, 0.95f) : clamp(pullW, 0.0f, 1.0f));

    float3 c = in.centerR.xyz;
    float3 rads = float3(1.0f);
    float3 anchor = c;
    float t0 = 0.0f, t1 = 0.0f;
    float zScale = clamp((-tip.z) / 14.0f, 1.0f, 2.5f);
    float puffR = isRecoil ? mix(0.48f, 1.15f, smoothstep(0.05f, 0.95f, recoilT)) : (mix(0.68f, 1.12f, morph) * mix(1.0f, zScale, smoothstep(0.32f, 0.95f, morph)));
    float puffVis = isRecoil ? smoothstep(0.08f, 0.65f, recoilT) : smoothstep(0.02f, 0.28f, morph);

    if (!isInst9) {
        rads = hoverCloudRadii(in.cloudIdx);
        if (isRecoil && in.cloudIdx == recoilIdx) {
            float el = 1.0f - recoilT;
            float bounce = sin(el * 16.0f) * exp(-el * 3.8f);
            rads = float3(rads.x * (1.0f - bounce * 0.07f), rads.y * (1.0f + bounce * 0.14f), rads.z * (1.0f - bounce * 0.07f));
        }
        float3 boxR = rads * 1.56f;
        float3 oc = (ro - c) / boxR;
        float3 dv = rd / boxR;
        float aQ = max(dot(dv, dv), 1.0e-6f);
        float bQ = dot(oc, dv);
        float cQ = dot(oc, oc) - 1.0f;
        float disc = bQ * bQ - aQ * cQ;
        if (disc <= 0.0f) discard_fragment();
        float sD = sqrt(disc);
        t0 = max(0.0f, (-bQ - sD) / aQ);
        t1 = (-bQ + sD) / aQ;
    } else if (hasTether) {
        rads = hoverCloudRadii(activeIdx);
        anchor = c + float3(0.0f, -rads.y * 0.12f, rads.z * 0.18f);
        float3 boxR = rads * 1.58f;
        float3 oc = (ro - c) / boxR;
        float3 dv = rd / boxR;
        float aQ = max(dot(dv, dv), 1.0e-6f);
        float bQ = dot(oc, dv);
        float cQ = dot(oc, oc) - 1.0f;
        float disc = bQ * bQ - aQ * cQ;
        float2 iv = float2(1.0e9f, -1.0e9f);
        if (disc > 0.0f) { float sD = sqrt(disc); iv = float2(max(0.0f, (-bQ - sD) / aQ), (-bQ + sD) / aQ); }
        float2 cap = intersectCapsule(ro, rd, anchor, tip, max(rads.y * 0.72f, 2.8f));
        if (cap.y > cap.x) iv = (iv.y > iv.x) ? float2(min(iv.x, cap.x), max(iv.y, cap.y)) : cap;
        float2 sph = intersectSphere(ro, rd, tip, puffR * 1.75f);
        if (sph.y > sph.x) {
            float2 sCl = float2(max(0.0f, sph.x), sph.y);
            iv = (iv.y > iv.x) ? float2(min(iv.x, sCl.x), max(iv.y, sCl.y)) : sCl;
        }
        t0 = max(0.0f, iv.x);
        t1 = iv.y;
    } else {
        if (puffVis <= 0.005f || (isRecoil && tip.y <= -50.0f)) discard_fragment();
        float2 sph = intersectSphere(ro, rd, tip, puffR * 1.75f);
        t0 = max(0.0f, sph.x);
        t1 = sph.y;
    }
    if (t1 <= t0 + 0.01f) discard_fragment();

    bool useAdaptive = isInst9 && hasTether;
    float fixedDs = clamp((t1 - t0) / 34.0f, 0.22f, 1.05f);
    float tempJit = fract(ignJitter(in.position.xy) + fract(t * 37.18033989f));
    float marchT = t0 + tempJit * (useAdaptive ? clamp(0.060f * t0, 0.15f, 1.45f) : fixedDs);
    float trans = 1.0f;
    float3 lightAcc = float3(0.0f);
    float firstT = 0.0f;
    int maxSteps = useAdaptive ? 64 : 40;
    float tapR = (isInst9 && !hasTether) ? max(puffR, 0.90f) : max(rads.y, 1.0f);

    for (int i = 0; i < maxSteps; ++i) {
        if (marchT >= t1 || trans < 0.015f) break;
        float ds = useAdaptive ? clamp(0.060f * marchT, 0.15f, 1.45f) : fixedDs;
        float3 p = ro + rd * marchT;
        float dens = !isInst9 ? evalLowPuffDensity(cloudCellsTex, p, c, rads, in.cloudIdx, t)
            : (hasTether ? evalFusedDragDensity(cloudCellsTex, p, c, rads, activeIdx, anchor, tip, morph, t)
                         : evalWoolPuffDensity(cloudCellsTex, p, tip, puffR, puffVis, t));
        float hNorm;
        if (!isInst9) {
            hNorm = clamp((p.y - c.y) / max(rads.y, 0.5f) * 0.5f + 0.5f, 0.0f, 1.0f);
        } else if (hasTether) {
            float hParent = clamp((p.y - c.y) / max(rads.y, 0.5f) * 0.5f + 0.5f, 0.0f, 1.0f);
            float hTip = clamp((p.y - tip.y) / max(puffR, 0.5f) * 0.5f + 0.5f, 0.0f, 1.0f);
            float hSeg = clamp(dot(p - anchor, tip - anchor) / max(dot(tip - anchor, tip - anchor), 0.1f), 0.0f, 1.0f);
            hNorm = mix(hParent, hTip, smoothstep(0.22f, 0.78f, hSeg));
        } else {
            hNorm = clamp((p.y - tip.y) / max(puffR, 0.5f) * 0.5f + 0.5f, 0.0f, 1.0f);
        }
        if (dens > 0.008f) {
            float s0, s1, s2, s3;
            if (!isInst9) {
                s0 = evalLowPuffDensity(cloudCellsTex, p + sunDir * (0.14f * tapR), c, rads, in.cloudIdx, t);
                s1 = evalLowPuffDensity(cloudCellsTex, p + sunDir * (0.42f * tapR), c, rads, in.cloudIdx, t);
                s2 = evalLowPuffDensity(cloudCellsTex, p + sunDir * (0.90f * tapR), c, rads, in.cloudIdx, t);
                s3 = evalLowPuffDensity(cloudCellsTex, p + sunDir * (1.65f * tapR), c, rads, in.cloudIdx, t);
            } else if (hasTether) {
                s0 = evalFusedDragDensity(cloudCellsTex, p + sunDir * (0.14f * tapR), c, rads, activeIdx, anchor, tip, morph, t);
                s1 = evalFusedDragDensity(cloudCellsTex, p + sunDir * (0.42f * tapR), c, rads, activeIdx, anchor, tip, morph, t);
                s2 = evalFusedDragDensity(cloudCellsTex, p + sunDir * (0.90f * tapR), c, rads, activeIdx, anchor, tip, morph, t);
                s3 = evalFusedDragDensity(cloudCellsTex, p + sunDir * (1.65f * tapR), c, rads, activeIdx, anchor, tip, morph, t);
            } else {
                s0 = evalWoolPuffDensity(cloudCellsTex, p + sunDir * (0.18f * tapR), tip, puffR, puffVis, t);
                s1 = evalWoolPuffDensity(cloudCellsTex, p + sunDir * (0.48f * tapR), tip, puffR, puffVis, t);
                s2 = evalWoolPuffDensity(cloudCellsTex, p + sunDir * (0.92f * tapR), tip, puffR, puffVis, t);
                s3 = evalWoolPuffDensity(cloudCellsTex, p + sunDir * (1.50f * tapR), tip, puffR, puffVis, t);
            }
            float heightOcc = mix(0.42f, 1.0f, smoothstep(0.06f, 0.78f, hNorm));
            float tau = (dens * 0.24f + s0 * 0.78f + s1 * 1.32f + s2 * 1.65f + s3 * 1.35f) * 2.15f;
            float scatter = 0.0f;
            float aMs = 1.0f;
            float bMs = 1.0f;
            float cMs = 1.0f;
            for (int ms = 0; ms < 4; ++ms) {
                float pN = mix(0.25f, hgPhase(mu, 0.78f * cMs) * 0.68f + hgPhase(mu, -0.28f * cMs) * 0.32f, 0.72f);
                scatter += aMs * exp(-tau * bMs) * pN;
                aMs *= 0.54f;
                bMs *= 0.46f;
                cMs *= 0.52f;
            }
            float powder = (1.0f - exp(-dens * 4.2f)) * (0.50f + 0.50f * heightOcc);
            float3 deepBelly = float3(0.34f, 0.48f, 0.74f);
            float3 midSky = mix(float3(0.58f, 0.74f, 0.96f), skyAmb + float3(0.24f, 0.22f, 0.14f), 0.35f);
            float3 meadowUp = float3(0.12f, 0.16f, 0.08f) * ((1.0f - hNorm) * (1.0f - hNorm));
            float3 fill = (mix(deepBelly, midSky, smoothstep(0.08f, 0.85f, hNorm)) + meadowUp) * (0.62f + 0.38f * exp(-dens * 1.1f));
            float3 cCol = SUN_DIRECT * (scatter * (0.54f + 0.24f * powder) * heightOcc + (phase * 0.18f * exp(-tau * 1.10f))) + fill * 0.92f;
            if (isInst9) {
                float coreD = length(p - tip) / max(puffR, 0.25f);
                float condenseGlow = exp(-coreD * coreD * 2.6f) * smoothstep(0.88f, 0.32f, morph) * smoothstep(0.04f, 0.24f, morph);
                cCol += float3(1.15f, 0.94f, 0.72f) * (condenseGlow * 0.40f);
            }
            float ext = (isInst9 && !hasTether) ? 3.8f : (4.8f / max(rads.y * 0.38f, 0.65f));
            float w = trans * (1.0f - exp(-dens * ds * ext));
            firstT += w * marchT;
            lightAcc += w * cCol;
            trans -= w;
        }
        marchT += ds;
    }

    float alpha = 1.0f - trans;
    if (alpha < 0.006f) discard_fragment();
    float avgT = firstT / max(alpha, 1.0e-4f);
    float3 air = computeSkyAir(rd, sunDir, u.sky_zenith_fog.rgb, u.sky_horizon_bloom.rgb);
    float haze = (1.0f - exp(-max(avgT - 22.0f, 0.0f) * 0.0024f)) * 0.38f;
    float3 rgb = mix(lightAcc, air * alpha, haze);
    SceneMRTOut out;
    out.color = float4(max(rgb, float3(0.0f)), alpha);
    out.emissiveAndEyeMask = float4(0.0f);
    return out;
}

// MARK: - Pass 1: Fixed World-Space 3-Range Rolling Green Highlands

struct HillOut {
    float4 position [[position]];
    float3 worldPos;
    float3 worldNormal;
    float vR;
    float elevHint;
};

vertex HillOut hills_vs(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    const device Vertex3D* vertices [[buffer(0)]],
    constant FrameUniforms& u [[buffer(1)]],
    const device MeshInstance* instances [[buffer(2)]]
) {
    Vertex3D v = vertices[vid];
    MeshInstance inst = instances[iid];
    float4 world = makeModel(inst) * float4(v.pos_u.xyz, 1.0f);
    HillOut out;
    out.position = makeVP(u) * world;
    out.worldPos = world.xyz;
    out.worldNormal = transformNormalSafe(inst, v.norm_v.xyz);
    out.vR = v.norm_v.w;
    out.elevHint = v.color.w;
    return out;
}

static inline float rockDetail(float2 xz, float y) {
    float2 p = xz * 0.042f;
    float acc = 0.0f;
    float amp = 0.50f;
    for (int i = 0; i < 4; ++i) {
        float gv = gradNoise2(p) * 2.0f - 1.0f;
        float ridge = 1.0f - abs(gv);
        acc += (ridge * ridge * 0.55f + (gv * 0.5f + 0.5f) * 0.45f) * amp;
        p = float2(p.x * 1.62f - p.y * 1.32f, p.x * 1.32f + p.y * 1.62f) + float2(3.1f, 7.3f);
        amp *= 0.48f;
    }
    return acc + sin(y * 0.36f + gradNoise2(xz * 0.022f) * 3.8f) * 0.04f;
}

fragment SceneMRTOut hills_fs(
    HillOut in [[stage_in]],
    constant FrameUniforms& u [[buffer(1)]]
) {
    float3 ro = u.camera_pos_time.xyz;
    float3 toCam = ro - in.worldPos;
    float dist = length(toCam);
    float3 rd = -toCam / max(dist, 1.0e-4f);
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    float3 skyAmb = u.fog_color_near.rgb;
    float t = u.camera_pos_time.w;

    float2 xz = in.worldPos.xz;
    float r = length(xz);
    float e = 0.55f;
    float r0 = rockDetail(xz, in.worldPos.y);
    float rx = rockDetail(xz + float2(e, 0.0f), in.worldPos.y);
    float rz = rockDetail(xz + float2(0.0f, e), in.worldPos.y);
    float2 gradXZ = float2((rx - r0) / e, (rz - r0) / e);
    float detailAtten = 1.0f - smoothstep(68.0f, 195.0f, dist) * 0.62f;
    float rockBump = smoothstep(44.0f, 78.0f, r);
    float micro = gradNoise2(xz * 0.48f) * 0.55f + gradNoise2(xz * 1.42f + float2(4.2f, -3.1f)) * 0.45f;
    float3 n = safeNormalize(in.worldNormal + float3(-gradXZ.x * 0.78f * detailAtten * rockBump, (micro - 0.5f) * 0.12f * detailAtten * rockBump, -gradXZ.y * 0.78f * detailAtten * rockBump));

    float slope = clamp(n.y, 0.0f, 1.0f);
    float hNorm = clamp((in.worldPos.y + 0.5f) / 42.0f, 0.0f, 1.0f);
    float pineStipple = gradNoise2(xz * 0.72f) * 0.55f + gradNoise2(xz * 1.85f) * 0.45f;
    float heatherN = gradNoise2(xz * 0.085f + float2(11.2f, -7.4f));

    float3 pasture = float3(0.046f, 0.158f, 0.024f) * (0.76f + 0.44f * micro);
    float3 heather = float3(0.135f, 0.118f, 0.048f) * (0.80f + 0.36f * micro);
    float3 darkPine = float3(0.010f, 0.058f, 0.024f) * (0.70f + 0.52f * pineStipple);
    float3 ridgeSlate = float3(0.052f, 0.082f, 0.116f) * (0.72f + 0.48f * r0);

    float heatherMask = smoothstep(0.56f, 0.78f, heatherN) * smoothstep(0.16f, 0.65f, hNorm) * smoothstep(0.58f, 0.85f, slope);
    float hollowMask = (1.0f - smoothstep(0.62f, 0.90f, slope)) * 0.65f + (1.0f - smoothstep(0.18f, 0.62f, pineStipple)) * 0.35f;
    float upperCrest = smoothstep(0.46f, 0.92f, hNorm + (r0 - 0.5f) * 0.24f);
    float3 albedo = mix(pasture, heather, heatherMask * 0.68f);
    albedo = mix(albedo, darkPine, clamp(hollowMask * 0.72f, 0.0f, 0.88f));
    albedo = mix(albedo, ridgeSlate, upperCrest * 0.68f + (1.0f - smoothstep(0.52f, 0.80f, slope)) * 0.40f);

    float valleySh = 1.0f;
    const float vSteps[5] = { 8.0f, 18.0f, 34.0f, 58.0f, 92.0f };
    for (int si = 0; si < 5; ++si) {
        float3 sp = in.worldPos + sunDir * vSteps[si];
        float terrH = approxValleyHeight(sp.xz);
        valleySh = min(valleySh, 1.0f - smoothstep(0.6f, 8.5f, terrH - sp.y));
    }
    valleySh = mix(0.28f, 1.0f, valleySh);

    float cShadow = mix(0.64f, 1.0f, cloudShadow(xz * 0.32f, t * 0.45f));
    float ndl = clamp(dot(n, sunDir), 0.0f, 1.0f);
    float ndv = clamp(dot(n, -rd), 0.0f, 1.0f);
    float3 key = SUN_DIRECT * (ndl * cShadow * valleySh * 0.78f);
    float3 fill = skyAmb * ((0.28f + 0.72f * clamp(n.y, 0.0f, 1.0f)) * 0.44f);
    float rim = safePow(1.0f - ndv, 3.0f) * smoothstep(-0.05f, 0.85f, dot(rd, sunDir) + 0.25f) * valleySh;
    float3 litMtn = albedo * (key + fill) + SUN_DIRECT * (rim * 0.14f * (0.28f + 0.72f * hNorm));
    litMtn = mix(litMtn, litMtn * 0.78f + float3(0.03f, 0.07f, 0.13f), smoothstep(90.0f, 210.0f, dist) * 0.36f);

    float3 gBounce = u.ground_ambient_exposure.rgb;
    float farGust = evalWindGust(xz, t, u.viewport_wind.z);
    float bladeMicro = valueNoise(xz * 3.8f + float2(0.0f, -t * 0.15f)) * 0.5f + gradNoise2(xz * 0.14f) * 0.5f;
    float3 meadowAlbedo = mix(float3(0.018f, 0.092f, 0.014f), float3(0.068f, 0.205f, 0.024f), smoothstep(0.16f, 0.84f, bladeMicro));
    meadowAlbedo += float3(0.065f, 0.145f, 0.022f) * farGust * 0.36f;
    float fleck = smoothstep(0.84f, 0.93f, valueNoise(xz * 2.4f + float2(13.7f, -9.2f)));
    float fleckEnv = smoothstep(5.0f, 14.0f, r) * (1.0f - smoothstep(28.0f, 62.0f, r));
    meadowAlbedo = mix(meadowAlbedo, float3(0.55f, 0.54f, 0.46f), fleck * fleckEnv * 0.34f);
    float cShadowNear = cloudShadow(xz, t);
    float3 directMeadow = SUN_DIRECT * (ndl * cShadowNear * valleySh * 0.58f);
    float3 ambMeadow = skyAmb * (0.24f + 0.36f * clamp(n.y, 0.0f, 1.0f)) + gBounce * 0.16f;
    float farBackSun = safePow(clamp(dot(rd, sunDir), 0.0f, 1.0f), 2.6f) * cShadowNear * valleySh;
    float3 litMeadow = meadowAlbedo * (directMeadow + ambMeadow)
        + float3(0.22f, 0.36f, 0.055f) * SUN_DIRECT * (farBackSun * 0.24f);

    float stitchLock = 1.0f - smoothstep(48.0f, 68.0f, r);
    float pastureNoise = (micro - 0.5f) * 3.8f + (r0 - 0.5f) * 3.2f;
    float elevMeadow = 1.0f - smoothstep(4.5f, 17.0f, in.worldPos.y + pastureNoise);
    float slopeMeadow = smoothstep(0.58f, 0.86f, slope);
    float rangeMeadow = 1.0f - smoothstep(90.0f, 175.0f, r);
    float meadowMask = clamp(max(stitchLock, elevMeadow * slopeMeadow * rangeMeadow), 0.0f, 1.0f);
    float3 lit = mix(litMtn, litMeadow, meadowMask);

    float3 air = computeSkyAir(rd, sunDir, u.sky_zenith_fog.rgb, u.sky_horizon_bloom.rgb);
    float4 haze = evalAerialHaze(dist, in.worldPos.y, rd, sunDir, air);
    float3 col = max(mix(lit, haze.rgb, haze.w), float3(0.0f));

    SceneMRTOut out;
    out.color = float4(col, 1.0f);
    out.emissiveAndEyeMask = float4(0.0f);
    return out;
}

// MARK: - Pass 0s: Directional 2048px Sun Shadow Map (Alpha-Tested Foliage & Companions)

struct ShadowOut {
    float4 position [[position]];
    float2 uv;
    float2 matHue [[flat]];
};

vertex ShadowOut shadow_terrain_vs(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    const device Vertex3D* vertices [[buffer(0)]],
    constant FrameUniforms& u [[buffer(1)]],
    const device MeshInstance* instances [[buffer(2)]]
) {
    Vertex3D v = vertices[vid];
    MeshInstance inst = instances[iid];
    float matID = v.color.w;
    float swayP = (matID >= 1.5f) ? v.color.b : v.pos_u.w;
    float3 localP = displaceTreeVertex(v.pos_u.xyz, swayP, v.norm_v.w, matID, u.camera_pos_time.w, u.viewport_wind.z);
    float4 world = makeModel(inst) * float4(localP, 1.0f);
    float3 sc = sunLightCoords(world.xyz, u.sun_dir_intensity.xyz);
    ShadowOut out;
    out.position = float4(sc.x, sc.y, clamp(sc.z, 0.0f, 1.0f), 1.0f);
    out.uv = float2(v.pos_u.w, v.norm_v.w);
    out.matHue = float2(matID, v.color.g);
    return out;
}

fragment void shadow_terrain_fs(ShadowOut in [[stage_in]]) {
    if (in.matHue.x >= 1.5f) {
        float2 fA = evalFoliageAlpha(in.uv, in.matHue.y, in.matHue.x);
        if (fA.x < 0.5f) {
            discard_fragment();
        }
    }
}

vertex float4 shadow_char_vs(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    const device Vertex3D* vertices [[buffer(0)]],
    constant FrameUniforms& u [[buffer(1)]],
    const device MeshInstance* instances [[buffer(2)]]
) {
    Vertex3D v = vertices[vid];
    MeshInstance inst = instances[iid];
    float cloudMorph = clamp(inst.emissive_metallic.w, 0.0f, 1.0f);
    if (cloudMorph >= 0.72f) {
        return float4(2.0f, 2.0f, 2.0f, 1.0f);
    }
    float3 localP = v.pos_u.xyz;
    if (cloudMorph > 0.001f) {
        float emerge = smoothstep(0.72f, 0.20f, cloudMorph);
        localP = mix(float3(0.0f, 0.44f, 0.0f), localP, 0.22f + 0.78f * emerge);
    }
    float4 world = makeModel(inst) * float4(localP, 1.0f);
    float3 sc = sunLightCoords(world.xyz, u.sun_dir_intensity.xyz);
    return float4(sc.x, sc.y, clamp(sc.z, 0.0f, 1.0f), 1.0f);
}

// MARK: - Pass 2: Seamless Rolling Meadow Terrain & Botanical Leaf-Card Trees

struct TerrainOut {
    float4 position [[position]];
    float3 worldPos;
    float3 worldNormal;
    float3 baseColor;
    float2 uv;
    float matID [[flat]];
};

vertex TerrainOut terrain_vs(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    const device Vertex3D* vertices [[buffer(0)]],
    constant FrameUniforms& u [[buffer(1)]],
    const device MeshInstance* instances [[buffer(2)]]
) {
    Vertex3D v = vertices[vid];
    MeshInstance inst = instances[iid];
    float matID = v.color.w;
    float swayP = (matID >= 1.5f) ? v.color.b : v.pos_u.w;
    float3 localP = displaceTreeVertex(v.pos_u.xyz, swayP, v.norm_v.w, matID, u.camera_pos_time.w, u.viewport_wind.z);
    float4 world = makeModel(inst) * float4(localP, 1.0f);
    TerrainOut out;
    out.position = makeVP(u) * world;
    out.worldPos = world.xyz;
    out.worldNormal = transformNormalSafe(inst, v.norm_v.xyz);
    out.baseColor = v.color.rgb;
    out.uv = float2(v.pos_u.w, v.norm_v.w);
    out.matID = matID;
    return out;
}

fragment SceneMRTOut terrain_fs(
    TerrainOut in [[stage_in]],
    constant FrameUniforms& u [[buffer(1)]],
    const device PointLight* lights [[buffer(4)]],
    depth2d<float, access::sample> shadowTex [[texture(2)]]
) {
    float t = u.camera_pos_time.w;
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    float3 skyAmb = u.fog_color_near.rgb;
    float3 gBounce = u.ground_ambient_exposure.rgb;
    float3 toPt = in.worldPos - u.camera_pos_time.xyz;
    float dist = length(toPt);
    float3 rd = toPt / max(dist, 1.0e-4f);
    float3 air = computeSkyAir(rd, sunDir, u.sky_zenith_fog.rgb, u.sky_horizon_bloom.rgb);
    float4 haze = evalAerialHaze(dist, in.worldPos.y, rd, sunDir, air);

    if (in.matID >= 0.5f) {
        float aoV = clamp(in.baseColor.r, 0.35f, 1.0f);
        float hueV = clamp(in.baseColor.g, 0.0f, 1.0f);
        float fShade = 1.0f;
        if (in.matID >= 1.5f) {
            float2 fA = evalFoliageAlpha(in.uv, hueV, in.matID);
            if (fA.x < 0.5f) {
                discard_fragment();
            }
            fShade = fA.y;
        }
        float3 n = safeNormalize(in.worldNormal);
        float ndl = clamp(dot(n, sunDir), 0.0f, 1.0f);
        float cShadow = mix(0.68f, 1.0f, cloudShadow(in.worldPos.xz * 0.35f, t * 0.45f));
        float sMap = sampleSunShadow12(shadowTex, in.worldPos, n, sunDir, in.position.xy);
        float3 col;
        if (in.matID < 1.5f) {
            float barkN = gradNoise2(float2((in.worldPos.x + in.worldPos.z) * 5.8f, in.worldPos.y * 1.8f));
            float barkFurrow = gradNoise2(float2((in.worldPos.x - in.worldPos.z) * 14.0f, in.worldPos.y * 3.2f));
            float3 barkCol = mix(float3(0.048f, 0.033f, 0.022f), float3(0.112f, 0.078f, 0.050f), barkN * 0.65f + barkFurrow * 0.35f) * aoV;
            float moss = (1.0f - smoothstep(0.05f, 0.38f, in.uv.x)) * 0.38f;
            float3 finalBark = mix(barkCol, float3(0.022f, 0.068f, 0.016f), moss);
            col = finalBark * (SUN_DIRECT * (ndl * cShadow * sMap * 0.62f) + skyAmb * 0.32f + gBounce * 0.14f);
        } else {
            float3 leafCol = (in.matID >= 2.5f)
                ? mix(float3(0.010f, 0.052f, 0.028f), float3(0.030f, 0.115f, 0.042f), clamp(hueV * 0.48f + (fShade - 0.5f) * 0.52f, 0.0f, 1.0f))
                : mix(float3(0.014f, 0.068f, 0.012f), float3(0.056f, 0.165f, 0.024f), clamp(hueV * 0.52f + (fShade - 0.5f) * 0.48f, 0.0f, 1.0f));
            leafCol *= (0.76f + 0.38f * fShade);
            float wrap = 0.22f + 0.78f * ndl;
            float sh = cShadow * mix(0.45f, 1.0f, sMap);
            float backTrans = safePow(clamp(dot(rd, sunDir), 0.0f, 1.0f), 2.8f) * sh * (0.35f + 0.65f * aoV);
            col = leafCol * (SUN_DIRECT * (wrap * sh * 0.62f) + skyAmb * (0.28f + 0.36f * clamp(n.y, 0.0f, 1.0f)) + gBounce * 0.20f) * aoV
                + float3(0.28f, 0.44f, 0.06f) * SUN_DIRECT * (backTrans * 0.38f);
        }
        SceneMRTOut out;
        out.color = float4(max(mix(col, haze.rgb, haze.w), float3(0.0f)), 1.0f);
        out.emissiveAndEyeMask = float4(0.0f);
        return out;
    }

    float2 xz = in.worldPos.xz;
    float r = length(xz);
    float n1 = gradNoise2(xz * 0.28f);
    float n2 = gradNoise2(xz * 1.9f + float2(4.1f, -2.7f));
    float n3 = valueNoise(xz * 10.5f - float2(1.9f, 5.4f));
    float turf = n1 * 0.38f + n2 * 0.36f + n3 * 0.26f;
    float nxDet = (valueNoise((xz + float2(0.09f, 0.0f)) * 10.5f) - n3) * 0.55f;
    float nzDet = (valueNoise((xz + float2(0.0f, 0.09f)) * 10.5f) - n3) * 0.55f;
    float3 n = safeNormalize(in.worldNormal + float3(-nxDet, 0.0f, -nzDet));

    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    float ndl = clamp(dot(n, sunDir), 0.0f, 1.0f);
    float cShadow = cloudShadow(xz, t);
    float sAn = evalSunShadow(lights, lightCount, in.worldPos, sunDir);
    float sMap = sampleSunShadow12(shadowTex, in.worldPos, n, sunDir, in.position.xy);
    float sShadow = min(sAn, sMap);
    float ao = evalContactAO(lights, lightCount, xz);

    float3 nearAlbedo = mix(float3(0.007f, 0.034f, 0.006f), float3(0.034f, 0.128f, 0.016f), smoothstep(0.18f, 0.86f, turf));
    float farGust = evalWindGust(xz, t, u.viewport_wind.z);
    float bladeMicro = valueNoise(xz * 3.8f + float2(0.0f, -t * 0.15f)) * 0.5f + gradNoise2(xz * 0.14f) * 0.5f;
    float3 farAlbedo = mix(float3(0.018f, 0.092f, 0.014f), float3(0.068f, 0.205f, 0.024f), smoothstep(0.16f, 0.84f, bladeMicro));
    farAlbedo += float3(0.065f, 0.145f, 0.022f) * farGust * 0.36f;
    float fleck = smoothstep(0.84f, 0.93f, valueNoise(xz * 2.4f + float2(13.7f, -9.2f)));
    float fleckEnv = smoothstep(5.0f, 14.0f, r) * (1.0f - smoothstep(28.0f, 62.0f, r));
    farAlbedo = mix(farAlbedo, float3(0.55f, 0.54f, 0.46f), fleck * fleckEnv * 0.34f);

    float blendFar = smoothstep(5.5f, 22.0f, r);
    float3 albedo = mix(nearAlbedo, farAlbedo, blendFar);
    float farBackSun = safePow(clamp(dot(rd, sunDir), 0.0f, 1.0f), 2.6f) * cShadow * sShadow * blendFar;

    float3 pointRGB = evalPointLightsShadowed(lights, lightCount, in.worldPos, n, 0.42f);
    float3 directL = SUN_DIRECT * (ndl * cShadow * sShadow * mix(0.48f, 0.58f, blendFar));
    float3 ambL = skyAmb * ((0.24f + 0.36f * clamp(n.y, 0.0f, 1.0f)) * ao) + gBounce * (0.16f * ao);
    float3 lit = albedo * (directL + ambL) + pointRGB * (0.06f + albedo * 0.45f)
        + float3(0.22f, 0.36f, 0.055f) * SUN_DIRECT * (farBackSun * 0.24f);
    float3 finalColor = max(mix(lit, haze.rgb, haze.w), float3(0.0f));

    SceneMRTOut out;
    out.color = float4(finalColor, 1.0f);
    out.emissiveAndEyeMask = float4(pointRGB * 0.036f * (1.0f - haze.w), 0.0f);
    return out;
}

// MARK: - Pass 3a: Wild Forest-Emerald 3-Blade Instanced Grass Tufts

struct GrassOut {
    float4 position [[position]];
    float3 worldPos;
    float3 worldNormal;
    float tipV;
    float phase;
    float gustWave;
    float crush;
    float sunSh;
};

vertex GrassOut grass_vs(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    const device Vertex3D* vertices [[buffer(0)]],
    constant FrameUniforms& u [[buffer(1)]],
    const device GrassInstance* grassInstances [[buffer(3)]],
    const device PointLight* lights [[buffer(4)]],
    texture2d<float, access::sample> bendTex [[texture(0)]],
    depth2d<float, access::sample> shadowTex [[texture(1)]]
) {
    GrassInstance g = grassInstances[iid];
    GrassOut out;
    float3 tuftBase = g.pos_scale.xyz;
    float dist = length(u.camera_pos_time.xyz - tuftBase);

    if (g.dir_phase_kind.w >= 0.5f || dist > 68.0f) {
        out.position = float4(0.0f, 0.0f, 2.0f, 1.0f);
        out.worldPos = float3(0.0f);
        out.worldNormal = float3(0.0f, 1.0f, 0.0f);
        out.tipV = 0.0f;
        out.phase = 0.0f;
        out.gustWave = 0.0f;
        out.crush = 0.0f;
        out.sunSh = 1.0f;
        return out;
    }

    Vertex3D v = vertices[vid];
    float scale = g.pos_scale.w;
    float2 lean = g.dir_phase_kind.xy;
    float phase = g.dir_phase_kind.z + v.pos_u.w;
    float s = clamp(v.norm_v.w, 0.0f, 1.0f);
    float2 rootOff = v.color.xy * scale;
    // Remap baked 3-blade tuft heights (phase_off 0.0 / 2.1 / 4.2) to wild heights without changing WASM mesh buffer.
    float hMult = (v.pos_u.w < 1.0f) ? 1.22f : ((v.pos_u.w < 3.0f) ? 0.66f : 0.94f);
    float3 basePos = float3(tuftBase.x + rootOff.x, tuftBase.y, tuftBase.z + rootOff.y);
    float farTaper = 1.0f - smoothstep(16.0f, 42.0f, length(tuftBase.xz));
    float bladeLen = 0.30f * scale * hMult * (0.35f + 0.65f * farTaper);

    float time = u.camera_pos_time.w;
    float wind = u.viewport_wind.z;

    float2 rawBUV = float2((basePos.x - BEND_X_MIN) / BEND_X_SPAN, (basePos.z - BEND_Z_MIN) / BEND_Z_SPAN);
    float edgeFade = smoothstep(0.0f, 0.08f, rawBUV.x) * smoothstep(1.0f, 0.92f, rawBUV.x)
                   * smoothstep(0.0f, 0.08f, rawBUV.y) * smoothstep(1.0f, 0.92f, rawBUV.y);
    float2 bUV = clamp(rawBUV, float2(0.0f), float2(1.0f));
    float4 bSample = bendTex.sample(linearClampSampler, bUV, level(0.0f));
    float2 fieldBend = (bSample.rg * 2.0f - 1.0f) * (0.72f * edgeFade);
    float crush = bSample.b * (0.42f * edgeFade);

    float4 cur = u.cursor_world_radius;
    if (cur.w > 0.01f) {
        float2 cd = basePos.xz - cur.xz;
        float cdLen = length(cd);
        float cp = 1.0f - smoothstep(0.0f, cur.w, cdLen);
        if (cp > 0.01f && cdLen > 1.0e-4f) {
            fieldBend += (cd / cdLen) * (cp * cp * 1.18f);
            crush = max(crush, cp * 0.86f);
        }
    }

    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    for (uint i = 0u; i < min(lightCount, 16u); ++i) {
        float2 ld = basePos.xz - lights[i].pos_radius.xz;
        float lLen = length(ld);
        float lp = 1.0f - smoothstep(0.34f, 1.04f, lLen);
        if (lp > 0.01f && lLen > 1.0e-4f) {
            fieldBend += (ld / lLen) * (lp * 0.85f);
            crush = max(crush, lp * 0.56f);
        }
    }

    float gustWave = evalWindGust(basePos.xz, time, wind);
    float flutter = sin(time * 2.5f + phase + basePos.x * 0.8f) * 0.06f * wind;
    float2 windXZ = float2(0.055f * wind + gustWave * 0.30f + flutter, 0.030f * wind + gustWave * 0.17f + flutter * 0.55f);

    float2 totalBendXZ = lean * 0.55f + windXZ + fieldBend;
    float bendMag = length(totalBendXZ);
    float2 bendDir = (bendMag > 1.0e-4f) ? (totalBendXZ / bendMag) : float2(1.0f, 0.0f);

    float rootAngle = clamp(crush * 0.68f + max(length(fieldBend) - 0.28f, 0.0f) * 0.40f, 0.0f, 1.12f);
    float curveTheta = clamp(bendMag * 0.92f + crush * 0.50f, 0.0f, 1.44f);
    float segAng = rootAngle + curveTheta * (s * s);
    float midAng = rootAngle + curveTheta * (s * s * 0.42f);

    float horiz = bladeLen * s * sin(midAng);
    float vert = max(0.018f, bladeLen * s * cos(midAng));
    float distW = mix(1.0f, 1.80f, smoothstep(8.0f, 36.0f, dist));

    float3 sideVec = float3(v.pos_u.x * scale * 1.38f * distW, 0.0f, v.pos_u.z * scale * 1.38f * distW);
    float3 worldPos = basePos
        + sideVec
        + float3(bendDir.x * horiz, vert, bendDir.y * horiz);

    float3 bentN = safeNormalize(float3(bendDir.x * sin(segAng), max(0.22f, cos(segAng)), bendDir.y * sin(segAng)));
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    float sAn = evalSunShadow(lights, lightCount, basePos + float3(0.0f, 0.08f, 0.0f), sunDir);
    float sMap = sampleSunShadow4(shadowTex, basePos + float3(0.0f, 0.08f, 0.0f), float3(0.0f, 1.0f, 0.0f), sunDir);
    float sunSh = min(sAn, sMap);

    out.position = makeVP(u) * float4(worldPos, 1.0f);
    out.worldPos = worldPos;
    out.worldNormal = bentN;
    out.tipV = s;
    out.phase = phase;
    out.gustWave = gustWave;
    out.crush = crush;
    out.sunSh = sunSh;
    return out;
}

fragment SceneMRTOut grass_fs(
    GrassOut in [[stage_in]],
    constant FrameUniforms& u [[buffer(1)]],
    const device PointLight* lights [[buffer(4)]]
) {
    float3 viewVec = u.camera_pos_time.xyz - in.worldPos;
    float dist = length(viewVec);
    float3 viewDir = viewVec / max(dist, 1.0e-4f);
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    float3 skyAmb = u.fog_color_near.rgb;
    float cShadow = cloudShadow(in.worldPos.xz, u.camera_pos_time.w);

    float shadeVar = 0.68f + 0.44f * sin(in.phase * 2.7f);
    float hueMix = fract(in.phase * 3.17f);
    float rootLift = smoothstep(9.0f, 24.0f, length(in.worldPos.xz));
    float3 baseCol = mix(float3(0.005f, 0.032f, 0.005f), float3(0.022f, 0.095f, 0.014f), rootLift);
    float3 tipCol = mix(float3(0.042f, 0.165f, 0.020f), float3(0.092f, 0.242f, 0.032f), hueMix) * shadeVar;
    float straw = smoothstep(0.84f, 0.98f, fract(in.phase * 5.71f)) * in.tipV;
    tipCol = mix(tipCol, float3(0.165f, 0.175f, 0.048f), straw * 0.45f);
    float3 albedo = mix(baseCol, tipCol, safePow(in.tipV, 0.84f));
    albedo += float3(0.065f, 0.145f, 0.022f) * (in.gustWave * in.tipV * 0.36f);
    albedo += float3(0.04f, 0.08f, 0.016f) * (in.crush * (0.35f + 0.65f * in.tipV));

    float3 shadeN = safeNormalize(mix(in.worldNormal, float3(0.0f, 1.0f, 0.0f), 0.45f));
    float ndl = clamp(dot(shadeN, sunDir), 0.0f, 1.0f);
    float sunWrap = 0.18f + 0.82f * ndl;
    float backSun = safePow(clamp(dot(-viewDir, sunDir), 0.0f, 1.0f), 2.8f) * (0.28f + 0.72f * in.tipV) * in.sunSh * cShadow;
    float sheen = safePow(clamp(dot(shadeN, safeNormalize(sunDir + viewDir)), 0.0f, 1.0f), 12.0f) * in.tipV * in.sunSh * cShadow;

    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    float3 pointRGB = evalPointLightsShadowed(lights, lightCount, in.worldPos, shadeN, 0.66f);
    float ao = evalContactAO(lights, lightCount, in.worldPos.xz);

    float3 keyL = SUN_DIRECT * (sunWrap * cShadow * in.sunSh * 0.46f);
    float3 ambL = skyAmb * ((0.20f + 0.34f * in.tipV) * mix(ao, 1.0f, in.tipV * 0.35f));
    float3 lit = albedo * (keyL + ambL)
        + float3(0.22f, 0.36f, 0.055f) * SUN_DIRECT * (backSun * 0.38f)
        + SUN_DIRECT * (sheen * 0.10f)
        + pointRGB * (0.14f + 0.24f * in.tipV);

    float4 haze = evalAerialHaze(dist, in.worldPos.y, -viewDir, sunDir, computeSkyAir(-viewDir, sunDir, u.sky_zenith_fog.rgb, u.sky_horizon_bloom.rgb));
    float3 finalColor = mix(lit, haze.rgb, haze.w);

    SceneMRTOut out;
    out.color = float4(max(finalColor, float3(0.0f)), 1.0f);
    out.emissiveAndEyeMask = float4(pointRGB * mix(0.020f, 0.064f, in.tipV) * (1.0f - haze.w), 0.0f);
    return out;
}

// MARK: - Pass 3b: Dainty Clustered Wildflowers (Varied Stems + Cursor & Creature Parting)

struct FlowerOut {
    float4 position [[position]];
    float3 worldPos;
    float2 quadUV;
    float part;
    float kind;
    float phase;
    float sunSh;
};

vertex FlowerOut flower_vs(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    constant FrameUniforms& u [[buffer(1)]],
    const device GrassInstance* grassInstances [[buffer(3)]],
    const device PointLight* lights [[buffer(4)]],
    texture2d<float, access::sample> bendTex [[texture(0)]],
    depth2d<float, access::sample> shadowTex [[texture(1)]]
) {
    GrassInstance g = grassInstances[iid];
    FlowerOut out;
    float3 basePos = g.pos_scale.xyz;
    float3 toCam = u.camera_pos_time.xyz - basePos;
    float dist = length(toCam);

    if (g.dir_phase_kind.w < 0.5f || dist > 68.0f) {
        out.position = float4(0.0f, 0.0f, 2.0f, 1.0f);
        out.worldPos = float3(0.0f);
        out.quadUV = float2(0.0f);
        out.part = 0.0f;
        out.kind = 0.0f;
        out.phase = 0.0f;
        out.sunSh = 1.0f;
        return out;
    }

    float scale = g.pos_scale.w;
    float2 lean = g.dir_phase_kind.xy;
    float phase = g.dir_phase_kind.z;
    float kind = g.dir_phase_kind.w;
    float time = u.camera_pos_time.w;
    float wind = u.viewport_wind.z;
    float farTaper = 1.0f - smoothstep(22.0f, 38.0f, length(basePos.xz));

    float2 rawBUV = float2((basePos.x - BEND_X_MIN) / BEND_X_SPAN, (basePos.z - BEND_Z_MIN) / BEND_Z_SPAN);
    float edgeFade = smoothstep(0.0f, 0.08f, rawBUV.x) * smoothstep(1.0f, 0.92f, rawBUV.x)
                   * smoothstep(0.0f, 0.08f, rawBUV.y) * smoothstep(1.0f, 0.92f, rawBUV.y);
    float2 bUV = clamp(rawBUV, float2(0.0f), float2(1.0f));
    float4 bSample = bendTex.sample(linearClampSampler, bUV, level(0.0f));
    float2 fieldBend = (bSample.rg * 2.0f - 1.0f) * (0.72f * edgeFade);
    float crush = bSample.b * (0.42f * edgeFade);

    float4 cur = u.cursor_world_radius;
    if (cur.w > 0.01f) {
        float2 cd = basePos.xz - cur.xz;
        float cdLen = length(cd);
        float cp = 1.0f - smoothstep(0.0f, cur.w, cdLen);
        if (cp > 0.01f && cdLen > 1.0e-4f) {
            fieldBend += (cd / cdLen) * (cp * cp * 1.18f);
            crush = max(crush, cp * 0.86f);
        }
    }

    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    for (uint i = 0u; i < min(lightCount, 16u); ++i) {
        float2 ld = basePos.xz - lights[i].pos_radius.xz;
        float lLen = length(ld);
        float lp = 1.0f - smoothstep(0.34f, 1.04f, lLen);
        if (lp > 0.01f && lLen > 1.0e-4f) {
            fieldBend += (ld / lLen) * (lp * 0.92f);
            crush = max(crush, lp * 0.56f);
        }
    }

    float gustWave = evalWindGust(basePos.xz, time, wind);
    float sway = (0.035f + gustWave * 0.24f) * wind + sin(time * 2.2f + phase) * 0.045f * wind;
    float2 totalBend = lean + float2(sway, sway * 0.55f) + fieldBend;
    float bMag = length(totalBend);
    float2 bDir = (bMag > 1.0e-4f) ? (totalBend / bMag) : float2(1.0f, 0.0f);
    float ang = clamp(bMag * 0.85f + crush * 0.90f, 0.0f, 1.32f);
    float headLen = (0.19f + fract(phase * 2.17f) * 0.22f) * scale * (0.4f + 0.6f * farTaper);
    float3 headPos = basePos + float3(bDir.x * headLen * sin(ang), max(0.025f, headLen * cos(ang)), bDir.y * headLen * sin(ang));

    float3 viewDir = safeNormalize(toCam);
    float2 camFwd2 = (dot(toCam.xz, toCam.xz) > 1.0e-5f) ? safeNormalize2(toCam.xz) : float2(0.0f, 1.0f);
    float3 camRight = float3(camFwd2.y, 0.0f, -camFwd2.x);
    float3 headUp = safeNormalize(float3(camFwd2.x * 0.55f, 0.84f, camFwd2.y * 0.55f));

    const float2 corners[6] = {
        float2(-1.0f, -1.0f), float2( 1.0f, -1.0f), float2(-1.0f,  1.0f),
        float2( 1.0f, -1.0f), float2( 1.0f,  1.0f), float2(-1.0f,  1.0f)
    };

    float3 worldPos;
    if (vid < 6u) {
        float2 c = corners[vid];
        float t = c.y * 0.5f + 0.5f;
        float stemHalfW = 0.009f * scale;
        worldPos = mix(basePos, headPos, t) + camRight * (c.x * stemHalfW);
        out.quadUV = float2(c.x, t);
        out.part = 0.0f;
    } else {
        float2 c = corners[vid - 6u];
        float blossomRad = 0.048f * scale * mix(1.0f, 1.48f, smoothstep(8.0f, 32.0f, dist)) * farTaper;
        worldPos = headPos
            + viewDir * (0.014f * scale)
            + camRight * (c.x * blossomRad)
            + headUp * (c.y * blossomRad * 0.86f);
        out.quadUV = c;
        out.part = 1.0f;
    }

    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    out.position = makeVP(u) * float4(worldPos, 1.0f);
    out.worldPos = worldPos;
    out.kind = kind;
    out.phase = phase;
    float sAn = evalSunShadow(lights, lightCount, basePos, sunDir);
    float sMap = sampleSunShadow4(shadowTex, basePos, float3(0.0f, 1.0f, 0.0f), sunDir);
    out.sunSh = min(sAn, sMap);
    return out;
}

fragment SceneMRTOut flower_fs(
    FlowerOut in [[stage_in]],
    constant FrameUniforms& u [[buffer(1)]],
    const device PointLight* lights [[buffer(4)]]
) {
    float3 viewVec = u.camera_pos_time.xyz - in.worldPos;
    float dist = length(viewVec);
    float3 viewDir = viewVec / max(dist, 1.0e-4f);
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    float3 skyAmb = u.fog_color_near.rgb;
    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    float3 pointRGB = evalPointLightsShadowed(lights, lightCount, in.worldPos, float3(0.0f, 1.0f, 0.0f), 0.78f);
    float cShadow = cloudShadow(in.worldPos.xz, u.camera_pos_time.w);
    float fTrans = safePow(clamp(dot(-viewDir, sunDir), 0.0f, 1.0f), 2.5f) * 0.28f * cShadow * in.sunSh;
    float3 shadeRgb = SUN_DIRECT * (0.32f * cShadow * in.sunSh + fTrans * 0.44f) + skyAmb * 0.42f;
    float4 haze = evalAerialHaze(dist, in.worldPos.y, -viewDir, sunDir, computeSkyAir(-viewDir, sunDir, u.sky_zenith_fog.rgb, u.sky_horizon_bloom.rgb));

    float3 col;
    float3 em = float3(0.0f);

    if (in.part < 0.5f) {
        float3 stemAlbedo = mix(float3(0.012f, 0.052f, 0.008f), float3(0.056f, 0.155f, 0.022f), in.quadUV.y);
        col = stemAlbedo * (SUN_DIRECT * (0.34f * cShadow * in.sunSh) + skyAmb * 0.28f) + pointRGB * 0.10f;
        em = pointRGB * 0.016f;
    } else {
        float2 p = in.quadUV;
        float r = length(p);
        float ang = atan2(p.y, p.x);
        float lobe = 0.66f + 0.32f * cos(ang * 5.0f + in.phase);
        float aa = max(fwidth(r), 0.02f);
        float petalMask = 1.0f - smoothstep(lobe - aa, lobe + aa, r);
        if (petalMask < 0.04f) {
            discard_fragment();
        }
        float centerMask = 1.0f - smoothstep(0.26f - aa, 0.32f + aa, r);
        bool isWarm = (in.kind > 1.5f);
        float3 petalBase = isWarm ? float3(0.94f, 0.82f, 0.52f) : float3(0.88f, 0.88f, 0.90f);
        float3 petalCol = petalBase * mix(0.80f, 1.02f, smoothstep(0.26f, 0.80f, r)) * shadeRgb + pointRGB * 0.14f;
        float3 discCol = float3(0.88f, 0.48f, 0.04f) * shadeRgb;
        col = mix(petalCol, discCol, centerMask);
        em = pointRGB * 0.028f;
    }

    float fBlend = (in.part < 0.5f) ? haze.w : (haze.w * 0.72f);
    SceneMRTOut out;
    out.color = float4(max(mix(col, haze.rgb, fBlend), float3(0.0f)), 1.0f);
    out.emissiveAndEyeMask = float4(em * (1.0f - haze.w), 0.0f);
    return out;
}

// MARK: - Pass 4: Grounded Velvety Companions + Progressive Cloud-to-Creature Morph

struct CharOut {
    float4 position [[position]];
    float3 worldPos;
    float3 worldNormal;
    float3 albedo;
    float3 emissive;
    float roughness;
    float vertShade;
    float matID;
    float cloudMorph;
    float localY;
};

vertex CharOut character_vs(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    const device Vertex3D* vertices [[buffer(0)]],
    constant FrameUniforms& u [[buffer(1)]],
    const device MeshInstance* instances [[buffer(2)]]
) {
    Vertex3D v = vertices[vid];
    MeshInstance inst = instances[iid];
    float cloudMorph = clamp(inst.emissive_metallic.w, 0.0f, 1.0f);
    CharOut out;
    if (cloudMorph >= 0.72f) {
        out.position = float4(2.0f, 2.0f, 2.0f, 1.0f);
        out.worldPos = float3(0.0f);
        out.worldNormal = float3(0.0f, 1.0f, 0.0f);
        out.albedo = float3(0.0f);
        out.emissive = float3(0.0f);
        out.roughness = 0.5f;
        out.vertShade = 1.0f;
        out.matID = 0.0f;
        out.cloudMorph = cloudMorph;
        out.localY = 0.0f;
        return out;
    }

    float3 localP = v.pos_u.xyz;
    float3 localN = v.norm_v.xyz;
    float matID = v.color.w;
    float origY = localP.y;
    float t = u.camera_pos_time.w;
    float entId = inst.params.w;
    float squashP = inst.params.z - 1.0f;

    // Soft-body ear/tip flop driven by squash velocity proxy and meadow breeze.
    if (cloudMorph < 0.5f && (matID < 0.5f || matID > 2.5f) && origY > 0.62f) {
        float earW = smoothstep(0.62f, 1.08f, origY);
        float sway = sin(t * 2.8f + entId * 2.13f) * 0.022f * u.viewport_wind.z + squashP * 0.095f;
        localP.x += sway * earW;
        localP.y -= abs(squashP) * 0.055f * earW;
        localP.z += cos(t * 2.3f + entId * 1.41f) * 0.016f * u.viewport_wind.z * earW;
    }
    // Staggered organic eye blinks & subtle cursor gaze nudge.
    if (matID > 0.5f && matID < 2.5f && cloudMorph < 0.44f) {
        float blinkPhase = fract((t + hash21(float2(entId * 3.17f, 7.9f)) * 9.0f) / 4.2f);
        float blinkT = smoothstep(0.0f, 0.015f, blinkPhase) * (1.0f - smoothstep(0.015f, 0.032f, blinkPhase));
        float blinkScale = mix(1.0f, 0.14f, blinkT);
        localP.y = 0.43f + (localP.y - 0.43f) * blinkScale;
        float4 cur = u.cursor_world_radius;
        if (cur.w > 0.01f) {
            float3 delta = cur.xyz - inst.model_col3.xyz;
            float2 gaze = clamp(float2(delta.x, delta.y) * 0.008f, float2(-0.018f), float2(0.018f));
            localP.x += gaze.x;
            localP.y += gaze.y * 0.55f;
        }
    }

    if (cloudMorph > 0.001f) {
        if (matID > 0.5f && matID < 2.5f) {
            float eyeVis = smoothstep(0.44f, 0.16f, cloudMorph);
            localP = mix(float3(0.0f, 0.44f, 0.0f), localP, eyeVis);
        } else {
            float emerge = smoothstep(0.72f, 0.20f, cloudMorph);
            localP = mix(float3(0.0f, 0.44f, 0.0f), localP, 0.22f + 0.78f * emerge);
        }
    }

    float4 world = makeModel(inst) * float4(localP, 1.0f);

    out.position = makeVP(u) * world;
    out.worldPos = world.xyz;
    out.worldNormal = transformNormalSafe(inst, localN);
    out.albedo = inst.albedo_roughness.rgb;
    out.emissive = inst.emissive_metallic.rgb;
    out.roughness = clamp(inst.albedo_roughness.w, 0.05f, 1.0f);
    out.vertShade = v.color.x;
    out.matID = matID;
    out.cloudMorph = cloudMorph;
    out.localY = origY;
    return out;
}

fragment SceneMRTOut character_fs(
    CharOut in [[stage_in]],
    constant FrameUniforms& u [[buffer(1)]],
    const device PointLight* lights [[buffer(4)]],
    depth2d<float, access::sample> shadowTex [[texture(2)]]
) {
    if (in.cloudMorph >= 0.72f) discard_fragment();
    float3 n = safeNormalize(in.worldNormal);
    float3 viewDir = safeNormalize(u.camera_pos_time.xyz - in.worldPos);
    if (dot(n, viewDir) < 0.0f) {
        n = -n;
    }

    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    float3 skyAmb = u.fog_color_near.rgb;
    float3 gBounce = u.ground_ambient_exposure.rgb;
    float ndl = clamp(dot(n, sunDir), 0.0f, 1.0f);
    float ndv = clamp(dot(n, viewDir), 0.0f, 1.0f);
    SceneMRTOut out;

    float3 linAlbedo = pow(max(in.albedo, float3(1.0e-5f)), float3(2.15f));
    float3 linEmissive = pow(max(in.emissive, float3(1.0e-5f)), float3(2.0f));

    if (in.matID > 0.5f && in.matID < 2.5f) {
        if (in.cloudMorph >= 0.44f) discard_fragment();
        float eyeVis = smoothstep(0.44f, 0.16f, in.cloudMorph);
        if (in.matID > 1.5f) {
            out.color = float4(0.96f, 0.96f, 0.98f, 1.0f);
            out.emissiveAndEyeMask = float4(0.08f * eyeVis, 0.08f * eyeVis, 0.08f * eyeVis, 0.0f);
            return out;
        }
        float rim = safePow(1.0f - ndv, 4.0f) * 0.025f;
        out.color = float4(float3(0.004f, 0.005f, 0.008f) + linAlbedo * rim, 1.0f);
        out.emissiveAndEyeMask = float4(0.0f, 0.0f, 0.0f, eyeVis);
        return out;
    }

    float3 tint = linAlbedo;
    bool isAccent = in.matID > 2.5f;
    if (isAccent) {
        tint = mix(linAlbedo, float3(0.94f, 0.96f, 0.98f), 0.42f);
    }

    // Grounded contact shadow, dappled canopy shadow reception, emerald grass bounce & subsurface ear glow.
    float bellyAO = mix(0.52f, 1.0f, smoothstep(-0.02f, 0.24f, in.localY));
    float grassWrap = (1.0f - smoothstep(0.0f, 0.26f, in.localY)) * 0.46f;
    float sMap = mix(0.55f, 1.0f, sampleSunShadow12(shadowTex, in.worldPos, n, sunDir, in.position.xy));

    float wrapDiff = 0.24f + 0.76f * ndl;
    float fresnel = safePow(1.0f - ndv, 2.2f);
    float velvet = safePow(1.0f - ndv, 1.8f) * 0.24f;
    float sunRim = safePow(1.0f - ndv, 2.8f) * smoothstep(-0.15f, 0.80f, dot(n, sunDir) + 0.30f) * sMap;
    float sssEars = safePow(clamp(dot(-viewDir, sunDir), 0.0f, 1.0f), 3.0f) * smoothstep(0.45f, 1.05f, in.localY) * sMap;
    float innerCore = safePow(ndv, 1.35f);
    float spec = safePow(clamp(dot(n, safeNormalize(sunDir + viewDir)), 0.0f, 1.0f), 24.0f) * 0.14f * sMap;
    float3 skyFill = skyAmb * ((0.45f + 0.55f * clamp(n.y, 0.0f, 1.0f)) * 0.38f);
    float3 meadowBounce = gBounce * (clamp(-n.y, 0.0f, 1.0f) * 0.36f + grassWrap);
    float3 keyL = SUN_DIRECT * (wrapDiff * 0.36f * in.vertShade * sMap);
    float3 bodyCol = tint * ((keyL + skyFill + float3(0.24f) * innerCore) * bellyAO + meadowBounce)
        + SUN_DIRECT * ((sunRim * 0.32f + spec) * bellyAO)
        + mix(tint, float3(1.0f, 0.90f, 0.72f), 0.45f) * SUN_DIRECT * (sssEars * 0.28f)
        + (tint * 0.5f + skyAmb * 0.25f) * (velvet * bellyAO);
    float3 glowCol = (linEmissive * (0.14f + fresnel * 1.15f) + (isAccent ? tint * 0.18f : float3(0.0f))) * mix(0.45f, 1.0f, bellyAO);
    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    float3 peerLight = evalPointLightsShadowed(lights, lightCount, in.worldPos, n, 0.35f);
    float3 creatureCol = bodyCol + glowCol + peerLight * tint * 0.04f;

    if (in.cloudMorph > 0.001f) {
        float3 puffTop = SUN_DIRECT * 0.50f + float3(0.28f, 0.27f, 0.25f);
        float3 puffBase = skyAmb * 0.52f + float3(0.16f, 0.20f, 0.30f);
        float3 cloudLit = mix(puffBase, puffTop, smoothstep(-0.35f, 0.85f, dot(n, sunDir) * 0.68f + n.y * 0.44f));
        float3 silver = SUN_DIRECT * (safePow(1.0f - ndv, 2.4f) * 0.30f);
        float cm = smoothstep(0.08f, 0.64f, in.cloudMorph);
        float tintLeak = (1.0f - smoothstep(0.32f, 0.68f, in.cloudMorph)) * 0.26f;
        float3 cloudCol = cloudLit + silver + linAlbedo * tintLeak;
        out.color = float4(mix(creatureCol, cloudCol, cm), 1.0f);
        out.emissiveAndEyeMask = float4(mix(glowCol, float3(0.05f, 0.05f, 0.04f), cm), 0.0f);
        return out;
    }

    out.color = float4(creatureCol, 1.0f);
    out.emissiveAndEyeMask = float4(glowCol, 0.0f);
    return out;
}

// MARK: - Pass 4c: Sunlit Floating Air Particles (220 procedural motes)

struct ParticleOut {
    float4 position [[position]];
    float2 uv;
    float3 color;
};

vertex ParticleOut particle_vs(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    constant FrameUniforms& u [[buffer(1)]],
    const device PointLight* lights [[buffer(4)]]
) {
    float fi = float(iid);
    float s0 = hash21(float2(fi * 1.37f, 11.3f));
    float s1 = hash21(float2(fi * 2.13f, 37.9f));
    float s2 = hash21(float2(fi * 3.71f, 71.1f));
    float s3 = hash21(float2(fi * 5.09f, 97.7f));

    float t = u.camera_pos_time.w;
    float wind = u.viewport_wind.z;
    float baseWx = fract(s0 + t * (0.014f + s2 * 0.018f) * wind) * 24.0f - 12.0f + cos(t * (0.45f + s2 * 0.6f) + s1 * 27.1f) * 0.35f;
    float baseWz = fract(s1 + t * (0.006f + s3 * 0.009f) * wind) * 18.0f - 11.0f;
    float pGust = evalWindGust(float2(baseWx, baseWz), t, wind);
    float wx = baseWx + pGust * (0.28f + 0.35f * s2);
    float wz = baseWz + pGust * 0.14f;
    float wy = 0.40f + s2 * 4.6f + sin(t * (0.65f + s3 * 0.9f) + s0 * 31.4f) * 0.28f + pGust * 0.18f;
    float3 center = float3(wx, wy, wz);

    float3 camP = u.camera_pos_time.xyz;
    float3 toCam = camP - center;
    float dist = length(toCam);
    float3 camFwd = safeNormalize(toCam);
    float3 camRight = safeNormalize(cross(float3(0.0f, 1.0f, 0.0f), camFwd));
    float3 camUp = safeNormalize(cross(camFwd, camRight));
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);

    float2 quad[6] = {
        float2(-1.0f, -1.0f), float2( 1.0f, -1.0f), float2(-1.0f,  1.0f),
        float2( 1.0f, -1.0f), float2( 1.0f,  1.0f), float2(-1.0f,  1.0f)
    };
    float2 q = quad[vid];
    float rad = (0.016f + s3 * 0.026f) * (1.0f + smoothstep(5.5f, 1.4f, dist) * 2.4f);
    float3 wp = center + (camRight * q.x + camUp * q.y) * rad;

    float shimmer = 0.55f + 0.45f * sin(t * (1.8f + s3 * 2.6f) + s0 * 41.2f);
    float mie = 0.72f + 0.95f * safePow(clamp(dot(-camFwd, sunDir), 0.0f, 1.0f), 2.5f);
    float alphaEnv = smoothstep(0.9f, 2.2f, dist) * (1.0f - smoothstep(13.0f, 19.0f, dist)) * 0.62f;
    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    float3 peerGlow = evalPointLightsShadowed(lights, lightCount, center, float3(0.0f, 1.0f, 0.0f), 0.9f);

    ParticleOut out;
    out.position = makeVP(u) * float4(wp, 1.0f);
    out.uv = q;
    out.color = (float3(1.15f, 0.96f, 0.62f) * (shimmer * mie) + peerGlow * 0.14f) * alphaEnv;
    return out;
}

fragment SceneMRTOut particle_fs(ParticleOut in [[stage_in]]) {
    float r2 = dot(in.uv, in.uv);
    if (r2 >= 1.0f) discard_fragment();
    float fall = exp(-r2 * 4.8f) * (1.0f - r2);
    SceneMRTOut out;
    out.color = float4(in.color * fall, 0.0f);
    out.emissiveAndEyeMask = float4(0.0f);
    return out;
}

// MARK: - Post-Processing: TAA, Karis 5-Tap, Dual-Kawase Bloom, 32-Tap Hex Bokeh, Shafts, AgX Punchy

struct PostOut {
    float4 position [[position]];
    float2 uv;
};

vertex PostOut post_vs(uint vid [[vertex_id]]) {
    float2 grid = float2(float((vid << 1) & 2u), float(vid & 2u));
    PostOut out;
    out.position = float4(grid * 2.0f - 1.0f, 0.0f, 1.0f);
    out.uv = float2(grid.x, 1.0f - grid.y);
    return out;
}

fragment float4 taa_fs(
    PostOut in [[stage_in]],
    texture2d<float, access::sample> currTex [[texture(0)]],
    texture2d<float, access::sample> histTex [[texture(1)]],
    depth2d<float, access::sample> depthTex [[texture(2)]],
    constant PostExtra& pe [[buffer(6)]]
) {
    uint w = max(currTex.get_width(), 1u);
    uint h = max(currTex.get_height(), 1u);
    int2 maxC = int2(int(w) - 1, int(h) - 1);
    float2 dimsF = float2(float(w), float(h));
    int2 cCoord = clamp(int2(in.uv * dimsF), int2(0, 0), maxC);
    float4 curr = currTex.read(uint2(cCoord));
    float3 currRgb = max(curr.rgb, float3(0.0f));

    float rawZ = depthTex.read(uint2(cCoord));
    float zReproj = (rawZ >= 0.9998f) ? 0.9995f : rawZ;
    float2 ndc = float2(in.uv.x * 2.0f - 1.0f, 1.0f - in.uv.y * 2.0f);
    float4x4 currInvVP = float4x4(pe.curr_inv_vp_col0, pe.curr_inv_vp_col1, pe.curr_inv_vp_col2, pe.curr_inv_vp_col3);
    float4x4 prevVP = float4x4(pe.prev_vp_col0, pe.prev_vp_col1, pe.prev_vp_col2, pe.prev_vp_col3);

    float4 wp4 = currInvVP * float4(ndc, zReproj, 1.0f);
    float3 wp = wp4.xyz / max(wp4.w, 1.0e-5f);
    float4 prevCl = prevVP * float4(wp, 1.0f);
    float2 prevNdc = prevCl.xy / max(prevCl.w, 1.0e-5f);
    float2 prevUv = float2(prevNdc.x * 0.5f + 0.5f, 0.5f - prevNdc.y * 0.5f);

    bool oob = prevCl.w <= 1.0e-4f || prevUv.x < 0.0f || prevUv.x > 1.0f || prevUv.y < 0.0f || prevUv.y > 1.0f;
    if (oob || pe.jitter_reset.w > 0.5f) {
        return float4(currRgb, curr.a);
    }

    float3 m1 = float3(0.0f);
    float3 m2 = float3(0.0f);
    for (int dy = -1; dy <= 1; ++dy) {
        for (int dx = -1; dx <= 1; ++dx) {
            int2 nc = clamp(cCoord + int2(dx, dy), int2(0, 0), maxC);
            float3 yc = rgbToYCoCg(max(currTex.read(uint2(nc)).rgb, float3(0.0f)));
            m1 += yc;
            m2 += yc * yc;
        }
    }
    float3 mean = m1 / 9.0f;
    float3 varC = max(m2 / 9.0f - mean * mean, float3(0.0f));
    float3 stddev = sqrt(varC) * 1.15f;
    float3 boxMin = mean - stddev;
    float3 boxMax = mean + stddev;

    float3 histRgb = max(histTex.sample(linearClampSampler, prevUv, level(0.0f)).rgb, float3(0.0f));
    float3 histYc = clamp(rgbToYCoCg(histRgb), boxMin, boxMax);
    float3 clippedHist = ycocgToRgb(histYc);

    float velPx = length((in.uv - prevUv) * dimsF);
    float alpha = mix(0.14f, 0.40f, clamp(velPx * 0.25f, 0.0f, 1.0f));
    return float4(mix(clippedHist, currRgb, alpha), curr.a);
}

fragment float4 bloom_downsample_fs(
    PostOut in [[stage_in]],
    texture2d<float, access::sample> emissiveTex [[texture(0)]]
) {
    float2 tx = 1.0f / float2(max(emissiveTex.get_width(), 1u), max(emissiveTex.get_height(), 1u));
    float2 uv = in.uv;
    float3 c0 = max(emissiveTex.sample(linearClampSampler, uv, level(0.0f)).rgb, float3(0.0f));
    float3 c1 = max(emissiveTex.sample(linearClampSampler, uv + float2(-tx.x, -tx.y), level(0.0f)).rgb, float3(0.0f));
    float3 c2 = max(emissiveTex.sample(linearClampSampler, uv + float2( tx.x, -tx.y), level(0.0f)).rgb, float3(0.0f));
    float3 c3 = max(emissiveTex.sample(linearClampSampler, uv + float2(-tx.x,  tx.y), level(0.0f)).rgb, float3(0.0f));
    float3 c4 = max(emissiveTex.sample(linearClampSampler, uv + float2( tx.x,  tx.y), level(0.0f)).rgb, float3(0.0f));
    float w0 = 1.0f / (1.0f + lumaHdr(c0));
    float w1 = 1.0f / (1.0f + lumaHdr(c1));
    float w2 = 1.0f / (1.0f + lumaHdr(c2));
    float w3 = 1.0f / (1.0f + lumaHdr(c3));
    float w4 = 1.0f / (1.0f + lumaHdr(c4));
    float3 outC = (c0 * w0 * 2.0f + c1 * w1 + c2 * w2 + c3 * w3 + c4 * w4) / max(w0 * 2.0f + w1 + w2 + w3 + w4, 1.0e-4f);
    return float4(outC, 1.0f);
}

fragment float4 kawase_down_fs(
    PostOut in [[stage_in]],
    texture2d<float, access::sample> srcTex [[texture(0)]],
    constant PostParams& params [[buffer(5)]]
) {
    float2 h = params.values.xy;
    float3 sum = srcTex.sample(linearClampSampler, in.uv, level(0.0f)).rgb * 4.0f;
    sum += srcTex.sample(linearClampSampler, in.uv + float2(-h.x, -h.y), level(0.0f)).rgb;
    sum += srcTex.sample(linearClampSampler, in.uv + float2( h.x, -h.y), level(0.0f)).rgb;
    sum += srcTex.sample(linearClampSampler, in.uv + float2(-h.x,  h.y), level(0.0f)).rgb;
    sum += srcTex.sample(linearClampSampler, in.uv + float2( h.x,  h.y), level(0.0f)).rgb;
    return float4(sum * 0.125f, 1.0f);
}

fragment float4 kawase_up_fs(
    PostOut in [[stage_in]],
    texture2d<float, access::sample> srcTex [[texture(0)]],
    constant PostParams& params [[buffer(5)]]
) {
    float2 h = params.values.xy;
    float3 sum = srcTex.sample(linearClampSampler, in.uv + float2(-h.x * 2.0f, 0.0f), level(0.0f)).rgb;
    sum += srcTex.sample(linearClampSampler, in.uv + float2(-h.x,  h.y), level(0.0f)).rgb * 2.0f;
    sum += srcTex.sample(linearClampSampler, in.uv + float2( 0.0f,  h.y * 2.0f), level(0.0f)).rgb;
    sum += srcTex.sample(linearClampSampler, in.uv + float2( h.x,  h.y), level(0.0f)).rgb * 2.0f;
    sum += srcTex.sample(linearClampSampler, in.uv + float2( h.x * 2.0f, 0.0f), level(0.0f)).rgb;
    sum += srcTex.sample(linearClampSampler, in.uv + float2( h.x, -h.y), level(0.0f)).rgb * 2.0f;
    sum += srcTex.sample(linearClampSampler, in.uv + float2( 0.0f, -h.y * 2.0f), level(0.0f)).rgb;
    sum += srcTex.sample(linearClampSampler, in.uv + float2(-h.x, -h.y), level(0.0f)).rgb * 2.0f;
    return float4(sum * (params.values.z / 12.0f), 1.0f);
}

fragment float4 bloom_blur_fs(
    PostOut in [[stage_in]],
    texture2d<float, access::sample> srcTex [[texture(0)]],
    constant PostParams& params [[buffer(5)]]
) {
    float2 dir = params.values.xy * params.values.z;
    const float w0 = 0.2270270270f;
    const float w1 = 0.1945945946f;
    const float w2 = 0.1216216216f;
    const float w3 = 0.0540540541f;
    const float w4 = 0.0162162162f;

    float3 sum = srcTex.sample(linearClampSampler, in.uv).rgb * w0;
    sum += srcTex.sample(linearClampSampler, in.uv + dir * 1.0f).rgb * w1;
    sum += srcTex.sample(linearClampSampler, in.uv - dir * 1.0f).rgb * w1;
    sum += srcTex.sample(linearClampSampler, in.uv + dir * 2.0f).rgb * w2;
    sum += srcTex.sample(linearClampSampler, in.uv - dir * 2.0f).rgb * w2;
    sum += srcTex.sample(linearClampSampler, in.uv + dir * 3.0f).rgb * w3;
    sum += srcTex.sample(linearClampSampler, in.uv - dir * 3.0f).rgb * w3;
    sum += srcTex.sample(linearClampSampler, in.uv + dir * 4.0f).rgb * w4;
    sum += srcTex.sample(linearClampSampler, in.uv - dir * 4.0f).rgb * w4;
    return float4(sum, 1.0f);
}

static inline float linearizeMetalDepth(float z, float zNear, float zFar) {
    return (zNear * zFar) / max(zFar - z * (zFar - zNear), 1.0e-4f);
}

fragment float4 tonemap_composite_fs(
    PostOut in [[stage_in]],
    constant FrameUniforms& u [[buffer(1)]],
    texture2d<float, access::sample> sceneTex [[texture(0)]],
    texture2d<float, access::sample> bloomTex [[texture(1)]],
    texture2d<float, access::sample> emissiveTex [[texture(2)]],
    depth2d<float, access::sample> depthTex [[texture(3)]],
    texture2d<float, access::sample> dofTex [[texture(4)]],
    constant PostParams& params [[buffer(5)]],
    constant PostExtra& pe [[buffer(6)]]
) {
    float exposure = params.values.x;
    float bloomStrength = params.values.y;
    float vignetteStrength = params.values.z;

    float eyeMask = clamp(emissiveTex.sample(linearClampSampler, in.uv, level(0.0f)).a, 0.0f, 1.0f);
    uint dW = max(depthTex.get_width(), 1u);
    uint dH = max(depthTex.get_height(), 1u);
    int2 maxC = int2(int(dW) - 1, int(dH) - 1);
    float2 dDimsF = float2(float(dW), float(dH));
    int2 dCoord = clamp(int2(in.uv * dDimsF), int2(0, 0), maxC);
    float rawZ = depthTex.read(uint2(dCoord));
    float zNear = max(u.fog_color_near.w, 0.05f);
    float zFar = max(u.bloom_tint_far.w, 20.0f);
    float linZ = linearizeMetalDepth(rawZ, zNear, zFar);
    float focusZ = clamp(length(u.camera_pos_time.xyz - float3(0.0f, 0.98f, -0.15f)), 3.2f, 28.0f);
    float deadFg = 0.14f * focusZ;
    float deadBg = 0.28f * focusZ;
    float fgCoC = smoothstep(focusZ - deadFg, max(focusZ - 0.62f * focusZ, 0.2f), linZ) * 0.96f;
    float bgStart = focusZ + deadBg;
    float bgNorm = clamp((linZ - bgStart) / max(linZ + focusZ * 0.35f, 1.0f), 0.0f, 1.0f);
    float distScale = clamp(9.2f / max(focusZ, 3.2f), 0.42f, 1.10f);
    float rawBg = bgNorm * bgNorm * 0.62f * distScale;
    // Keep sculpted sky & cumulus clouds razor crisp while letting distant valley soften naturally.
    float bgCoC = (rawZ >= 0.9998f) ? min(0.07f * distScale, 0.08f) : rawBg;

    float2 texel = 1.0f / float2(max(sceneTex.get_width(), 1u), max(sceneTex.get_height(), 1u));
    float fgDil = 0.0f;
    for (int di = 0; di < 8; ++di) {
        float angD = float(di) * 0.78539816f;
        float2 dUv = clamp(in.uv + float2(cos(angD), sin(angD)) * texel * 6.5f, float2(0.0f), float2(1.0f));
        int2 dc = clamp(int2(dUv * dDimsF), int2(0, 0), maxC);
        float sz = linearizeMetalDepth(depthTex.read(uint2(dc)), zNear, zFar);
        if (sz < linZ - 0.15f) {
            float nFg = smoothstep(focusZ - deadFg, max(focusZ - 0.62f * focusZ, 0.2f), sz) * 0.96f;
            fgDil = max(fgDil, nFg * 0.78f);
        }
    }
    float fgEff = max(fgCoC, fgDil);
    float coc = max(fgEff, bgCoC) * (1.0f - eyeMask);
    float rot = ignJitter(in.position.xy) * 6.2831853f;

    float3 sharpCol = max(sceneTex.sample(linearClampSampler, in.uv, level(0.0f)).rgb, float3(0.0f));
    float3 sceneCol = sharpCol;
    if (coc > 0.008f) {
        const float GOLDEN_ANGLE = 2.39996323f;
        float maxRad = coc * 14.5f;
        bool gatherBg = bgCoC > fgEff;
        float centerW = 1.0f - smoothstep(0.08f, 0.45f, coc) * 0.68f;
        float3 discAcc = sharpCol * centerW;
        float wSum = centerW;
        for (int i = 0; i < 32; ++i) {
            float fi = float(i) + 0.5f;
            float ang = fi * GOLDEN_ANGLE + rot;
            float apMod = 1.0f + 0.06f * cos(6.0f * ang);
            float rTap = sqrt(fi / 32.0f) * maxRad * apMod;
            float2 sUv = clamp(in.uv + float2(cos(ang), sin(ang)) * texel * rTap, float2(0.0f), float2(1.0f));
            int2 sc = clamp(int2(sUv * dDimsF), int2(0, 0), maxC);
            float sZ = linearizeMetalDepth(depthTex.read(uint2(sc)), zNear, zFar);
            float depthOk = gatherBg ? smoothstep(focusZ + deadBg * 0.25f, bgStart + 0.6f, sZ) : 1.0f;
            float3 sCol = max(sceneTex.sample(linearClampSampler, sUv, level(0.0f)).rgb, float3(0.0f));
            float wLuma = 1.0f + smoothstep(0.65f, 2.2f, lumaHdr(sCol)) * 1.4f;
            float tapW = mix(0.02f, 1.0f, depthOk) * wLuma;
            discAcc += sCol * tapW;
            wSum += tapW;
        }
        discAcc *= (1.0f / max(wSum, 1.0e-4f));
        float2 dUv0 = float2(cos(rot), sin(rot)) * texel * 1.35f;
        float2 dUv1 = float2(-dUv0.y, dUv0.x);
        float3 wideBlur = max((
            dofTex.sample(linearClampSampler, clamp(in.uv + dUv0, float2(0.0f), float2(1.0f)), level(0.0f)).rgb +
            dofTex.sample(linearClampSampler, clamp(in.uv - dUv0, float2(0.0f), float2(1.0f)), level(0.0f)).rgb +
            dofTex.sample(linearClampSampler, clamp(in.uv + dUv1, float2(0.0f), float2(1.0f)), level(0.0f)).rgb +
            dofTex.sample(linearClampSampler, clamp(in.uv - dUv1, float2(0.0f), float2(1.0f)), level(0.0f)).rgb
        ) * 0.25f, float3(0.0f));
        float bgClean = clamp(wSum / 33.0f, 0.0f, 1.0f);
        float wideW = smoothstep(0.54f, 0.96f, coc) * (gatherBg ? smoothstep(0.68f, 0.96f, bgClean) : 0.72f);
        sceneCol = mix(discAcc, wideBlur, wideW);
    }

    // 12-tap screen-space crepuscular sun shafts filtering through trees & cumulus clouds.
    float sunFace = pe.sun_uv_info.z;
    float3 shafts = float3(0.0f);
    if (sunFace > 0.02f) {
        float2 sunUv = pe.sun_uv_info.xy;
        float2 deltaS = (sunUv - in.uv) * (0.78f / 12.0f);
        float2 sUv = in.uv + deltaS * ignJitter(in.position.xy + float2(17.3f, 9.1f));
        float decay = 1.0f;
        float sAcc = 0.0f;
        for (int si = 0; si < 12; ++si) {
            sUv = clamp(sUv + deltaS, float2(0.0f), float2(1.0f));
            int2 scI = clamp(int2(sUv * dDimsF), int2(0, 0), maxC);
            float sz = depthTex.read(uint2(scI));
            float skyHit = (sz >= 0.9995f) ? 1.0f : 0.0f;
            float sl = lumaHdr(sceneTex.sample(linearClampSampler, sUv, level(0.0f)).rgb);
            sAcc += skyHit * clamp(sl - 0.55f, 0.0f, 2.5f) * decay;
            decay *= 0.88f;
        }
        shafts = float3(1.00f, 0.90f, 0.72f) * (sAcc * (sunFace * 0.026f));
    }

    float3 bloomCol = bloomTex.sample(linearClampSampler, in.uv, level(0.0f)).rgb;
    float eyeAttenuation = 1.0f - eyeMask * 0.96f;
    float3 col = (sceneCol + bloomCol * u.bloom_tint_far.rgb * (bloomStrength * eyeAttenuation) + shafts) * exposure;
    col = agxPunchy(col);

    float2 vUv = (in.uv - float2(0.5f, 0.48f)) * float2(1.05f, 1.0f);
    float vig = 1.0f - smoothstep(0.45f, 0.98f, dot(vUv, vUv)) * vignetteStrength;
    col *= vig;

    // agxPunchy outputs linear [0, 1] for bgra8Unorm_srgb swapchain encoding.
    return float4(col, 1.0f);
}
