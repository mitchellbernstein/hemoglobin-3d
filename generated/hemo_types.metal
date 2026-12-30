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

