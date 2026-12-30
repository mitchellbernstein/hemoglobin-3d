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
// Hemoglobin-3D Metal 3.x Shaders (compiled with safe math mode)
// ============================================================================

struct PostParams {
    // Blur pass: xy = normalized texel step direction, z = radius scale, w = unused.
    // Composite pass: x = exposure, y = bloomStrength, z = vignette, w = unused.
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

// Cofactor/adjoint upper-3x3 matrix for accurate normal transformation under squash-and-stretch.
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

static inline float fbmClouds(float2 p) {
    float sum = 0.0f;
    float amp = 0.52f;
    float2 shift = float2(19.7f, 7.3f);
    for (int i = 0; i < 4; ++i) {
        sum += amp * valueNoise(p);
        p = float2(p.x * 1.98f - p.y * 0.34f, p.x * 0.34f + p.y * 1.98f) + shift;
        amp *= 0.50f;
    }
    return sum;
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
        if (d2 < radius * radius * 2.1f) {
            float dist = sqrt(d2 + 0.06f);
            float fall = clamp(1.0f - dist / (radius * 1.25f), 0.0f, 1.0f);
            float att = (fall * fall) / (0.45f + d2 * 1.15f);
            float3 ldir = delta / dist;
            float ndl = clamp(dot(worldNormal, ldir), 0.0f, 1.0f);
            float wrap = clamp(ndl * 0.72f + upBoost, 0.0f, 1.0f);
            float intensity = pl.color_intensity.w * att * wrap;
            acc += pl.color_intensity.rgb * intensity;
        }
    }
    return acc;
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

// MARK: - Pass 0: Atmospheric Coastal Azure Sky & Wispy FBM Clouds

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
    float3 rayDir = safeNormalize(farWorld.xyz * invW - u.camera_pos_time.xyz);
    float time = u.camera_pos_time.w;
    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);

    // Coastal azure zenith blending smoothly into misty blue-white horizon.
    float elev = clamp(rayDir.y, -0.25f, 1.0f);
    float grad = safePow(clamp(1.0f - clamp(elev, 0.0f, 1.0f) * 1.45f, 0.0f, 1.0f), 1.15f);
    float3 zenith = mix(u.sky_zenith_fog.rgb * 0.72f, float3(0.11f, 0.24f, 0.56f), 0.55f);
    float3 horizon = mix(u.sky_horizon_bloom.rgb * 0.80f, float3(0.46f, 0.62f, 0.84f), 0.50f);
    float3 sky = mix(zenith, horizon, grad);

    // Subtle warm atmospheric horizon band behind the distant hills.
    float bandDiff = rayDir.y - 0.02f;
    float horizonBand = exp(-(bandDiff * bandDiff) * 52.0f) * 0.14f;
    sky += float3(0.96f, 0.92f, 0.85f) * horizonBand;

    // Gentle soft solar aureole (kept subtle so avatar glow stays hero).
    float sunCos = clamp(dot(rayDir, sunDir), 0.0f, 1.0f);
    sky += float3(1.0f, 0.94f, 0.82f) * (safePow(sunCos, 16.0f) * 0.10f + safePow(sunCos, 240.0f) * 0.24f);

    // Layered drifting wispy FBM clouds above the horizon.
    if (rayDir.y > 0.015f) {
        float cloudPlane = 1.0f / (rayDir.y + 0.18f);
        float2 cloudUV = rayDir.xz * cloudPlane * 0.82f + float2(time * 0.014f, time * 0.004f);
        float c1 = fbmClouds(cloudUV * 1.25f + float2(0.8f, -0.3f));
        float c2 = fbmClouds(cloudUV * 2.75f - float2(time * 0.008f + 1.5f, 0.4f));
        float wisp = smoothstep(0.50f, 0.86f, c1 * 0.72f + c2 * 0.28f);
        float horizonFade = smoothstep(0.015f, 0.22f, rayDir.y);
        float zenithFade = 1.0f - smoothstep(0.58f, 0.95f, rayDir.y) * 0.35f;
        float cloudAlpha = wisp * horizonFade * zenithFade * 0.20f;
        float3 cloudColor = mix(float3(0.92f, 0.95f, 1.0f), float3(1.0f, 0.97f, 0.91f), safePow(sunCos, 2.0f));
        sky = mix(sky, cloudColor, cloudAlpha);
    }

    SceneMRTOut out;
    out.color = float4(sky, 1.0f);
    out.emissiveAndEyeMask = float4(0.0f, 0.0f, 0.0f, 0.0f);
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
    float3 fogColor = mix(u.fog_color_near.rgb, float3(0.48f, 0.62f, 0.80f), 0.5f);
    float haze = clamp(0.14f + in.layer * 0.30f + in.heightV * 0.16f, 0.0f, 0.88f);
    float3 baseTint = in.color * float3(0.58f, 0.63f, 0.75f);
    // Gentle valley mist hugging the lower base of each ridge.
    float baseMist = (1.0f - smoothstep(0.0f, 0.45f, in.heightV)) * 0.18f;
    float3 col = mix(baseTint, fogColor, clamp(haze + baseMist, 0.0f, 0.90f));

    SceneMRTOut out;
    out.color = float4(col, 1.0f);
    out.emissiveAndEyeMask = float4(0.0f, 0.0f, 0.0f, 0.0f);
    return out;
}

// MARK: - Pass 2: Rolling Meadow Terrain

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
    float ndl = 0.28f + 0.72f * clamp(dot(n, sunDir), 0.0f, 1.0f);

    // Subtle organic turf variation so close-up ground has gentle tactile texture.
    float turf = valueNoise(in.worldPos.xz * 2.2f) * 0.6f + valueNoise(in.worldPos.xz * 6.5f) * 0.4f;
    float3 albedo = in.baseColor * (0.88f + 0.24f * turf);

    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    float3 pointRGB = evalPointLights(lights, lightCount, in.worldPos, n, 0.45f);

    float3 lit = albedo * float3(0.56f, 0.66f, 0.48f) * ndl + pointRGB * float3(0.22f, 0.24f, 0.22f);

    // Crisp foreground; smooth atmospheric mist beginning beyond 9.5m.
    float dist = length(u.camera_pos_time.xyz - in.worldPos);
    float fog = smoothstep(9.5f, 28.0f, dist) * 0.72f;
    float3 fogColor = mix(u.fog_color_near.rgb, float3(0.48f, 0.62f, 0.80f), 0.5f);
    float3 finalColor = mix(lit, fogColor, fog);

    SceneMRTOut out;
    out.color = float4(finalColor, 1.0f);
    out.emissiveAndEyeMask = float4(pointRGB * 0.032f, 0.0f);
    return out;
}

// MARK: - Pass 3a: Instanced Wind-Animated Grass Blades

struct GrassOut {
    float4 position [[position]];
    float3 worldPos;
    float3 worldNormal;
    float3 vertexColor;
    float tipV;
    float phase;
};

vertex GrassOut grass_vs(
    uint vid [[vertex_id]],
    uint iid [[instance_id]],
    const device Vertex3D* vertices [[buffer(0)]],
    constant FrameUniforms& u [[buffer(1)]],
    const device GrassInstance* grassInstances [[buffer(3)]]
) {
    GrassInstance g = grassInstances[iid];
    GrassOut out;

    // Wildflower instances share this buffer (kind >= 0.5); clip them cleanly here.
    if (g.dir_phase_kind.w >= 0.5f) {
        out.position = float4(0.0f, 0.0f, 2.0f, 1.0f);
        out.worldPos = float3(0.0f);
        out.worldNormal = float3(0.0f, 1.0f, 0.0f);
        out.vertexColor = float3(0.0f);
        out.tipV = 0.0f;
        out.phase = 0.0f;
        return out;
    }

    Vertex3D v = vertices[vid];
    float3 basePos = g.pos_scale.xyz;
    float scale = g.pos_scale.w;
    float2 lean = g.dir_phase_kind.xy;
    float phase = g.dir_phase_kind.z;
    float time = u.camera_pos_time.w;
    float wind = u.viewport_wind.z;

    // Orient blade ribbon along its natural lean direction.
    float2 fwdXZ = (dot(lean, lean) > 1.0e-5f) ? safeNormalize2(lean) : float2(sin(phase), cos(phase));
    float2 rightXZ = float2(-fwdXZ.y, fwdXZ.x);

    float bladeV = clamp(v.norm_v.y, 0.0f, 1.0f);
    float bend = bladeV * bladeV;
    float primarySway = sin(time * 1.9f + basePos.x * 0.45f + basePos.z * 0.35f + phase) * 0.14f * wind;
    float gustSway = sin(time * 3.2f + basePos.x * 0.85f - basePos.z * 0.62f + phase * 1.7f) * 0.045f * wind;
    float sway = primarySway + gustSway;

    float3 local = v.pos_u.xyz;
    float widthScale = scale * 1.18f;
    float3 worldPos = basePos
        + float3(rightXZ.x, 0.0f, rightXZ.y) * (local.x * widthScale)
        + float3(0.0f, local.y * scale, 0.0f)
        + float3(fwdXZ.x, 0.0f, fwdXZ.y) * (local.z * scale)
        + float3((lean.x + sway) * scale * bend, -abs(sway) * 0.08f * scale * bend, lean.y * 0.45f * scale * bend);

    float3 nLocal = v.norm_v.xyz;
    float3 worldNormal = safeNormalize(
        float3(rightXZ.x, 0.0f, rightXZ.y) * nLocal.x
        + float3(0.0f, nLocal.y, 0.0f)
        + float3(fwdXZ.x, 0.0f, fwdXZ.y) * nLocal.z
    );

    out.position = makeVP(u) * float4(worldPos, 1.0f);
    out.worldPos = worldPos;
    out.worldNormal = worldNormal;
    out.vertexColor = v.color.rgb;
    out.tipV = bladeV;
    out.phase = phase;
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

    float shadeVar = 0.78f + 0.36f * sin(in.phase * 3.0f);
    float3 baseCol = float3(0.025f, 0.095f, 0.015f);
    float3 tipCol = float3(0.18f, 0.40f, 0.055f) * shadeVar;
    float3 albedo = mix(baseCol, tipCol, safePow(in.tipV, 0.85f));

    // Gentle upward-biased lighting with translucent sun rim through grass tips.
    float3 shadeN = safeNormalize(mix(in.worldNormal, float3(0.0f, 1.0f, 0.0f), 0.62f));
    float ndl = 0.42f + 0.58f * clamp(dot(shadeN, sunDir), 0.0f, 1.0f);
    float backSun = safePow(clamp(dot(-viewDir, sunDir), 0.0f, 1.0f), 3.0f) * in.tipV * 0.22f;

    uint lightCount = uint(u.viewport_wind.w + 0.5f);
    float3 pointRGB = evalPointLights(lights, lightCount, in.worldPos, float3(0.0f, 1.0f, 0.0f), 0.72f);

    float3 lit = albedo * ndl
        + float3(0.45f, 0.68f, 0.14f) * backSun
        + pointRGB * mix(0.14f, 0.34f, in.tipV);

    float fog = smoothstep(10.5f, 24.0f, dist) * 0.58f;
    float3 fogColor = mix(u.fog_color_near.rgb, float3(0.44f, 0.58f, 0.78f), 0.55f);
    float3 finalColor = mix(lit, fogColor, fog);

    SceneMRTOut out;
    out.color = float4(finalColor, 1.0f);
    out.emissiveAndEyeMask = float4(pointRGB * mix(0.018f, 0.052f, in.tipV), 0.0f);
    return out;
}

// MARK: - Pass 3b: Instanced Crisp White Daisy Wildflowers (Analytic 6-Petal SDF)

struct FlowerOut {
    float4 position [[position]];
    float3 worldPos;
    float2 quadUV; // [-1, 1] for daisy head; stem uses part < 0.5
    float part;    // 0.0 = stem, 1.0 = daisy blossom
    float kind;    // 1.0 = crisp white daisy, 2.0 = warm yellow-white daisy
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

    // Grass blades share this buffer (kind < 0.5); clip them cleanly here.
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

    float sway = sin(time * 1.9f + basePos.x * 0.45f + basePos.z * 0.35f + phase) * 0.13f * wind;
    float headH = 0.28f * scale;
    float3 headPos = basePos + float3((lean.x + sway) * scale, headH, lean.y * 0.5f * scale);

    float3 toCamXZ = u.camera_pos_time.xyz - basePos;
    float2 camFwd2 = (dot(toCamXZ.xz, toCamXZ.xz) > 1.0e-5f) ? safeNormalize2(toCamXZ.xz) : float2(0.0f, 1.0f);
    float3 camRight = float3(camFwd2.y, 0.0f, -camFwd2.x);
    float3 headUp = safeNormalize(float3(camFwd2.x * 0.55f, 0.84f, camFwd2.y * 0.55f));

    // Quad corner coordinates for 2 triangles (6 vertices).
    const float2 corners[6] = {
        float2(-1.0f, -1.0f), float2( 1.0f, -1.0f), float2(-1.0f,  1.0f),
        float2( 1.0f, -1.0f), float2( 1.0f,  1.0f), float2(-1.0f,  1.0f)
    };

    float3 worldPos;
    if (vid < 6u) {
        // Slender green stem quad linking terrain root to blossom center.
        float2 c = corners[vid];
        float t = c.y * 0.5f + 0.5f;
        float stemHalfW = 0.013f * scale;
        float3 spine = mix(basePos, headPos, t);
        worldPos = spine + camRight * (c.x * stemHalfW);
        out.quadUV = float2(c.x, t);
        out.part = 0.0f;
    } else {
        // Tilted crisp daisy blossom card facing gently up toward camera and sky.
        float2 c = corners[vid - 6u];
        float blossomRad = 0.115f * scale;
        worldPos = headPos
            + camRight * (c.x * blossomRad)
            + headUp * (c.y * blossomRad * 0.86f)
            + float3(camFwd2.x, 0.0f, camFwd2.y) * (0.015f * scale);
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
    float fog = smoothstep(10.5f, 24.0f, dist) * 0.50f;
    float3 fogColor = mix(u.fog_color_near.rgb, float3(0.44f, 0.58f, 0.78f), 0.55f);

    float3 col;
    float3 em = float3(0.0f);

    if (in.part < 0.5f) {
        // Fresh green stem shading from root to blossom.
        col = mix(float3(0.05f, 0.20f, 0.03f), float3(0.14f, 0.38f, 0.06f), in.quadUV.y) + pointRGB * 0.18f;
        em = pointRGB * 0.02f;
    } else {
        float2 p = in.quadUV;
        float r = length(p);
        float ang = atan2(p.y, p.x);
        // 6 rounded crisp daisy petals rotated deterministically per instance.
        float lobe = 0.68f + 0.30f * cos(ang * 6.0f + in.phase);
        float aa = max(fwidth(r), 0.02f);
        float petalMask = 1.0f - smoothstep(lobe - aa, lobe + aa, r);
        if (petalMask < 0.04f) {
            discard_fragment();
        }

        // Warm golden center disc vs crisp white / warm cream petals.
        float centerMask = 1.0f - smoothstep(0.30f - aa, 0.34f + aa, r);
        bool isWarm = (in.kind > 1.5f);
        float3 petalBase = isWarm ? float3(0.98f, 0.92f, 0.76f) : float3(0.95f, 0.96f, 0.99f);
        float petalCrease = 0.86f + 0.14f * smoothstep(0.28f, 0.75f, r);
        float3 petalCol = petalBase * petalCrease + pointRGB * 0.24f;
        float3 discCol = isWarm ? float3(0.97f, 0.64f, 0.08f) : float3(0.99f, 0.76f, 0.12f);
        // Slight sunlit gradient across pollen disc.
        discCol *= 0.88f + 0.20f * clamp(p.y + 0.3f, 0.0f, 1.0f);

        col = mix(petalCol, discCol, centerMask);
        em = pointRGB * 0.03f + discCol * (centerMask * 0.06f);
    }

    SceneMRTOut out;
    out.color = float4(mix(col, fogColor, fog), 1.0f);
    out.emissiveAndEyeMask = float4(em, 0.0f);
    return out;
}

// MARK: - Pass 4: Stylized Translucent Gummy-Jewel Avatars + Obsidian Eyes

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
    // Keep front-facing shading valid for mixed-winding procedural character meshes.
    if (dot(n, viewDir) < 0.0f) {
        n = -n;
    }

    float3 sunDir = safeNormalize(u.sun_dir_intensity.xyz);
    float3 halfVec = safeNormalize(sunDir + viewDir);
    float ndl = clamp(dot(n, sunDir), 0.0f, 1.0f);
    float ndh = clamp(dot(n, halfVec), 0.0f, 1.0f);
    float ndv = clamp(dot(n, viewDir), 0.0f, 1.0f);

    SceneMRTOut out;

    // matID 2.0: crisp pure-white eye specular catchlight bead.
    if (in.matID > 1.5f && in.matID < 2.5f) {
        float3 col = float3(0.99f, 0.995f, 1.0f);
        out.color = float4(col, 1.0f);
        out.emissiveAndEyeMask = float4(0.18f, 0.18f, 0.18f, 0.0f);
        return out;
    }

    // matID 1.0: deep un-washed glossy jet-black obsidian eye pupil (bloom protected!).
    if (in.matID > 0.5f && in.matID < 1.5f) {
        float spec = safePow(ndh, 72.0f) * 0.62f;
        float rim = safePow(1.0f - ndv, 4.0f) * 0.05f;
        float3 col = float3(0.008f, 0.010f, 0.014f) + float3(spec) + in.albedo * rim;
        out.color = float4(col, 1.0f);
        out.emissiveAndEyeMask = float4(0.0f, 0.0f, 0.0f, 1.0f);
        return out;
    }

    // matID 0.0: richly saturated gummy-jewel body; matID 3.0: translucent sprout leaf accent.
    float3 tint = in.albedo;
    if (in.matID > 2.5f) {
        tint = mix(in.albedo, float3(0.35f, 0.98f, 0.38f), 0.28f);
    }

    float wrapDiff = 0.26f + 0.74f * ndl;
    float fresnel = safePow(1.0f - ndv, 2.35f);
    float specPow = mix(52.0f, 16.0f, in.roughness);
    float spec = safePow(ndh, specPow) * 0.85f;
    // Translucent internal subsurface scatter glow when backlit by the sky sun.
    float backSSS = safePow(clamp(dot(-viewDir, sunDir), 0.0f, 1.0f), 2.5f) * (1.0f - ndv * 0.5f) * 0.26f;
    float lowerAO = 0.58f + 0.42f * clamp(n.y * 0.5f + 0.5f, 0.0f, 1.0f);

    float3 bodyCol = tint * (0.68f * wrapDiff * in.vertShade * lowerAO + backSSS)
        + float3(0.92f, 0.94f, 1.0f) * spec;

    // Concentrate radiant bloom strongly on Fresnel rim so body interior stays jewel-saturated.
    float3 glowCol = in.emissive * (0.11f + fresnel * 1.15f);

    out.color = float4(bodyCol + glowCol, 1.0f);
    out.emissiveAndEyeMask = float4(glowCol, 0.0f);
    return out;
}

// MARK: - Post-Processing: Downsample, Separable Gaussian Bloom, ACES Composite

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

fragment float4 bloom_downsample_fs(
    PostOut in [[stage_in]],
    texture2d<float, access::sample> emissiveTex [[texture(0)]]
) {
    float2 texel = 1.0f / float2(max(emissiveTex.get_width(), 1u), max(emissiveTex.get_height(), 1u));
    float2 uv = in.uv;

    // 4-tap bilinear tent downsample (16 source pixels smoothly averaged).
    float3 c0 = emissiveTex.sample(linearClampSampler, uv + texel * float2(-1.0f, -1.0f)).rgb;
    float3 c1 = emissiveTex.sample(linearClampSampler, uv + texel * float2( 1.0f, -1.0f)).rgb;
    float3 c2 = emissiveTex.sample(linearClampSampler, uv + texel * float2(-1.0f,  1.0f)).rgb;
    float3 c3 = emissiveTex.sample(linearClampSampler, uv + texel * float2( 1.0f,  1.0f)).rgb;
    float3 center = emissiveTex.sample(linearClampSampler, uv).rgb;
    float3 avg = (c0 + c1 + c2 + c3) * 0.1875f + center * 0.25f;
    return float4(max(avg, float3(0.0f)), 1.0f);
}

fragment float4 bloom_blur_fs(
    PostOut in [[stage_in]],
    texture2d<float, access::sample> srcTex [[texture(0)]],
    constant PostParams& params [[buffer(5)]]
) {
    float2 dir = params.values.xy * params.values.z;
    // 9-tap separable Gaussian weights summing to 1.0.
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

fragment float4 tonemap_composite_fs(
    PostOut in [[stage_in]],
    texture2d<float, access::sample> sceneTex [[texture(0)]],
    texture2d<float, access::sample> bloomTex [[texture(1)]],
    texture2d<float, access::sample> emissiveTex [[texture(2)]],
    constant PostParams& params [[buffer(5)]]
) {
    float exposure = params.values.x;
    float bloomStrength = params.values.y;
    float vignetteStrength = params.values.z;

    float3 sceneCol = sceneTex.sample(linearClampSampler, in.uv).rgb;
    float3 bloomCol = bloomTex.sample(linearClampSampler, in.uv).rgb;
    float eyeMask = emissiveTex.sample(linearClampSampler, in.uv).a;

    // Protect deep obsidian eye pupils from bloom veil so expressions remain razor sharp.
    float eyeAttenuation = 1.0f - clamp(eyeMask, 0.0f, 1.0f) * 0.94f;
    float2 centered = in.uv - 0.5f;
    float vignette = 1.0f - vignetteStrength * dot(centered, centered);

    float3 hdr = (sceneCol + bloomCol * (bloomStrength * eyeAttenuation)) * exposure * vignette;
    float3 mapped = acesTonemap(hdr);

    // Output linear RGB: MTKView colorPixelFormat (.bgra8Unorm_srgb) performs exact sRGB encode.
    return float4(mapped, 1.0f);
}
