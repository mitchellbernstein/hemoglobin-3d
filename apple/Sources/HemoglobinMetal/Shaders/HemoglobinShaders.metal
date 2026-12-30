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
// Hemoglobin-3D v5 Metal 3.x Shaders
// Dramatic Golden-Hour Sky, 5-Quad Hovering Volumetric Low Clouds + Tether,
// 3-Range Gradient-Perlin Alpine Massif, Endless Procedural Meadow Canopy,
// Grounded Companions with Progressive Cloud Morph, Depth-Aware Front/Back DoF
// ============================================================================

constant float BEND_X_MIN = -10.5f;
constant float BEND_X_SPAN = 21.0f;
constant float BEND_Z_MIN = -9.5f;
constant float BEND_Z_SPAN = 18.0f;

constant float3 CLOUD_ORIGIN = float3(0.0f, 26.0f, -98.0f);
constant float3 CLOUD_SPAN = float3(196.0f, 38.0f, 66.0f);
constant float3 SUN_DIRECT = float3(3.45f, 2.25f, 1.35f);
constant float3 SKY_BELOW = float3(0.14f, 0.24f, 0.38f);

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

static inline float evalSunShadow(const device PointLight* lights, uint lightCount, float3 worldP, float3 sunDir) {
    float minShadow = 1.0f;
    uint cnt = min(lightCount, 16u);
    for (uint i = 0u; i < cnt; ++i) {
        float3 oc = lights[i].pos_radius.xyz - worldP;
        float t = dot(oc, sunDir);
        if (t > 0.02f) {
            float3 perp = oc - sunDir * t;
            float d = length(perp);
            float sh = smoothstep(0.24f, 0.56f, d);
            minShadow = min(minShadow, sh);
        }
    }
    return mix(0.18f, 1.0f, minShadow);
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
                    occ = min(occ, smoothstep(0.20f, 0.50f, dPerp));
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
        ao *= mix(0.28f, 1.0f, smoothstep(0.03f, 0.56f, dist2));
    }
    return ao;
}

static inline float3 acesTonemap(float3 x) {
    const float a = 2.51f;
    const float b = 0.03f;
    const float c = 2.43f;
    const float d = 0.59f;
    const float e = 0.14f;
    float3 v = clamp(x, 0.0f, 100.0f);
    return clamp((v * (a * v + b)) / (v * (c * v + d) + e), 0.0f, 1.0f);
}

static inline float hgPhase(float mu, float g) {
    float g2 = g * g;
    float denom = max(1.0f + g2 - 2.0f * g * mu, 0.02f);
    return (1.0f - g2) / (4.0f * 3.14159265f * denom * sqrt(denom));
}

static inline float3 computeSkyAir(float3 rayDir, float3 sunDir, float3 zenith, float3 horizonIn) {
    float3 rd = safeNormalize(rayDir);
    float mu = clamp(dot(rd, sunDir), -1.0f, 1.0f);
    float y = rd.y + 0.032f;
    float fall = sqrt(0.0014f + y * y);
    float3 azureMid = mix(zenith * 1.35f + float3(0.02f, 0.14f, 0.24f), float3(0.15f, 0.42f, 0.88f), 0.55f);
    float3 sunHorizon = horizonIn * float3(1.14f, 0.90f, 0.68f);
    float3 antiHorizon = mix(float3(0.42f, 0.52f, 0.80f), horizonIn * float3(0.82f, 0.72f, 0.86f), 0.48f);
    float3 horizon = mix(antiHorizon, sunHorizon, smoothstep(-0.35f, 0.85f, mu));

    float band = exp(-5.6f * fall);
    float3 upper = mix(zenith, azureMid, exp(-2.4f * max(y, 0.0f)));
    float3 high = mix(upper, horizon, band);
    float3 low = mix(SKY_BELOW, horizon, exp(-5.2f * fall));
    float3 air = mix(low, high, smoothstep(-0.09f, 0.06f, y));

    float a = max(0.0f, 1.0f - mu);
    air += SUN_DIRECT * (0.055f * exp(-3.4f * a) + 0.22f * exp(-20.0f * a));
    air += float3(0.36f, 0.18f, 0.08f) * (exp(-14.0f * abs(y)) * smoothstep(-0.2f, 0.9f, mu) * 0.42f);
    return max(air, float3(0.0f));
}

static inline float4 hoverCloudCenter(uint idx, float timeSec) {
    float3 base = float3(-4.8f, 3.65f, -9.0f);
    float rx = 1.85f;
    float ph = 0.4f;
    if (idx == 1u) {
        base = float3(3.9f, 3.85f, -9.4f);
        rx = 2.05f;
        ph = 1.9f;
    } else if (idx == 2u) {
        base = float3(-9.8f, 5.20f, -14.8f);
        rx = 2.65f;
        ph = 3.2f;
    } else if (idx >= 3u) {
        base = float3(-0.35f, 3.15f, -11.5f);
        rx = 1.65f;
        ph = 4.7f;
    }
    float dx = sin(timeSec * 0.22f + ph * 1.7f) * 0.25f;
    float dy = sin(timeSec * 0.55f + ph) * 0.16f;
    return float4(base.x + dx, base.y + dy, base.z, rx);
}

static inline float3 hoverCloudRadii(uint idx) {
    if (idx == 0u) return float3(1.85f, 0.88f, 1.28f);
    if (idx == 1u) return float3(2.05f, 0.98f, 1.38f);
    if (idx == 2u) return float3(2.65f, 1.25f, 1.75f);
    return float3(1.65f, 0.78f, 1.12f);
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

// MARK: - Pass 0: Dramatic Golden-Hour Sky + High Cirrus + 3D Baked Cumulus Bank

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

    if (rd.y > -0.02f && mu > 0.30f) {
        float az = atan2(rd.x - sunDir.x * 0.45f, max(rd.y + 0.08f, 0.05f));
        float shafts = safePow(0.5f + 0.5f * sin(az * 13.0f + time * 0.06f), 4.0f)
                     * safePow(0.5f + 0.5f * cos(az * 7.0f - 0.8f), 2.0f);
        float fanEnv = exp(-4.8f * a) * smoothstep(-0.02f, 0.14f, rd.y) * (1.0f - smoothstep(0.32f, 0.85f, rd.y));
        sky += SUN_DIRECT * (shafts * fanEnv * 0.095f);
    }

    if (rd.y > -0.01f) {
        float invY = 1.0f / (max(rd.y, 0.0f) + 0.16f);
        float3 cUv = float3(rd.x * invY * 0.34f - time * 0.0022f, rd.z * invY * 0.24f, 0.18f);
        float4 va0 = cloudCellsTex.sample(linearRepeatSampler3D, cUv, level(0.0f));
        float4 va1 = cloudCellsTex.sample(linearRepeatSampler3D, cUv * 2.4f + (va0.rga - float3(0.5f)) * 0.18f, level(0.0f));
        float cirrus = smoothstep(0.46f, 0.78f, va0.r * 0.58f + va1.r * 0.42f) * smoothstep(-0.01f, 0.12f, rd.y) * exp(-1.6f * max(rd.y - 0.25f, 0.0f));
        float3 cTint = mix(skyAmb * 0.65f + float3(0.18f, 0.22f, 0.32f), SUN_DIRECT * 0.46f + float3(0.22f, 0.16f, 0.10f), smoothstep(0.10f, 0.92f, mu));
        sky += cTint * (cirrus * 0.26f);
    }

    float rimEnv = exp(-18.0f * abs(rd.y - 0.085f));
    if (rimEnv > 0.02f) {
        float rAng = atan2(rd.x, rd.z);
        float rn = gradNoise2(float2(rAng * 4.5f + time * 0.006f, rd.y * 14.0f)) * 0.65f
                 + gradNoise2(float2(rAng * 11.0f - time * 0.004f, rd.y * 28.0f)) * 0.35f;
        float rimCov = smoothstep(0.50f, 0.78f, rn) * rimEnv * smoothstep(-0.01f, 0.05f, rd.y);
        float3 rimCol = mix(skyAmb * 0.58f + float3(0.28f, 0.30f, 0.38f), SUN_DIRECT * 0.44f + float3(0.34f, 0.24f, 0.18f), smoothstep(-0.2f, 0.85f, mu));
        sky = mix(sky, rimCol, rimCov * 0.52f);
    }

    sky += SUN_DIRECT * (0.42f * exp(-130.0f * a) + 1.65f * exp(-1100.0f * a));
    float disk = smoothstep(0.99945f, 0.99982f, mu);
    sky += SUN_DIRECT * (18.0f * disk);

    float3 bmin = CLOUD_ORIGIN - CLOUD_SPAN * 0.5f;
    float3 bmax = CLOUD_ORIGIN + CLOUD_SPAN * 0.5f;
    float2 bounds = intersectAABB(ro, rd, bmin, bmax);
    if (bounds.y > bounds.x) {
        const int STEPS = 56;
        float spanT = bounds.y - bounds.x;
        float stepBase = max(0.55f, spanT / float(STEPS));
        float jitter = ignJitter(in.position.xy) * 0.50f;
        float t = bounds.x + jitter * stepBase;
        float trans = 1.0f;
        float3 lightAcc = float3(0.0f);
        float firstT = 0.0f;

        float phase = 0.22f + 0.36f * hgPhase(mu, 0.64f) + 0.06f * hgPhase(mu, 0.89f) + 0.12f * hgPhase(mu, -0.28f);
        float frontRel = smoothstep(0.03f, 0.91f, -mu);
        float3 bounceCol = float3(0.18f, 0.22f, 0.32f);
        float3 invSpan = 1.0f / CLOUD_SPAN;

        for (int i = 0; i < STEPS; ++i) {
            if (t >= bounds.y || trans < 0.01f) break;
            float ds = stepBase * (0.68f + 0.008f * t);
            float3 p = ro + rd * t;
            float3 uv = cloudCoord(p);
            bool inBox = uv.x >= 0.0f && uv.x <= 1.0f && uv.y >= 0.0f && uv.y <= 1.0f && uv.z >= 0.0f && uv.z <= 1.0f;
            if (!inBox) { t += ds; continue; }
            float d = cloudBakeTex.sample(linearClampSampler3D, uv, level(0.0f)).r - 0.5f;
            if (d < -0.16f) { t += ds; continue; }
            if (d < 0.36f) {
                d = cloudBoundary(cloudCellsTex, p, d, time);
            }
            float k = cloudMask(d);
            if (k > 0.002f) {
                float3 uv1 = clamp(cloudCoord(p + sunDir * 1.8f), float3(0.0f), float3(1.0f));
                float3 uv2 = clamp(cloudCoord(p + sunDir * 4.8f), float3(0.0f), float3(1.0f));
                float d1 = cloudBakeTex.sample(linearClampSampler3D, uv1, level(0.0f)).r - 0.5f;
                float k1 = cloudMask(cloudBoundary(cloudCellsTex, p + sunDir * 1.8f, d1, time));
                float k2 = cloudMask(cloudBakeTex.sample(linearClampSampler3D, uv2, level(0.0f)).r - 0.5f);

                float4 bakeHere = cloudBakeTex.sample(linearClampSampler3D, uv, level(0.0f));
                float4 bakeFar = cloudBakeTex.sample(linearClampSampler3D, clamp(uv + sunDir * invSpan * 8.0f, float3(0.0f), float3(1.0f)), level(0.0f));
                float tauCache = (1.0f / max(0.022f, bakeFar.g) - 1.0f) / 0.24f;
                float tau = (0.14f * k + 0.52f * k1 + 0.85f * k2) * 2.2f + tauCache * 0.85f;

                float beam = phase * exp(-tau);
                float multi = (0.406f + 0.103f * mu) * exp(-0.32f * tau)
                            + (0.221f + 0.020f * mu) * exp(-0.094f * tau)
                            + 0.068f * exp(-0.034f * tau);
                float4 bakeM2 = cloudBakeTex.sample(linearClampSampler3D, uv, level(2.0f));
                float4 bakeM3 = cloudBakeTex.sample(linearClampSampler3D, clamp(uv + float3(0.0f, 0.05f, 0.0f), float3(0.0f), float3(1.0f)), level(3.0f));
                float indirect = bakeM2.a * 0.34f + bakeM3.a * 0.52f;

                float openSky = bakeHere.b;
                float hNorm = clamp(uv.y, 0.0f, 1.0f);
                float powder = 1.0f - exp(-k * 3.8f);
                float relief = mix(1.0f, mix(0.36f, 1.0f, openSky), frontRel);
                float3 fill = skyAmb * (0.16f + 0.24f * hNorm + (0.32f + 0.46f * hNorm) * openSky)
                            + bounceCol * (0.16f + 0.10f * (1.0f - hNorm));
                float3 cCol = (SUN_DIRECT * (beam * 0.80f + (multi * 0.54f + indirect * 0.42f) * (0.56f + 0.50f * powder)) + fill * 0.92f) * relief;

                float w = trans * (1.0f - exp(-k * ds * 0.82f));
                firstT += w * t;
                lightAcc += w * cCol;
                trans -= w;
            }
            t += ds;
        }
        float travel = firstT + trans * bounds.y;
        float haze = 1.0f - exp(-0.0022f * travel);
        float3 cloudOut = mix(lightAcc, air * (1.0f - trans), haze);
        sky = cloudOut + trans * sky;
    }

    SceneMRTOut out;
    out.color = float4(max(sky, float3(0.0f)), 1.0f);
    out.emissiveAndEyeMask = float4(0.0f);
    return out;
}

// MARK: - Pass 0b: Hovering Low Volumetric Meadow Clouds + Live Cotton Drag Tether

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
    float2 quad[6] = {
        float2(-1.0f, -1.0f), float2( 1.0f, -1.0f), float2(-1.0f,  1.0f),
        float2( 1.0f, -1.0f), float2( 1.0f,  1.0f), float2(-1.0f,  1.0f)
    };
    float2 q = quad[vid];

    if (iid < 4u) {
        float4 cr = hoverCloudCenter(iid, t);
        float3 rads = hoverCloudRadii(iid);
        float3 c = cr.xyz;
        float3 camFwd = safeNormalize(camP - c);
        float3 camRight = safeNormalize(cross(float3(0.0f, 1.0f, 0.0f), camFwd));
        float3 camUp = safeNormalize(cross(camFwd, camRight));
        float3 wp = c + camRight * (q.x * rads.x * 1.48f) + camUp * (q.y * rads.y * 1.62f);
        out.position = makeVP(u) * float4(wp, 1.0f);
        out.worldPos = wp;
        out.centerR = float4(c, float(iid));
        out.cloudIdx = iid;
        return out;
    }

    float4 pull = u.cloud_pull_pos_morph;
    if (pull.w <= 0.01f) {
        out.position = float4(2.0f, 2.0f, 2.0f, 1.0f);
        out.worldPos = float3(0.0f);
        out.centerR = float4(0.0f);
        out.cloudIdx = 4u;
        return out;
    }
    float3 bestC = hoverCloudCenter(0u, t).xyz;
    float bestD2 = dot(bestC - pull.xyz, bestC - pull.xyz);
    for (uint k = 1u; k < 4u; ++k) {
        float3 ck = hoverCloudCenter(k, t).xyz;
        float d2 = dot(ck - pull.xyz, ck - pull.xyz);
        if (d2 < bestD2) { bestD2 = d2; bestC = ck; }
    }
    float3 mid = (bestC + pull.xyz) * 0.5f;
    float segLen = length(pull.xyz - bestC);
    float3 camFwd = safeNormalize(camP - mid);
    float3 camRight = safeNormalize(cross(float3(0.0f, 1.0f, 0.0f), camFwd));
    float3 camUp = safeNormalize(cross(camFwd, camRight));
    float halfExt = max(segLen * 0.55f + 1.35f, 1.9f);
    float3 wp = mid + camRight * (q.x * halfExt) + camUp * (q.y * halfExt);
    out.position = makeVP(u) * float4(wp, 1.0f);
    out.worldPos = wp;
    out.centerR = float4(bestC, pull.w);
    out.cloudIdx = 4u;
    return out;
}

static inline float evalLowPuffDensity(
    texture3d<float, access::sample> cellsTex,
    float3 p, float3 c, float3 rads, uint idx, float t
) {
    float3 q = (p - c) / rads;
    float seedOff = float(idx) * 3.17f;
    float d0 = 0.92f - length((q - float3(0.0f, -0.22f, 0.0f)) * float3(0.92f, 1.38f, 1.05f));
    float d1 = 0.86f - length((q - float3(-0.08f, 0.22f, 0.06f)) * float3(1.22f, 1.12f, 1.16f));
    float d2 = 0.78f - length((q - float3(0.36f, 0.30f, -0.04f)) * float3(1.38f, 1.18f, 1.25f));
    float d3 = 0.76f - length((q - float3(-0.56f, -0.04f, 0.10f)) * float3(1.34f, 1.28f, 1.24f));
    float d4 = 0.74f - length((q - float3(0.58f, -0.08f, -0.08f)) * float3(1.36f, 1.30f, 1.28f));
    float d5 = 0.62f - length((q - float3(-0.82f, -0.18f, -0.12f)) * float3(1.48f, 1.55f, 1.38f));
    float d = max(max(max(d0, d1), max(d2, d3)), max(d4, d5));
    if (d < -0.45f) return 0.0f;
    float3 drift = float3(-t * 0.025f + seedOff, -t * 0.008f, seedOff * 0.43f);
    float4 n1 = cellsTex.sample(linearRepeatSampler3D, p * 0.34f + drift, level(0.0f));
    float4 n2 = cellsTex.sample(linearRepeatSampler3D, p * 0.82f + (n1.gbr - float3(0.5f)) * 0.16f + drift * 1.5f, level(0.0f));
    float billow = 0.40f * cloudCellVal(n1) + 0.18f * (n1.r - 0.5f) + 0.28f * cloudCellVal(n2);
    float flatBase = smoothstep(-0.68f, -0.16f, q.y);
    return smoothstep(0.05f, 0.30f, (d + billow * 1.18f) * (0.48f + 0.52f * flatBase));
}

static inline float evalTetherDensity(
    texture3d<float, access::sample> cellsTex,
    float3 p, float3 anchor, float3 tip, float pullW, float t
) {
    float3 seg = tip - anchor;
    float segL2 = max(dot(seg, seg), 0.1f);
    float h = clamp(dot(p - anchor, seg) / segL2, 0.0f, 1.0f);
    float arch = sin(h * 3.14159f);
    float3 spine = anchor + seg * h + float3(sin(h * 4.5f + t * 2.0f) * 0.16f, 0.0f, cos(h * 3.8f - t * 1.6f) * 0.12f) * arch;
    float r = (mix(0.68f, 0.28f, h) + 0.20f * sin(h * 9.42f - t * 3.0f) * arch) * (0.55f + 0.45f * pullW);
    float d = 1.0f - length(p - spine) / max(r, 0.12f);
    if (d < -0.45f) return 0.0f;
    float4 n1 = cellsTex.sample(linearRepeatSampler3D, p * 0.65f + float3(0.0f, t * 0.12f, 0.0f), level(0.0f));
    float4 n2 = cellsTex.sample(linearRepeatSampler3D, p * 1.45f + (n1.gbr - float3(0.5f)) * 0.18f - float3(t * 0.08f, 0.0f, 0.0f), level(0.0f));
    float erode = 0.40f * cloudCellVal(n1) + 0.18f * (n1.r - 0.5f) + 0.26f * cloudCellVal(n2);
    float endFade = (1.0f - smoothstep(0.76f, 1.0f, h) * 0.22f) * smoothstep(0.0f, 0.08f, h);
    return smoothstep(0.08f, 0.44f, d + erode * 1.15f) * endFade * pullW;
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
    float phase = 0.20f + 0.38f * hgPhase(mu, 0.68f) + 0.14f * hgPhase(mu, 0.86f) + 0.10f * hgPhase(mu, -0.25f);

    float t0 = 0.0f, t1 = 0.0f;
    bool isTether = in.cloudIdx >= 4u;
    float3 c = in.centerR.xyz;
    float3 rads = float3(1.0f);
    float3 tip = u.cloud_pull_pos_morph.xyz;
    float pullW = u.cloud_pull_pos_morph.w;

    if (!isTether) {
        rads = hoverCloudRadii(in.cloudIdx);
        float3 boxR = rads * 1.48f;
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
    } else {
        if (pullW <= 0.01f) discard_fragment();
        float2 iv = intersectAABB(ro, rd, min(c, tip) - float3(1.45f), max(c, tip) + float3(1.45f));
        t0 = iv.x;
        t1 = iv.y;
    }
    if (t1 <= t0 + 0.01f) discard_fragment();

    const int STEPS = 28;
    float ds = (t1 - t0) / float(STEPS);
    float marchT = t0 + ignJitter(in.position.xy) * ds;
    float trans = 1.0f;
    float3 lightAcc = float3(0.0f);
    float firstT = 0.0f;

    for (int i = 0; i < STEPS; ++i) {
        if (marchT >= t1 || trans < 0.015f) break;
        float3 p = ro + rd * marchT;
        float dens = 0.0f;
        float hNorm = 0.5f;
        if (!isTether) {
            dens = evalLowPuffDensity(cloudCellsTex, p, c, rads, in.cloudIdx, t);
            hNorm = clamp((p.y - c.y) / max(rads.y, 0.2f) * 0.5f + 0.5f, 0.0f, 1.0f);
        } else {
            dens = evalTetherDensity(cloudCellsTex, p, c, tip, pullW, t);
            hNorm = clamp((p.y - min(c.y, tip.y)) / max(abs(c.y - tip.y) + 1.0f, 1.0f), 0.0f, 1.0f);
        }
        if (dens > 0.008f) {
            float s1 = !isTether
                ? evalLowPuffDensity(cloudCellsTex, p + sunDir * 0.35f, c, rads, in.cloudIdx, t)
                : evalTetherDensity(cloudCellsTex, p + sunDir * 0.30f, c, tip, pullW, t);
            float s2 = !isTether
                ? evalLowPuffDensity(cloudCellsTex, p + sunDir * 0.95f, c, rads, in.cloudIdx, t)
                : evalTetherDensity(cloudCellsTex, p + sunDir * 0.75f, c, tip, pullW, t);
            float s3 = !isTether
                ? evalLowPuffDensity(cloudCellsTex, p + sunDir * 1.85f, c, rads, in.cloudIdx, t)
                : evalTetherDensity(cloudCellsTex, p + sunDir * 1.35f, c, tip, pullW, t);
            float tau = (dens * 0.30f + s1 * 1.15f + s2 * 1.45f + s3 * 1.20f) * 2.15f;
            float beam = phase * exp(-tau);
            float multi = 0.52f * exp(-0.34f * tau) + 0.28f * exp(-0.10f * tau);
            float powder = 1.0f - exp(-dens * 4.2f);
            float3 fill = skyAmb * (0.20f + 0.54f * hNorm) + float3(0.14f, 0.22f, 0.40f) * (0.30f + 0.22f * (1.0f - hNorm));
            float3 cCol = SUN_DIRECT * (beam * 0.78f + multi * (0.44f + 0.46f * powder)) + fill * 0.84f;
            float w = trans * (1.0f - exp(-dens * ds * 2.65f));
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
    float haze = 1.0f - exp(-max(avgT - 6.0f, 0.0f) * 0.0045f);
    float3 rgb = mix(lightAcc, air * alpha, haze * 0.55f);
    SceneMRTOut out;
    out.color = float4(max(rgb, float3(0.0f)), alpha);
    out.emissiveAndEyeMask = float4(0.0f);
    return out;
}

// MARK: - Pass 1: Fixed World-Space 3-Range Ridged Alpine Amphitheater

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
    float2 p = xz * 0.085f;
    float acc = 0.0f;
    float amp = 0.52f;
    for (int i = 0; i < 4; ++i) {
        float gv = gradNoise2(p) * 2.0f - 1.0f;
        float ridge = 1.0f - abs(gv);
        acc += ridge * ridge * amp;
        p = float2(p.x * 1.62f - p.y * 1.32f, p.x * 1.32f + p.y * 1.62f) + float2(3.1f, 7.3f);
        amp *= 0.48f;
    }
    return acc + sin(y * 0.85f + gradNoise2(xz * 0.04f) * 5.2f) * 0.08f;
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
    float e = 0.45f;
    float r0 = rockDetail(xz, in.worldPos.y);
    float rx = rockDetail(xz + float2(e, 0.0f), in.worldPos.y);
    float rz = rockDetail(xz + float2(0.0f, e), in.worldPos.y);
    float2 gradXZ = float2((rx - r0) / e, (rz - r0) / e);
    float micro = gradNoise2(xz * 0.62f) * 0.55f + gradNoise2(xz * 1.55f + float2(4.2f, -3.1f)) * 0.45f;
    float3 n = safeNormalize(in.worldNormal + float3(-gradXZ.x * 2.1f, (micro - 0.5f) * 0.22f, -gradXZ.y * 2.1f));

    float slope = clamp(n.y, 0.0f, 1.0f);
    float hNorm = clamp((in.worldPos.y + 1.0f) / 42.0f, 0.0f, 1.0f);
    float pineStipple = gradNoise2(xz * 0.85f) * 0.55f + gradNoise2(xz * 2.1f) * 0.45f;

    float3 darkPine = float3(0.010f, 0.072f, 0.028f) * (0.70f + 0.60f * pineStipple);
    float3 subalpine = float3(0.036f, 0.145f, 0.042f) * (0.76f + 0.46f * micro);
    float3 slateRock = float3(0.080f, 0.100f, 0.145f) * (0.72f + 0.54f * r0);
    float3 warmScree = float3(0.145f, 0.132f, 0.118f) * (0.78f + 0.40f * micro);
    float3 snowCap = float3(0.86f, 0.91f, 0.98f);

    float treeLine = 1.0f - smoothstep(0.24f, 0.46f, hNorm + (micro - 0.5f) * 0.16f);
    float cliffMask = 1.0f - smoothstep(0.52f, 0.80f, slope);
    float3 albedo = mix(warmScree, subalpine, smoothstep(0.08f, 0.42f, slope) * treeLine);
    albedo = mix(albedo, darkPine, treeLine * smoothstep(0.45f, 0.82f, slope) * 0.85f);
    albedo = mix(albedo, slateRock, cliffMask * 0.90f);

    float snowHeight = smoothstep(0.34f, 0.58f, hNorm + (r0 - 0.5f) * 0.22f);
    float snowSlope = smoothstep(0.40f, 0.72f, slope + 0.06f);
    albedo = mix(albedo, snowCap, snowHeight * snowSlope * 0.92f);

    float cShadow = mix(0.62f, 1.0f, cloudShadow(xz * 0.35f, t * 0.45f));
    float ndl = clamp(dot(n, sunDir), 0.0f, 1.0f);
    float ndv = clamp(dot(n, -rd), 0.0f, 1.0f);
    float3 key = SUN_DIRECT * (ndl * cShadow * 0.68f);
    float3 fill = skyAmb * ((0.30f + 0.70f * clamp(n.y, 0.0f, 1.0f)) * 0.50f);
    float rim = safePow(1.0f - ndv, 3.0f) * smoothstep(-0.05f, 0.85f, dot(rd, sunDir) + 0.25f);
    float3 lit = albedo * (key + fill) + SUN_DIRECT * (rim * 0.16f * (0.28f + 0.72f * hNorm));

    float3 air = computeSkyAir(rd, sunDir, u.sky_zenith_fog.rgb, u.sky_horizon_bloom.rgb);
    float sunAz = safePow(max(dot(rd, sunDir), 0.0f), 3.0f) * 0.52f;
    float3 rangeCool = mix(float3(0.20f, 0.38f, 0.76f), air, sunAz);
    float valleyMist = exp(-max(in.worldPos.y + 0.4f, 0.0f) * 0.24f) * (0.14f + 0.24f * smoothstep(80.0f, 210.0f, dist));
    float aerial = 1.0f - exp(-max(dist - 58.0f, 0.0f) * 0.0052f);
    float3 col = max(mix(lit, rangeCool, clamp(aerial * 0.66f + valleyMist * 0.58f, 0.0f, 0.68f)), float3(0.0f));

    SceneMRTOut out;
    out.color = float4(col, 1.0f);
    out.emissiveAndEyeMask = float4(0.0f);
    return out;
}

// MARK: - Pass 2: Seamless Endless Rolling Meadow Terrain

struct TerrainOut {
    float4 position [[position]];
    float3 worldPos;
    float3 worldNormal;
    float3 baseColor;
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
    float4 world = makeModel(inst) * float4(v.pos_u.xyz, 1.0f);
    TerrainOut out;
    out.position = makeVP(u) * world;
    out.worldPos = world.xyz;
    out.worldNormal = transformNormalSafe(inst, v.norm_v.xyz);
    out.baseColor = v.color.rgb;
    return out;
}

fragment SceneMRTOut terrain_fs(
    TerrainOut in [[stage_in]],
    constant FrameUniforms& u [[buffer(1)]],
    const device PointLight* lights [[buffer(4)]]
) {
    float2 xz = in.worldPos.xz;
    float t = u.camera_pos_time.w;
    float r = length(xz);
    float n1 = gradNoise2(xz * 0.28f);
    float n2 = gradNoise2(xz * 1.9f + float2(4.1f, -2.7f));
    float n3 = valueNoise(xz * 10.5f - float2(1.9f, 5.4f));
    float turf = n1 * 0.38f + n2 * 0.36f + n3 * 0.26f;
    float nxDet = (valueNoise((xz + float2(0.09f, 0.0f)) * 10.5f) - n3) * 0.55f;
    float nzDet = (valueNoise((xz + float2(0.0f, 0.09f)) * 10.5f) - n3) * 0.55f;
    float3 n = safeNormalize(in.worldNormal + float3(-nxDet, 0.0f, -nzDet));

    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    float3 skyAmb = u.fog_color_near.rgb;
    float3 gBounce = u.ground_ambient_exposure.rgb;
    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    float ndl = clamp(dot(n, sunDir), 0.0f, 1.0f);
    float cShadow = cloudShadow(xz, t);
    float sShadow = evalSunShadow(lights, lightCount, in.worldPos, sunDir);
    float ao = evalContactAO(lights, lightCount, xz);

    float3 nearAlbedo = mix(float3(0.014f, 0.048f, 0.009f), float3(0.068f, 0.168f, 0.022f), smoothstep(0.18f, 0.86f, turf));
    float farGust = safePow(sin(dot(xz, float2(0.42f, 0.28f)) - t * 2.05f) * 0.5f + 0.5f, 2.0f);
    float bladeMicro = valueNoise(xz * 3.8f + float2(0.0f, -t * 0.15f)) * 0.5f + gradNoise2(xz * 0.14f) * 0.5f;
    float3 farAlbedo = mix(float3(0.022f, 0.088f, 0.012f), float3(0.115f, 0.255f, 0.028f), smoothstep(0.16f, 0.84f, bladeMicro));
    farAlbedo += float3(0.09f, 0.16f, 0.018f) * farGust * 0.42f;
    float fleck = smoothstep(0.86f, 0.94f, valueNoise(xz * 2.6f + float2(13.7f, -9.2f)));
    farAlbedo = mix(farAlbedo, float3(0.55f, 0.54f, 0.46f), fleck * 0.36f * (1.0f - smoothstep(26.0f, 68.0f, r)));

    float blendFar = smoothstep(10.0f, 28.0f, r);
    float3 albedo = mix(nearAlbedo, farAlbedo, blendFar);

    float3 toPt = in.worldPos - u.camera_pos_time.xyz;
    float dist = length(toPt);
    float3 rd = toPt / max(dist, 1.0e-4f);
    float farBackSun = safePow(clamp(dot(rd, sunDir), 0.0f, 1.0f), 2.6f) * cShadow * blendFar;

    float3 pointRGB = evalPointLightsShadowed(lights, lightCount, in.worldPos, n, 0.42f);
    float3 directL = SUN_DIRECT * (ndl * cShadow * sShadow * mix(0.48f, 0.56f, blendFar));
    float3 ambL = skyAmb * ((0.24f + 0.36f * clamp(n.y, 0.0f, 1.0f)) * ao) + gBounce * (0.16f * ao);
    float3 lit = albedo * (directL + ambL) + pointRGB * (0.06f + albedo * 0.45f)
        + float3(0.28f, 0.38f, 0.045f) * SUN_DIRECT * (farBackSun * 0.24f);

    float3 air = computeSkyAir(rd, sunDir, u.sky_zenith_fog.rgb, u.sky_horizon_bloom.rgb);
    float fog = clamp(1.0f - exp(-max(dist - 36.0f, 0.0f) * 0.0055f), 0.0f, 0.46f);
    float sunAz = safePow(max(dot(rd, sunDir), 0.0f), 3.0f) * 0.32f;
    float3 fogCol = mix(float3(0.18f, 0.34f, 0.62f), air, sunAz);
    float3 finalColor = max(mix(lit, fogCol, fog), float3(0.0f));

    SceneMRTOut out;
    out.color = float4(finalColor, 1.0f);
    out.emissiveAndEyeMask = float4(pointRGB * 0.036f * (1.0f - fog), 0.0f);
    return out;
}

// MARK: - Pass 3a: Backlit Golden-Hour 3-Blade Instanced Grass Tufts (Endless 2-Ring)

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
    texture2d<float, access::sample> bendTex [[texture(0)]]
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
    float hMult = v.color.z;
    float3 basePos = float3(tuftBase.x + rootOff.x, tuftBase.y, tuftBase.z + rootOff.y);
    float farTaper = 1.0f - smoothstep(22.0f, 38.0f, length(tuftBase.xz));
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
        float lp = 1.0f - smoothstep(0.24f, 0.68f, lLen);
        if (lp > 0.01f && lLen > 1.0e-4f) {
            fieldBend += (ld / lLen) * (lp * 0.72f);
            crush = max(crush, lp * 0.42f);
        }
    }

    float gustPhase = dot(basePos.xz, float2(0.42f, 0.28f)) - time * 2.05f;
    float gustWave = safePow(sin(gustPhase) * 0.5f + 0.5f, 2.0f);
    float flutter = sin(time * 2.5f + phase + basePos.x * 0.8f) * 0.06f * wind;
    float2 windXZ = float2((0.055f + gustWave * 0.28f) * wind + flutter, (0.030f + gustWave * 0.16f) * wind + flutter * 0.55f);

    float2 totalBendXZ = lean * 0.55f + windXZ + fieldBend;
    float bendMag = length(totalBendXZ);
    float2 bendDir = (bendMag > 1.0e-4f) ? (totalBendXZ / bendMag) : float2(1.0f, 0.0f);

    float rootAngle = clamp(crush * 0.68f + max(length(fieldBend) - 0.28f, 0.0f) * 0.40f, 0.0f, 1.12f);
    float curveTheta = clamp(bendMag * 0.92f + crush * 0.50f, 0.0f, 1.44f);
    float segAng = rootAngle + curveTheta * (s * s);
    float midAng = rootAngle + curveTheta * (s * s * 0.42f);

    float horiz = bladeLen * s * sin(midAng);
    float vert = max(0.018f, bladeLen * s * cos(midAng));
    float distW = mix(1.0f, 1.55f, smoothstep(10.0f, 34.0f, dist));

    float3 sideVec = float3(v.pos_u.x * scale * 1.38f * distW, 0.0f, v.pos_u.z * scale * 1.38f * distW);
    float3 worldPos = basePos
        + sideVec
        + float3(bendDir.x * horiz, vert, bendDir.y * horiz);

    float3 bentN = safeNormalize(float3(bendDir.x * sin(segAng), max(0.22f, cos(segAng)), bendDir.y * sin(segAng)));
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    float sunSh = evalSunShadow(lights, lightCount, basePos + float3(0.0f, 0.08f, 0.0f), sunDir);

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

    float shadeVar = 0.72f + 0.42f * sin(in.phase * 3.0f);
    float3 baseCol = float3(0.008f, 0.040f, 0.006f);
    float3 tipCol = float3(0.125f, 0.285f, 0.030f) * shadeVar;
    float3 albedo = mix(baseCol, tipCol, safePow(in.tipV, 0.82f));
    albedo += float3(0.15f, 0.23f, 0.028f) * (in.gustWave * in.tipV * 0.48f);
    albedo += float3(0.06f, 0.10f, 0.02f) * (in.crush * (0.35f + 0.65f * in.tipV));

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
        + float3(0.38f, 0.48f, 0.07f) * SUN_DIRECT * (backSun * 0.44f)
        + SUN_DIRECT * (sheen * 0.10f)
        + pointRGB * (0.14f + 0.24f * in.tipV);

    float fog = clamp(1.0f - exp(-max(dist - 36.0f, 0.0f) * 0.0055f), 0.0f, 0.46f);
    float3 air = computeSkyAir(-viewDir, sunDir, u.sky_zenith_fog.rgb, u.sky_horizon_bloom.rgb);
    float3 fogCol = mix(float3(0.18f, 0.34f, 0.62f), air, safePow(max(dot(-viewDir, sunDir), 0.0f), 3.0f) * 0.32f);
    float3 finalColor = mix(lit, fogCol, fog);

    SceneMRTOut out;
    out.color = float4(max(finalColor, float3(0.0f)), 1.0f);
    out.emissiveAndEyeMask = float4(pointRGB * mix(0.020f, 0.064f, in.tipV) * (1.0f - fog), 0.0f);
    return out;
}

// MARK: - Pass 3b: Dainty Clustered Wildflowers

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
    texture2d<float, access::sample> bendTex [[texture(0)]]
) {
    GrassInstance g = grassInstances[iid];
    FlowerOut out;
    float3 basePos = g.pos_scale.xyz;
    float dist = length(u.camera_pos_time.xyz - basePos);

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

    float gustPhase = dot(basePos.xz, float2(0.42f, 0.28f)) - time * 2.05f;
    float gustWave = safePow(sin(gustPhase) * 0.5f + 0.5f, 2.0f);
    float sway = ((0.035f + gustWave * 0.22f) + sin(time * 2.2f + phase) * 0.045f) * wind;
    float2 totalBend = lean + float2(sway, sway * 0.55f) + fieldBend;
    float bMag = length(totalBend);
    float2 bDir = (bMag > 1.0e-4f) ? (totalBend / bMag) : float2(1.0f, 0.0f);
    float ang = clamp(bMag * 0.85f + crush * 0.90f, 0.0f, 1.32f);
    float headLen = 0.31f * scale * (0.4f + 0.6f * farTaper);
    float3 headPos = basePos + float3(bDir.x * headLen * sin(ang), max(0.025f, headLen * cos(ang)), bDir.y * headLen * sin(ang));

    float3 toCamXZ = u.camera_pos_time.xyz - basePos;
    float2 camFwd2 = (dot(toCamXZ.xz, toCamXZ.xz) > 1.0e-5f) ? safeNormalize2(toCamXZ.xz) : float2(0.0f, 1.0f);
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
            + camRight * (c.x * blossomRad)
            + headUp * (c.y * blossomRad * 0.86f)
            + float3(camFwd2.x, 0.0f, camFwd2.y) * (0.012f * scale);
        out.quadUV = c;
        out.part = 1.0f;
    }

    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    out.position = makeVP(u) * float4(worldPos, 1.0f);
    out.worldPos = worldPos;
    out.kind = kind;
    out.phase = phase;
    out.sunSh = evalSunShadow(lights, lightCount, basePos, sunDir);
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
    float fog = clamp(1.0f - exp(-max(dist - 36.0f, 0.0f) * 0.0055f), 0.0f, 0.46f);
    float3 rawAir = computeSkyAir(-viewDir, sunDir, u.sky_zenith_fog.rgb, u.sky_horizon_bloom.rgb);
    float3 air = mix(float3(0.18f, 0.34f, 0.62f), rawAir, safePow(max(dot(-viewDir, sunDir), 0.0f), 3.0f) * 0.32f);

    float3 col;
    float3 em = float3(0.0f);

    if (in.part < 0.5f) {
        float3 stemAlbedo = mix(float3(0.016f, 0.062f, 0.010f), float3(0.072f, 0.185f, 0.024f), in.quadUV.y);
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

    SceneMRTOut out;
    out.color = float4(max(mix(col, air, fog * 0.58f), float3(0.0f)), 1.0f);
    out.emissiveAndEyeMask = float4(em * (1.0f - fog), 0.0f);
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
    float3 localP = v.pos_u.xyz;
    float3 localN = v.norm_v.xyz;
    float matID = v.color.w;
    float origY = localP.y;

    if (cloudMorph > 0.001f) {
        if (matID > 0.5f && matID < 2.5f) {
            float eyeVis = smoothstep(0.55f, 0.26f, cloudMorph);
            localP = mix(float3(0.0f, 0.44f, 0.0f), localP, eyeVis);
        } else {
            float3 center = float3(0.0f, 0.46f, 0.0f);
            float3 rel = localP - center;
            float3 sphDir = safeNormalize(rel);
            float sphM = smoothstep(0.18f, 0.86f, cloudMorph);
            float3 puffPos = center + sphDir * float3(0.68f, 0.48f, 0.58f);
            localP = mix(localP, puffPos, sphM);
            float puff = fbm3(localP * 2.6f + float3(u.camera_pos_time.w * 1.1f, u.camera_pos_time.w * 0.55f, 0.0f));
            float puff2 = fbm3(localP * 5.0f - float3(0.0f, u.camera_pos_time.w * 0.65f, u.camera_pos_time.w * 0.35f));
            float3 cloudN = safeNormalize(mix(localN, sphDir, sphM));
            localP += cloudN * (((puff - 0.34f) * 0.58f + (puff2 - 0.46f) * 0.24f) * sphM);
            localN = cloudN;
        }
    }

    float4 world = makeModel(inst) * float4(localP, 1.0f);

    CharOut out;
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
    constant FrameUniforms& u [[buffer(1)]]
) {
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
        if (in.cloudMorph >= 0.55f) discard_fragment();
        float eyeVis = smoothstep(0.55f, 0.26f, in.cloudMorph);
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

    float bellyAO = mix(0.52f, 1.0f, smoothstep(-0.02f, 0.24f, in.localY));
    float grassWrap = (1.0f - smoothstep(0.0f, 0.26f, in.localY)) * 0.46f;

    float wrapDiff = 0.24f + 0.76f * ndl;
    float fresnel = safePow(1.0f - ndv, 2.2f);
    float sunRim = safePow(1.0f - ndv, 2.8f) * smoothstep(-0.15f, 0.80f, dot(n, sunDir) + 0.30f);
    float innerCore = safePow(ndv, 1.35f);
    float spec = safePow(clamp(dot(n, safeNormalize(sunDir + viewDir)), 0.0f, 1.0f), 24.0f) * 0.14f;
    float3 skyFill = skyAmb * ((0.45f + 0.55f * clamp(n.y, 0.0f, 1.0f)) * 0.38f);
    float3 meadowBounce = gBounce * (clamp(-n.y, 0.0f, 1.0f) * 0.36f + grassWrap);
    float3 keyL = SUN_DIRECT * (wrapDiff * 0.36f * in.vertShade);
    float3 bodyCol = tint * ((keyL + skyFill + float3(0.24f) * innerCore) * bellyAO + meadowBounce)
        + SUN_DIRECT * ((sunRim * 0.32f + spec) * bellyAO);
    float3 glowCol = (linEmissive * (0.14f + fresnel * 1.15f) + (isAccent ? tint * 0.18f : float3(0.0f))) * mix(0.45f, 1.0f, bellyAO);
    float3 creatureCol = bodyCol + glowCol;

    if (in.cloudMorph > 0.001f) {
        float3 puffTop = SUN_DIRECT * 0.50f + float3(0.26f, 0.25f, 0.24f);
        float3 puffBase = skyAmb * 0.52f + float3(0.14f, 0.19f, 0.30f);
        float3 cloudLit = mix(puffBase, puffTop, smoothstep(-0.35f, 0.85f, dot(n, sunDir) * 0.68f + n.y * 0.44f));
        float3 silver = SUN_DIRECT * (safePow(1.0f - ndv, 2.4f) * 0.28f);
        float cm = smoothstep(0.16f, 0.68f, in.cloudMorph);
        float tintLeak = (1.0f - smoothstep(0.45f, 0.80f, in.cloudMorph)) * 0.22f;
        float3 cloudCol = cloudLit + silver + linAlbedo * tintLeak;
        out.color = float4(mix(creatureCol, cloudCol, cm), 1.0f);
        out.emissiveAndEyeMask = float4(mix(glowCol, float3(0.03f, 0.04f, 0.05f), cm), 0.0f);
        return out;
    }

    out.color = float4(creatureCol, 1.0f);
    out.emissiveAndEyeMask = float4(glowCol, 0.0f);
    return out;
}

// MARK: - Post-Processing: Downsample, Separable Gaussian Bloom, Depth-Aware Front/Back DoF, ACES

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

fragment float4 bloom_downsample_fs(
    PostOut in [[stage_in]],
    texture2d<float, access::sample> emissiveTex [[texture(0)]]
) {
    float2 texel = 1.0f / float2(max(emissiveTex.get_width(), 1u), max(emissiveTex.get_height(), 1u));
    float2 uv = in.uv;
    float3 c0 = emissiveTex.sample(linearClampSampler, uv + texel * float2(-1.0f, -1.0f)).rgb;
    float3 c1 = emissiveTex.sample(linearClampSampler, uv + texel * float2( 1.0f, -1.0f)).rgb;
    float3 c2 = emissiveTex.sample(linearClampSampler, uv + texel * float2(-1.0f,  1.0f)).rgb;
    float3 c3 = emissiveTex.sample(linearClampSampler, uv + texel * float2( 1.0f,  1.0f)).rgb;
    float3 center = emissiveTex.sample(linearClampSampler, uv).rgb;
    return float4(max((c0 + c1 + c2 + c3) * 0.1875f + center * 0.25f, float3(0.0f)), 1.0f);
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
    constant PostParams& params [[buffer(5)]]
) {
    float exposure = params.values.x;
    float bloomStrength = params.values.y;
    float vignetteStrength = params.values.z;

    float eyeMask = emissiveTex.sample(linearClampSampler, in.uv).a;
    float rawZ = depthTex.sample(nearestClampSampler, in.uv);
    float zNear = max(u.fog_color_near.w, 0.05f);
    float zFar = max(u.bloom_tint_far.w, 20.0f);
    float linZ = linearizeMetalDepth(rawZ, zNear, zFar);
    float focusZ = clamp(length(u.camera_pos_time.xyz - float3(0.0f, 0.72f, -0.15f)), 3.2f, 28.0f);

    float fgCoC = smoothstep(focusZ - 0.5f, focusZ - 3.6f, linZ) * 0.90f;
    float rawBg = smoothstep(focusZ + 6.0f, focusZ + 85.0f, linZ) * 0.34f;
    float bgCoC = (rawZ >= 0.9998f) ? 0.05f : rawBg;
    float coc = max(fgCoC, bgCoC) * (1.0f - clamp(eyeMask, 0.0f, 1.0f));

    float3 sharpCol = sceneTex.sample(linearClampSampler, in.uv).rgb;
    float3 sceneCol = sharpCol;
    if (coc > 0.02f) {
        float2 texel = 1.0f / float2(max(sceneTex.get_width(), 1u), max(sceneTex.get_height(), 1u));
        float rad = coc * 3.0f;
        const float2 disc[12] = {
            float2( 1.0f,  0.0f), float2(-1.0f,  0.0f), float2( 0.0f,  1.0f), float2( 0.0f, -1.0f),
            float2( 0.707f,  0.707f), float2(-0.707f,  0.707f), float2( 0.707f, -0.707f), float2(-0.707f, -0.707f),
            float2( 0.48f,  0.22f), float2(-0.48f,  0.22f), float2( 0.22f, -0.48f), float2(-0.22f, -0.48f)
        };
        float3 discAcc = sharpCol;
        float wSum = 1.0f;
        for (int i = 0; i < 12; ++i) {
            float2 sUv = clamp(in.uv + disc[i] * texel * rad, float2(0.0f), float2(1.0f));
            float sZ = linearizeMetalDepth(depthTex.sample(nearestClampSampler, sUv), zNear, zFar);
            float depthOk = (bgCoC > fgCoC) ? smoothstep(-1.2f, 0.5f, sZ - linZ * 0.85f) : 1.0f;
            float tapW = mix(0.25f, 1.0f, depthOk);
            discAcc += max(sceneTex.sample(linearClampSampler, sUv).rgb, float3(0.0f)) * tapW;
            wSum += tapW;
        }
        discAcc *= (1.0f / wSum);
        float3 wideBlur = dofTex.sample(linearClampSampler, in.uv).rgb;
        float3 bokehCol = mix(discAcc, wideBlur, smoothstep(0.32f, 0.85f, coc));
        sceneCol = mix(sharpCol, bokehCol, clamp(coc * 1.12f, 0.0f, 1.0f));
    }

    float3 bloomCol = bloomTex.sample(linearClampSampler, in.uv).rgb;
    float eyeAttenuation = 1.0f - clamp(eyeMask, 0.0f, 1.0f) * 0.95f;
    float2 centered = in.uv - 0.5f;
    float vignette = 1.0f - vignetteStrength * dot(centered, centered);

    float3 hdr = (sceneCol + bloomCol * (bloomStrength * eyeAttenuation)) * exposure * vignette;
    return float4(acesTonemap(hdr), 1.0f);
}
