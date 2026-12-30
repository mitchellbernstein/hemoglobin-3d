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
};
static_assert(sizeof(FrameUniforms) == 256, "FrameUniforms: size");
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
// Hemoglobin-3D Metal 3.x Shaders (Volumetric Clouds, DoF Bokeh, Wind Waves)
// ============================================================================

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
    return pow(max(base, 0.0f), exponent);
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

static inline float cloudShadow(float2 xz, float time) {
    float2 uv = xz * 0.085f + float2(time * 0.035f, time * 0.012f);
    float n = valueNoise(uv) * 0.62f + valueNoise(uv * 2.1f + float2(4.3f, -2.1f)) * 0.38f;
    return mix(0.68f, 1.0f, smoothstep(0.32f, 0.72f, n));
}

static inline float3 evalPointLights(
    const device PointLight* lights,
    uint lightCount,
    float3 worldPos,
    float3 worldNormal,
    float upBoost
) {
    float3 acc = float3(0.0f);
    uint clampedCount = min(lightCount, 16u);
    for (uint i = 0u; i < clampedCount; ++i) {
        PointLight pl = lights[i];
        float3 delta = pl.pos_radius.xyz - worldPos;
        float radius = max(pl.pos_radius.w, 0.01f);
        float d2 = dot(delta, delta);
        if (d2 < radius * radius * 2.2f) {
            float dist = sqrt(d2 + 0.06f);
            float fall = clamp(1.0f - dist / (radius * 1.25f), 0.0f, 1.0f);
            float att = (fall * fall) / (0.44f + d2 * 1.18f);
            float3 ldir = delta / dist;
            float ndl = clamp(dot(worldNormal, ldir), 0.0f, 1.0f);
            float wrap = clamp(ndl * 0.72f + upBoost, 0.0f, 1.0f);
            float intensity = pl.color_intensity.w * att * wrap;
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
        ao *= mix(0.46f, 1.0f, smoothstep(0.05f, 0.65f, dist2));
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

// Sculpted volumetric cumulus cluster density in local space around center (hero & side puffs).
static inline float cumulusLobe(float3 p, float3 c, float r) {
    return max(0.0f, 1.0f - length(p - c) / r);
}

static inline float sampleCloudDensity(float3 p, float time) {
    float3 drift = float3(sin(time * 0.045f) * 1.4f, 0.0f, 0.0f);
    float3 q = p - drift;
    // Central hero cumulus cloud framed right behind the valley dip of the ridges.
    float hero = 0.0f;
    hero = max(hero, cumulusLobe(q, float3( 0.0f,  3.6f, -48.0f),  9.4f));
    hero = max(hero, cumulusLobe(q, float3(-7.2f,  2.0f, -47.2f),  7.6f));
    hero = max(hero, cumulusLobe(q, float3( 7.6f,  2.3f, -47.4f),  7.4f));
    hero = max(hero, cumulusLobe(q, float3(-13.2f, 1.2f, -46.8f),  5.2f));
    hero = max(hero, cumulusLobe(q, float3( 13.4f, 1.4f, -47.0f),  5.0f));
    hero = max(hero, cumulusLobe(q, float3( 1.6f,  7.2f, -48.6f),  6.2f));
    hero = max(hero, cumulusLobe(q, float3(-3.8f,  6.0f, -48.2f),  5.3f));

    // Left flanking horizon cloud.
    float leftC = max(
        cumulusLobe(q, float3(-39.5f, 2.8f, -52.0f), 7.8f),
        cumulusLobe(q, float3(-33.8f, 1.5f, -51.5f), 5.4f)
    );
    // Right flanking horizon cloud.
    float rightC = max(
        cumulusLobe(q, float3(37.5f, 3.6f, -50.0f), 8.0f),
        cumulusLobe(q, float3(31.2f, 1.8f, -49.5f), 5.6f)
    );

    float shape = max(hero, max(leftC, rightC));
    if (shape <= 0.02f) return 0.0f;
    // Gently flatten cloud base so clouds feel grounded over the mountain horizon.
    float baseCut = smoothstep(-0.2f, 1.7f, q.y);
    float n = fbm3(q * 0.22f + float3(time * 0.015f, 0.0f, 0.0f));
    return smoothstep(0.08f, 0.42f, shape * baseCut - (1.0f - n) * 0.36f);
}

// MARK: - Pass 0: Coastal Azure Sky & Volumetric Raymarched Cumulus Clouds

struct SkyOut {
    float4 position [[position]];
    float2 ndc;
    float2 uv;
};

vertex SkyOut sky_vs(uint vid [[vertex_id]]) {
    float2 grid = float2(float((vid << 1) & 2u), float(vid & 2u));
    float2 ndc = grid * 2.0f - 1.0f;
    SkyOut out;
    out.position = float4(ndc, 0.9999f, 1.0f);
    out.ndc = ndc;
    out.uv = float2(grid.x, 1.0f - grid.y);
    return out;
}

fragment SceneMRTOut sky_fs(
    SkyOut in [[stage_in]],
    constant FrameUniforms& u [[buffer(1)]]
) {
    float4x4 invVP = makeInvVP(u);
    float4 farWorld = invVP * float4(in.ndc, 1.0f, 1.0f);
    float invW = (abs(farWorld.w) > 1.0e-5f) ? (1.0f / farWorld.w) : 1.0f;
    float3 ro = u.camera_pos_time.xyz;
    float3 rd = safeNormalize(farWorld.xyz * invW - ro);
    float time = u.camera_pos_time.w;
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);

    float elev = clamp(rd.y, -0.25f, 1.0f);
    float grad = safePow(clamp(1.0f - clamp(elev, 0.0f, 1.0f) * 1.48f, 0.0f, 1.0f), 1.32f);
    float3 zenith = float3(0.032f, 0.135f, 0.52f);
    float3 horizon = float3(0.165f, 0.34f, 0.64f);
    float3 sky = mix(zenith, horizon, grad);

    float bandDiff = rd.y - 0.01f;
    sky += float3(0.38f, 0.52f, 0.72f) * (exp(-(bandDiff * bandDiff) * 38.0f) * 0.16f);

    float sunCos = clamp(dot(rd, sunDir), 0.0f, 1.0f);
    sky += float3(0.85f, 0.78f, 0.62f) * (safePow(sunCos, 14.0f) * 0.08f + safePow(sunCos, 180.0f) * 0.18f);

    // Volumetric 18-step raymarch inside cloud slab z in [-62, -35] with early out.
    if (rd.z < -0.15f && rd.y > -0.12f) {
        float tNear = max(0.0f, (-35.0f - ro.z) / rd.z);
        float tFar = (-62.0f - ro.z) / rd.z;
        if (tFar > tNear) {
            const int STEPS = 18;
            float dt = (tFar - tNear) / float(STEPS);
            float trans = 1.0f;
            float3 lightAcc = float3(0.0f);
            float3 sunTop = float3(1.12f, 1.08f, 1.00f);
            float3 coolBase = float3(0.28f, 0.33f, 0.46f);

            for (int i = 0; i < STEPS; ++i) {
                float t = tNear + (float(i) + 0.5f) * dt;
                float3 p = ro + rd * t;
                float d = sampleCloudDensity(p, time);
                if (d > 0.01f) {
                    // 2-tap sun-direction optical depth shadow march.
                    float ds1 = sampleCloudDensity(p + sunDir * 2.4f, time);
                    float ds2 = sampleCloudDensity(p + sunDir * 5.2f, time);
                    float sunLight = exp(-(ds1 * 1.45f + ds2 * 1.15f));
                    float heightTint = smoothstep(0.5f, 8.5f, p.y);
                    float3 cCol = mix(coolBase, sunTop, clamp(sunLight * 0.80f + heightTint * 0.28f, 0.0f, 1.0f));
                    float alpha = 1.0f - exp(-d * dt * 0.68f);
                    lightAcc += trans * cCol * alpha;
                    trans *= (1.0f - alpha);
                    if (trans < 0.03f) break;
                }
            }
            sky = sky * trans + lightAcc;
        }
    }

    SceneMRTOut out;
    out.color = float4(sky, 1.0f);
    out.emissiveAndEyeMask = float4(0.0f);
    return out;
}

// MARK: - Pass 1: Distant Slate-Blue Hills

struct HillOut {
    float4 position [[position]];
    float3 worldPos;
    float3 color;
    float heightV;
    float layer;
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
    out.color = v.color.rgb;
    out.heightV = v.norm_v.w;
    out.layer = v.color.w;
    return out;
}

fragment SceneMRTOut hills_fs(
    HillOut in [[stage_in]],
    constant FrameUniforms& u [[buffer(1)]]
) {
    float3 fogColor = float3(0.165f, 0.32f, 0.56f);
    float3 baseTint = mix(float3(0.048f, 0.082f, 0.145f), float3(0.105f, 0.155f, 0.235f), clamp(in.layer, 0.0f, 1.0f));
    float haze = clamp(0.08f + in.layer * 0.22f + in.heightV * 0.10f, 0.0f, 0.62f);
    float baseMist = (1.0f - smoothstep(0.0f, 0.45f, in.heightV)) * 0.12f;
    float3 col = mix(baseTint, fogColor, clamp(haze + baseMist, 0.0f, 0.68f));

    SceneMRTOut out;
    out.color = float4(col, 1.0f);
    out.emissiveAndEyeMask = float4(0.0f);
    return out;
}

// MARK: - Pass 2: Rolling Meadow Terrain with Cloud Shadows & Contact AO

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
    float3 n = safeNormalize(in.worldNormal);
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    float ndl = 0.30f + 0.70f * clamp(dot(n, sunDir), 0.0f, 1.0f);
    float cShadow = cloudShadow(in.worldPos.xz, u.camera_pos_time.w);

    float turf = valueNoise(in.worldPos.xz * 2.4f) * 0.55f + valueNoise(in.worldPos.xz * 7.0f) * 0.45f;
    float3 albedo = in.baseColor * float3(0.20f, 0.28f, 0.09f) * (0.72f + 0.46f * turf);

    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    float3 pointRGB = evalPointLights(lights, lightCount, in.worldPos, n, 0.45f);
    float ao = evalContactAO(lights, lightCount, in.worldPos.xz);

    float3 lit = albedo * ndl * cShadow * ao
        + pointRGB * (0.08f + albedo * 0.35f);

    float dist = length(u.camera_pos_time.xyz - in.worldPos);
    float fog = smoothstep(11.5f, 29.0f, dist) * 0.48f;
    float3 fogColor = float3(0.14f, 0.25f, 0.42f);
    float3 finalColor = mix(lit, fogColor, fog);

    SceneMRTOut out;
    out.color = float4(finalColor, 1.0f);
    out.emissiveAndEyeMask = float4(pointRGB * 0.042f, 0.0f);
    return out;
}

// MARK: - Pass 3a: Instanced Velvety Grass Blades with Sweeping Wind Waves & Dynamic Parting

struct GrassOut {
    float4 position [[position]];
    float3 worldPos;
    float3 worldNormal;
    float tipV;
    float phase;
    float gustWave;
};

vertex GrassOut grass_vs(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    const device Vertex3D* vertices [[buffer(0)]],
    constant FrameUniforms& u [[buffer(1)]],
    const device GrassInstance* grassInstances [[buffer(3)]],
    const device PointLight* lights [[buffer(4)]]
) {
    GrassInstance g = grassInstances[iid];
    GrassOut out;

    if (g.dir_phase_kind.w >= 0.5f) {
        out.position = float4(0.0f, 0.0f, 2.0f, 1.0f);
        out.worldPos = float3(0.0f);
        out.worldNormal = float3(0.0f, 1.0f, 0.0f);
        out.tipV = 0.0f;
        out.phase = 0.0f;
        out.gustWave = 0.0f;
        return out;
    }

    Vertex3D v = vertices[vid];
    float3 basePos = g.pos_scale.xyz;
    float scale = g.pos_scale.w;
    float2 lean = g.dir_phase_kind.xy;
    float phase = g.dir_phase_kind.z;
    float time = u.camera_pos_time.w;
    float wind = u.viewport_wind.z;

    // Coherent diagonal sweeping wind wave across the whole meadow.
    float gustPhase = dot(basePos.xz, float2(0.46f, 0.32f)) - time * 2.15f;
    float gustWave = safePow(sin(gustPhase) * 0.5f + 0.5f, 2.0f);

    // Dynamic parting around live roaming companions so eyes stay clear.
    float partScale = 1.0f;
    float2 partDir = float2(0.0f);
    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    for (uint i = 0u; i < min(lightCount, 16u); ++i) {
        float2 d = basePos.xz - lights[i].pos_radius.xz;
        float dist = length(d);
        float p = 1.0f - smoothstep(0.18f, 0.78f, dist);
        if (p > 0.01f && dist > 1.0e-4f) {
            partScale *= (1.0f - p * 0.42f);
            partDir += (d / dist) * p * 0.24f;
        }
    }

    float2 fwdXZ = (dot(lean, lean) > 1.0e-5f) ? safeNormalize2(lean) : float2(sin(phase), cos(phase));
    float2 rightXZ = float2(-fwdXZ.y, fwdXZ.x);

    float bladeV = clamp(v.norm_v.y, 0.0f, 1.0f);
    float bend = bladeV * bladeV;
    float localFlutter = sin(time * 2.3f + phase + basePos.x * 0.8f) * 0.055f * wind;
    float sway = (0.045f + gustWave * 0.24f) * wind + localFlutter;

    float3 local = v.pos_u.xyz;
    float widthScale = scale * 1.15f;
    float3 worldPos = basePos
        + float3(rightXZ.x, 0.0f, rightXZ.y) * (local.x * widthScale)
        + float3(0.0f, local.y * scale * partScale, 0.0f)
        + float3(fwdXZ.x, 0.0f, fwdXZ.y) * (local.z * scale)
        + float3((lean.x + sway + partDir.x) * scale * bend, -abs(sway) * 0.14f * scale * bend, (lean.y * 0.45f + sway * 0.55f + partDir.y) * scale * bend);

    float3 nLocal = v.norm_v.xyz;
    float3 worldNormal = safeNormalize(
        float3(rightXZ.x, 0.0f, rightXZ.y) * nLocal.x
        + float3(0.0f, nLocal.y, 0.0f)
        + float3(fwdXZ.x, 0.0f, fwdXZ.y) * nLocal.z
    );

    out.position = makeVP(u) * float4(worldPos, 1.0f);
    out.worldPos = worldPos;
    out.worldNormal = worldNormal;
    out.tipV = bladeV;
    out.phase = phase;
    out.gustWave = gustWave;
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
    float cShadow = cloudShadow(in.worldPos.xz, u.camera_pos_time.w);

    float shadeVar = 0.74f + 0.44f * sin(in.phase * 3.0f);
    float3 baseCol = float3(0.012f, 0.042f, 0.006f);
    float3 tipCol = float3(0.115f, 0.265f, 0.032f) * shadeVar;
    float3 albedo = mix(baseCol, tipCol, safePow(in.tipV, 0.85f));
    // Sunlit golden-green crest sheen rippling along wind gusts.
    albedo += float3(0.14f, 0.22f, 0.03f) * (in.gustWave * in.tipV * 0.52f);

    float3 shadeN = safeNormalize(mix(in.worldNormal, float3(0.0f, 1.0f, 0.0f), 0.62f));
    float ndl = 0.42f + 0.58f * clamp(dot(shadeN, sunDir), 0.0f, 1.0f);
    float backSun = safePow(clamp(dot(-viewDir, sunDir), 0.0f, 1.0f), 3.0f) * in.tipV * 0.22f;

    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    float3 pointRGB = evalPointLights(lights, lightCount, in.worldPos, float3(0.0f, 1.0f, 0.0f), 0.72f);
    float ao = evalContactAO(lights, lightCount, in.worldPos.xz);

    float3 lit = albedo * ndl * cShadow * mix(ao, 1.0f, in.tipV * 0.45f)
        + float3(0.34f, 0.52f, 0.08f) * backSun * cShadow
        + pointRGB * mix(0.08f, 0.20f, in.tipV);

    float fog = smoothstep(11.5f, 25.5f, dist) * 0.44f;
    float3 fogColor = float3(0.14f, 0.25f, 0.42f);
    float3 finalColor = mix(lit, fogColor, fog);

    SceneMRTOut out;
    out.color = float4(finalColor, 1.0f);
    out.emissiveAndEyeMask = float4(pointRGB * mix(0.022f, 0.062f, in.tipV), 0.0f);
    return out;
}

// MARK: - Pass 3b: Dainty Clustered White Wildflowers

struct FlowerOut {
    float4 position [[position]];
    float3 worldPos;
    float2 quadUV;
    float part;
    float kind;
    float phase;
};

vertex FlowerOut flower_vs(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    constant FrameUniforms& u [[buffer(1)]],
    const device GrassInstance* grassInstances [[buffer(3)]]
) {
    GrassInstance g = grassInstances[iid];
    FlowerOut out;

    if (g.dir_phase_kind.w < 0.5f) {
        out.position = float4(0.0f, 0.0f, 2.0f, 1.0f);
        out.worldPos = float3(0.0f);
        out.quadUV = float2(0.0f);
        out.part = 0.0f;
        out.kind = 0.0f;
        out.phase = 0.0f;
        return out;
    }

    float3 basePos = g.pos_scale.xyz;
    float scale = g.pos_scale.w;
    float2 lean = g.dir_phase_kind.xy;
    float phase = g.dir_phase_kind.z;
    float kind = g.dir_phase_kind.w;
    float time = u.camera_pos_time.w;
    float wind = u.viewport_wind.z;

    float gustPhase = dot(basePos.xz, float2(0.46f, 0.32f)) - time * 2.15f;
    float gustWave = safePow(sin(gustPhase) * 0.5f + 0.5f, 2.0f);
    float sway = ((0.035f + gustWave * 0.20f) + sin(time * 2.2f + phase) * 0.045f) * wind;

    float headH = 0.24f * scale;
    float3 headPos = basePos + float3((lean.x + sway) * scale, headH, (lean.y * 0.5f + sway * 0.5f) * scale);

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
        float blossomRad = 0.044f * scale;
        worldPos = headPos
            + camRight * (c.x * blossomRad)
            + headUp * (c.y * blossomRad * 0.86f)
            + float3(camFwd2.x, 0.0f, camFwd2.y) * (0.012f * scale);
        out.quadUV = c;
        out.part = 1.0f;
    }

    out.position = makeVP(u) * float4(worldPos, 1.0f);
    out.worldPos = worldPos;
    out.kind = kind;
    out.phase = phase;
    return out;
}

fragment SceneMRTOut flower_fs(
    FlowerOut in [[stage_in]],
    constant FrameUniforms& u [[buffer(1)]],
    const device PointLight* lights [[buffer(4)]]
) {
    float dist = length(u.camera_pos_time.xyz - in.worldPos);
    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    float3 pointRGB = evalPointLights(lights, lightCount, in.worldPos, float3(0.0f, 1.0f, 0.0f), 0.78f);
    float cShadow = cloudShadow(in.worldPos.xz, u.camera_pos_time.w);
    float fog = smoothstep(11.5f, 25.5f, dist) * 0.42f;
    float3 fogColor = float3(0.14f, 0.25f, 0.42f);

    float3 col;
    float3 em = float3(0.0f);

    if (in.part < 0.5f) {
        col = mix(float3(0.018f, 0.068f, 0.010f), float3(0.075f, 0.195f, 0.025f), in.quadUV.y) * cShadow + pointRGB * 0.10f;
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
        float3 petalBase = isWarm ? float3(0.90f, 0.82f, 0.58f) : float3(0.86f, 0.89f, 0.94f);
        float3 petalCol = petalBase * mix(0.82f, 1.02f, smoothstep(0.26f, 0.80f, r)) * cShadow + pointRGB * 0.14f;
        float3 discCol = float3(0.88f, 0.48f, 0.02f) * cShadow;
        col = mix(petalCol, discCol, centerMask);
        em = pointRGB * 0.028f;
    }

    SceneMRTOut out;
    out.color = float4(mix(col, fogColor, fog), 1.0f);
    out.emissiveAndEyeMask = float4(em, 0.0f);
    return out;
}

// MARK: - Pass 4: Velvety Subsurface Glowing Companions + Crisp Obsidian Eyes

struct CharOut {
    float4 position [[position]];
    float3 worldPos;
    float3 worldNormal;
    float3 albedo;
    float3 emissive;
    float roughness;
    float vertShade;
    float matID;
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
    float4 world = makeModel(inst) * float4(v.pos_u.xyz, 1.0f);

    CharOut out;
    out.position = makeVP(u) * world;
    out.worldPos = world.xyz;
    out.worldNormal = transformNormalSafe(inst, v.norm_v.xyz);
    out.albedo = inst.albedo_roughness.rgb;
    out.emissive = inst.emissive_metallic.rgb;
    out.roughness = clamp(inst.albedo_roughness.w, 0.05f, 1.0f);
    out.vertShade = v.color.x;
    out.matID = v.color.w;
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
    float ndl = clamp(dot(n, sunDir), 0.0f, 1.0f);
    float ndv = clamp(dot(n, viewDir), 0.0f, 1.0f);
    SceneMRTOut out;

    float3 linAlbedo = pow(max(in.albedo, float3(1.0e-5f)), float3(2.15f));
    float3 linEmissive = pow(max(in.emissive, float3(1.0e-5f)), float3(2.0f));

    // matID 2.0: subtle crisp white eye catchlight bead.
    if (in.matID > 1.5f && in.matID < 2.5f) {
        out.color = float4(0.95f, 0.97f, 1.0f, 1.0f);
        out.emissiveAndEyeMask = float4(0.08f, 0.08f, 0.08f, 0.0f);
        return out;
    }

    // matID 1.0: deep un-washed obsidian eye pill (bloom & DoF protected).
    if (in.matID > 0.5f && in.matID < 1.5f) {
        float rim = safePow(1.0f - ndv, 4.0f) * 0.025f;
        out.color = float4(float3(0.004f, 0.005f, 0.008f) + linAlbedo * rim, 1.0f);
        out.emissiveAndEyeMask = float4(0.0f, 0.0f, 0.0f, 1.0f);
        return out;
    }

    // matID 3.0: bright white chest puff (if Puff) or fresh leaf glow (if Sprout).
    float3 tint = linAlbedo;
    bool isAccent = in.matID > 2.5f;
    if (isAccent) {
        tint = mix(linAlbedo, float3(0.94f, 0.96f, 0.98f), 0.42f);
    }

    // Velvety subsurface luminous spirit shading (no harsh plastic specular blob).
    float wrapDiff = 0.36f + 0.64f * ndl;
    float fresnel = safePow(1.0f - ndv, 2.2f);
    float innerCore = safePow(ndv, 1.35f);
    float meadowBounce = clamp(-n.y, 0.0f, 1.0f) * 0.06f;
    float3 bodyCol = tint * (0.58f * wrapDiff * in.vertShade + 0.34f * innerCore)
        + float3(0.06f, 0.16f, 0.03f) * meadowBounce;

    // Radiant colored Fresnel halo wrapping the silhouette softly.
    float3 glowCol = linEmissive * (0.14f + fresnel * 1.15f) + (isAccent ? tint * 0.18f : float3(0.0f));
    out.color = float4(bodyCol + glowCol, 1.0f);
    out.emissiveAndEyeMask = float4(glowCol, 0.0f);
    return out;
}

// MARK: - Post-Processing: Downsample, Separable Gaussian Bloom, Depth-of-Field Bokeh, ACES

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
    float focusZ = clamp(length(u.camera_pos_time.xyz - float3(0.0f, 0.65f, -0.15f)), 3.2f, 10.0f);

    float fgCoC = smoothstep(focusZ - 0.35f, focusZ - 3.1f, linZ);
    float bgCoC = smoothstep(focusZ + 6.5f, focusZ + 38.0f, linZ) * 0.26f;
    float coc = max(fgCoC, bgCoC) * (1.0f - clamp(eyeMask, 0.0f, 1.0f));

    float3 sharpCol = sceneTex.sample(linearClampSampler, in.uv).rgb;
    float3 sceneCol = sharpCol;
    if (coc > 0.02f) {
        float2 texel = 1.0f / float2(max(sceneTex.get_width(), 1u), max(sceneTex.get_height(), 1u));
        float rad = coc * 2.2f;
        const float2 disc[8] = {
            float2( 1.0f,  0.0f), float2(-1.0f,  0.0f), float2( 0.0f,  1.0f), float2( 0.0f, -1.0f),
            float2( 0.7f,  0.7f), float2(-0.7f,  0.7f), float2( 0.7f, -0.7f), float2(-0.7f, -0.7f)
        };
        float3 discAcc = sharpCol;
        for (int i = 0; i < 8; ++i) {
            discAcc += sceneTex.sample(linearClampSampler, in.uv + disc[i] * texel * rad).rgb;
        }
        discAcc *= (1.0f / 9.0f);
        float3 wideBlur = dofTex.sample(linearClampSampler, in.uv).rgb;
        float3 bokehCol = mix(discAcc, wideBlur, smoothstep(0.12f, 0.72f, coc));
        sceneCol = mix(sharpCol, bokehCol, clamp(coc * 1.15f, 0.0f, 1.0f));
    }

    float3 bloomCol = bloomTex.sample(linearClampSampler, in.uv).rgb;
    float eyeAttenuation = 1.0f - clamp(eyeMask, 0.0f, 1.0f) * 0.95f;
    float2 centered = in.uv - 0.5f;
    float vignette = 1.0f - vignetteStrength * dot(centered, centered);

    float3 hdr = (sceneCol + bloomCol * (bloomStrength * eyeAttenuation)) * exposure * vignette;
    return float4(acesTonemap(hdr), 1.0f);
}
