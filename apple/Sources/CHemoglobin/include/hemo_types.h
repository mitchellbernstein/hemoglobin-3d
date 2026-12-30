#ifndef HEMO_TYPES_H
#define HEMO_TYPES_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifndef blood_f32x4_defined
#define blood_f32x4_defined
#if defined(__clang__)
typedef float blood_f32x4 __attribute__((ext_vector_type(4)));
#elif defined(__GNUC__)
typedef float blood_f32x4 __attribute__((vector_size(16)));
#elif defined(_MSC_VER) && defined(_M_ARM64)
#include <arm_neon.h>
typedef __n128 blood_f32x4;
#else
#error "blood_f32x4 requires Clang, GCC, or MSVC ARM64 vector ABI support"
#endif
#endif
typedef struct Vertex3D {
    blood_f32x4 pos_u;
    blood_f32x4 norm_v;
    blood_f32x4 color;
} Vertex3D;
_Static_assert(sizeof(Vertex3D) == 48, "Vertex3D: size");
_Static_assert(_Alignof(Vertex3D) == 16, "Vertex3D: align");
_Static_assert(offsetof(Vertex3D, pos_u) == 0, "Vertex3D.pos_u: offset");
_Static_assert(offsetof(Vertex3D, norm_v) == 16, "Vertex3D.norm_v: offset");
_Static_assert(offsetof(Vertex3D, color) == 32, "Vertex3D.color: offset");

typedef struct MeshInstance {
    blood_f32x4 model_col0;
    blood_f32x4 model_col1;
    blood_f32x4 model_col2;
    blood_f32x4 model_col3;
    blood_f32x4 albedo_roughness;
    blood_f32x4 emissive_metallic;
    blood_f32x4 params;
} MeshInstance;
_Static_assert(sizeof(MeshInstance) == 112, "MeshInstance: size");
_Static_assert(_Alignof(MeshInstance) == 16, "MeshInstance: align");
_Static_assert(offsetof(MeshInstance, model_col0) == 0, "MeshInstance.model_col0: offset");
_Static_assert(offsetof(MeshInstance, model_col1) == 16, "MeshInstance.model_col1: offset");
_Static_assert(offsetof(MeshInstance, model_col2) == 32, "MeshInstance.model_col2: offset");
_Static_assert(offsetof(MeshInstance, model_col3) == 48, "MeshInstance.model_col3: offset");
_Static_assert(offsetof(MeshInstance, albedo_roughness) == 64, "MeshInstance.albedo_roughness: offset");
_Static_assert(offsetof(MeshInstance, emissive_metallic) == 80, "MeshInstance.emissive_metallic: offset");
_Static_assert(offsetof(MeshInstance, params) == 96, "MeshInstance.params: offset");

typedef struct GrassInstance {
    blood_f32x4 pos_scale;
    blood_f32x4 dir_phase_kind;
} GrassInstance;
_Static_assert(sizeof(GrassInstance) == 32, "GrassInstance: size");
_Static_assert(_Alignof(GrassInstance) == 16, "GrassInstance: align");
_Static_assert(offsetof(GrassInstance, pos_scale) == 0, "GrassInstance.pos_scale: offset");
_Static_assert(offsetof(GrassInstance, dir_phase_kind) == 16, "GrassInstance.dir_phase_kind: offset");

typedef struct PointLight {
    blood_f32x4 pos_radius;
    blood_f32x4 color_intensity;
} PointLight;
_Static_assert(sizeof(PointLight) == 32, "PointLight: size");
_Static_assert(_Alignof(PointLight) == 16, "PointLight: align");
_Static_assert(offsetof(PointLight, pos_radius) == 0, "PointLight.pos_radius: offset");
_Static_assert(offsetof(PointLight, color_intensity) == 16, "PointLight.color_intensity: offset");

typedef struct FrameUniforms {
    blood_f32x4 vp_col0;
    blood_f32x4 vp_col1;
    blood_f32x4 vp_col2;
    blood_f32x4 vp_col3;
    blood_f32x4 inv_vp_col0;
    blood_f32x4 inv_vp_col1;
    blood_f32x4 inv_vp_col2;
    blood_f32x4 inv_vp_col3;
    blood_f32x4 camera_pos_time;
    blood_f32x4 sun_dir_intensity;
    blood_f32x4 sky_zenith_fog;
    blood_f32x4 sky_horizon_bloom;
    blood_f32x4 ground_ambient_exposure;
    blood_f32x4 viewport_wind;
    blood_f32x4 fog_color_near;
    blood_f32x4 bloom_tint_far;
    blood_f32x4 cursor_world_radius;
    blood_f32x4 cloud_pull_pos_morph;
} FrameUniforms;
_Static_assert(sizeof(FrameUniforms) == 288, "FrameUniforms: size");
_Static_assert(_Alignof(FrameUniforms) == 16, "FrameUniforms: align");
_Static_assert(offsetof(FrameUniforms, vp_col0) == 0, "FrameUniforms.vp_col0: offset");
_Static_assert(offsetof(FrameUniforms, vp_col1) == 16, "FrameUniforms.vp_col1: offset");
_Static_assert(offsetof(FrameUniforms, vp_col2) == 32, "FrameUniforms.vp_col2: offset");
_Static_assert(offsetof(FrameUniforms, vp_col3) == 48, "FrameUniforms.vp_col3: offset");
_Static_assert(offsetof(FrameUniforms, inv_vp_col0) == 64, "FrameUniforms.inv_vp_col0: offset");
_Static_assert(offsetof(FrameUniforms, inv_vp_col1) == 80, "FrameUniforms.inv_vp_col1: offset");
_Static_assert(offsetof(FrameUniforms, inv_vp_col2) == 96, "FrameUniforms.inv_vp_col2: offset");
_Static_assert(offsetof(FrameUniforms, inv_vp_col3) == 112, "FrameUniforms.inv_vp_col3: offset");
_Static_assert(offsetof(FrameUniforms, camera_pos_time) == 128, "FrameUniforms.camera_pos_time: offset");
_Static_assert(offsetof(FrameUniforms, sun_dir_intensity) == 144, "FrameUniforms.sun_dir_intensity: offset");
_Static_assert(offsetof(FrameUniforms, sky_zenith_fog) == 160, "FrameUniforms.sky_zenith_fog: offset");
_Static_assert(offsetof(FrameUniforms, sky_horizon_bloom) == 176, "FrameUniforms.sky_horizon_bloom: offset");
_Static_assert(offsetof(FrameUniforms, ground_ambient_exposure) == 192, "FrameUniforms.ground_ambient_exposure: offset");
_Static_assert(offsetof(FrameUniforms, viewport_wind) == 208, "FrameUniforms.viewport_wind: offset");
_Static_assert(offsetof(FrameUniforms, fog_color_near) == 224, "FrameUniforms.fog_color_near: offset");
_Static_assert(offsetof(FrameUniforms, bloom_tint_far) == 240, "FrameUniforms.bloom_tint_far: offset");
_Static_assert(offsetof(FrameUniforms, cursor_world_radius) == 256, "FrameUniforms.cursor_world_radius: offset");
_Static_assert(offsetof(FrameUniforms, cloud_pull_pos_morph) == 272, "FrameUniforms.cloud_pull_pos_morph: offset");

typedef struct DrawCommand {
    uint32_t mesh_id;
    uint32_t pipeline_kind;
    uint32_t first_index;
    uint32_t index_count;
    uint32_t first_instance;
    uint32_t instance_count;
    int32_t base_vertex;
    uint32_t sort_key;
} DrawCommand;
_Static_assert(sizeof(DrawCommand) == 32, "DrawCommand: size");
_Static_assert(_Alignof(DrawCommand) == 4, "DrawCommand: align");
_Static_assert(offsetof(DrawCommand, mesh_id) == 0, "DrawCommand.mesh_id: offset");
_Static_assert(offsetof(DrawCommand, pipeline_kind) == 4, "DrawCommand.pipeline_kind: offset");
_Static_assert(offsetof(DrawCommand, first_index) == 8, "DrawCommand.first_index: offset");
_Static_assert(offsetof(DrawCommand, index_count) == 12, "DrawCommand.index_count: offset");
_Static_assert(offsetof(DrawCommand, first_instance) == 16, "DrawCommand.first_instance: offset");
_Static_assert(offsetof(DrawCommand, instance_count) == 20, "DrawCommand.instance_count: offset");
_Static_assert(offsetof(DrawCommand, base_vertex) == 24, "DrawCommand.base_vertex: offset");
_Static_assert(offsetof(DrawCommand, sort_key) == 28, "DrawCommand.sort_key: offset");

typedef struct ScreenAnchor {
    uint32_t entity_id;
    uint32_t visible;
    float screen_x;
    float screen_y;
    float ndc_depth;
    float talking_weight;
    uint32_t color_rgba;
    uint32_t archetype;
} ScreenAnchor;
_Static_assert(sizeof(ScreenAnchor) == 32, "ScreenAnchor: size");
_Static_assert(_Alignof(ScreenAnchor) == 4, "ScreenAnchor: align");
_Static_assert(offsetof(ScreenAnchor, entity_id) == 0, "ScreenAnchor.entity_id: offset");
_Static_assert(offsetof(ScreenAnchor, visible) == 4, "ScreenAnchor.visible: offset");
_Static_assert(offsetof(ScreenAnchor, screen_x) == 8, "ScreenAnchor.screen_x: offset");
_Static_assert(offsetof(ScreenAnchor, screen_y) == 12, "ScreenAnchor.screen_y: offset");
_Static_assert(offsetof(ScreenAnchor, ndc_depth) == 16, "ScreenAnchor.ndc_depth: offset");
_Static_assert(offsetof(ScreenAnchor, talking_weight) == 20, "ScreenAnchor.talking_weight: offset");
_Static_assert(offsetof(ScreenAnchor, color_rgba) == 24, "ScreenAnchor.color_rgba: offset");
_Static_assert(offsetof(ScreenAnchor, archetype) == 28, "ScreenAnchor.archetype: offset");

typedef struct EngineStats {
    uint32_t frame_index;
    uint32_t total_entities;
    uint32_t visible_entities;
    uint32_t culled_entities;
    uint32_t grass_total;
    uint32_t grass_visible;
    uint32_t flower_visible;
    uint32_t draw_calls;
    uint32_t triangle_count;
    uint32_t light_count;
    uint32_t step_time_ns;
    uint32_t encode_time_ns;
} EngineStats;
_Static_assert(sizeof(EngineStats) == 48, "EngineStats: size");
_Static_assert(_Alignof(EngineStats) == 4, "EngineStats: align");
_Static_assert(offsetof(EngineStats, frame_index) == 0, "EngineStats.frame_index: offset");
_Static_assert(offsetof(EngineStats, total_entities) == 4, "EngineStats.total_entities: offset");
_Static_assert(offsetof(EngineStats, visible_entities) == 8, "EngineStats.visible_entities: offset");
_Static_assert(offsetof(EngineStats, culled_entities) == 12, "EngineStats.culled_entities: offset");
_Static_assert(offsetof(EngineStats, grass_total) == 16, "EngineStats.grass_total: offset");
_Static_assert(offsetof(EngineStats, grass_visible) == 20, "EngineStats.grass_visible: offset");
_Static_assert(offsetof(EngineStats, flower_visible) == 24, "EngineStats.flower_visible: offset");
_Static_assert(offsetof(EngineStats, draw_calls) == 28, "EngineStats.draw_calls: offset");
_Static_assert(offsetof(EngineStats, triangle_count) == 32, "EngineStats.triangle_count: offset");
_Static_assert(offsetof(EngineStats, light_count) == 36, "EngineStats.light_count: offset");
_Static_assert(offsetof(EngineStats, step_time_ns) == 40, "EngineStats.step_time_ns: offset");
_Static_assert(offsetof(EngineStats, encode_time_ns) == 44, "EngineStats.encode_time_ns: offset");

#endif

// Pipeline kind tags
#define HEMO_PIPE_SKY 0u
#define HEMO_PIPE_TERRAIN 1u
#define HEMO_PIPE_GRASS_INSTANCED 2u
#define HEMO_PIPE_CHARACTER_OPAQUE 3u
#define HEMO_PIPE_CHARACTER_GLOW 4u
#define HEMO_PIPE_DISTANT_HILLS 5u
