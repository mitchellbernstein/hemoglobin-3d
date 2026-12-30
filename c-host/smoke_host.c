/*
 * Hemoglobin-3D C11 FFI smoke host.
 *
 * Links against build/libhemoglobin.a and exercises every exported symbol in
 * generated/hemo.h across 120 simulated frames while checking trap state,
 * buffer strides against generated/hemo_types.h, non-zero counts, index
 * bounds, and floating-point finiteness.
 */

#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#include "hemo.h"
#include "hemo_types.h"

/* Lock FFI flat-array strides to the generated ABI struct layouts. */
_Static_assert(sizeof(Vertex3D) == 12u * sizeof(float), "Vertex3D float stride");
_Static_assert(sizeof(MeshInstance) == 28u * sizeof(float), "MeshInstance float stride");
_Static_assert(sizeof(GrassInstance) == 8u * sizeof(float), "GrassInstance float stride");
_Static_assert(sizeof(PointLight) == 8u * sizeof(float), "PointLight float stride");
_Static_assert(sizeof(FrameUniforms) == 72u * sizeof(float), "FrameUniforms float stride");
_Static_assert(sizeof(DrawCommand) == 8u * sizeof(uint32_t), "DrawCommand u32 stride");
_Static_assert(sizeof(ScreenAnchor) == 8u * sizeof(float), "ScreenAnchor float stride");
_Static_assert(sizeof(EngineStats) == 12u * sizeof(uint32_t), "EngineStats u32 stride");

static void fail_msg(const char *msg) {
    fprintf(stderr, "smoke_host FAIL: %s\n", msg);
    exit(1);
}

static void check_no_trap(const char *where) {
    int32_t code = blood_last_trap_code();
    if (code != 0) {
        const char *msg = blood_last_trap_msg();
        fprintf(stderr, "smoke_host TRAP at %s: code=%d msg=%s\n",
                where, code, msg ? msg : "(null)");
        exit(1);
    }
}

static void check_all_finite(const char *label, const float *data, size_t count) {
    for (size_t i = 0; i < count; i++) {
        if (!isfinite(data[i])) {
            fprintf(stderr, "smoke_host FAIL: non-finite float in %s[%zu]=%f\n",
                    label, i, (double)data[i]);
            exit(1);
        }
    }
}

static void *xmalloc(size_t count, size_t elem_size) {
    if (count == 0 || elem_size == 0) {
        return NULL;
    }
    if (count > SIZE_MAX / elem_size) {
        fail_msg("allocation size overflow");
    }
    void *ptr = malloc(count * elem_size);
    if (!ptr) {
        fail_msg("out of memory");
    }
    return ptr;
}

int main(void) {
    int32_t enter_rc = blood_thread_enter();
    if (enter_rc != 0) {
        fprintf(stderr, "smoke_host FAIL: blood_thread_enter returned %d\n", enter_rc);
        return 1;
    }
    check_no_trap("blood_thread_enter");

    uint64_t handle = hemo_create(1280u, 720u, 42ull);
    check_no_trap("hemo_create");
    if (handle == 0ull) {
        fail_msg("hemo_create returned null handle");
    }

    /* Static geometry query and copy. */
    uint32_t vertex_count = hemo_vertex_count(handle);
    check_no_trap("hemo_vertex_count");
    uint32_t index_count = hemo_index_count(handle);
    check_no_trap("hemo_index_count");
    if (vertex_count == 0u || index_count == 0u) {
        fail_msg("geometry counts must be non-zero");
    }

    size_t vert_floats = (size_t)vertex_count * 12u;
    float *vertices = (float *)xmalloc(vert_floats, sizeof(float));
    uint32_t *indices = (uint32_t *)xmalloc((size_t)index_count, sizeof(uint32_t));

    uint32_t verts_copied = hemo_copy_vertices(handle, vertices, vert_floats);
    check_no_trap("hemo_copy_vertices");
    if (verts_copied != vertex_count) {
        fail_msg("vertex copy count mismatch");
    }
    check_all_finite("vertices", vertices, vert_floats);

    uint32_t indices_copied = hemo_copy_indices(handle, indices, (size_t)index_count);
    check_no_trap("hemo_copy_indices");
    if (indices_copied != index_count) {
        fail_msg("index copy count mismatch");
    }
    for (uint32_t i = 0; i < index_count; i++) {
        if (indices[i] >= vertex_count) {
            fprintf(stderr, "smoke_host FAIL: index[%u]=%u out of bounds (vertex_count=%u)\n",
                    i, indices[i], vertex_count);
            exit(1);
        }
    }

    /* Simulate 120 frames exercising every mutating control API. */
    const float dt = 1.0f / 60.0f;
    for (uint32_t frame = 0; frame < 120u; frame++) {
        float t = (float)frame / 119.0f;
        float nx = t * 2.0f - 1.0f;
        float ny = 0.5f - t;
        hemo_set_pointer(handle, nx, ny, (frame % 30u == 0u) ? 1u : 0u);
        check_no_trap("hemo_set_pointer");

        if (frame >= 20u && frame < 40u) {
            hemo_orbit_camera(handle, 0.015f, -0.005f, -0.02f);
            check_no_trap("hemo_orbit_camera");
        }
        if (frame == 0u || frame == 30u || frame == 60u || frame == 90u) {
            hemo_set_onboarding_step(handle, frame / 30u);
            check_no_trap("hemo_set_onboarding_step");
        }
        if (frame == 10u || frame == 45u || frame == 75u) {
            hemo_trigger_talk(handle, (frame / 30u) % 3u);
            check_no_trap("hemo_trigger_talk");
        }
        if (frame == 50u) {
            hemo_resize(handle, 1600u, 900u);
            check_no_trap("hemo_resize(1600,900)");
        } else if (frame == 80u) {
            hemo_resize(handle, 1280u, 720u);
            check_no_trap("hemo_resize(1280,720)");
        }
        if (frame == 100u) {
            hemo_randomize_avatars(handle, 1337ull);
            check_no_trap("hemo_randomize_avatars");
        }
        if (frame == 110u) {
            hemo_set_avatar(handle, 1u, 3u, 4u);
            check_no_trap("hemo_set_avatar");
        }

        hemo_step(handle, dt);
        check_no_trap("hemo_step");
    }

    /* Frame uniforms. */
    float uniforms[72];
    uint32_t uniforms_copied = hemo_copy_frame_uniforms(handle, uniforms, 72u);
    check_no_trap("hemo_copy_frame_uniforms");
    if (uniforms_copied != 72u) {
        fail_msg("frame uniform copy count mismatch");
    }
    check_all_finite("frame_uniforms", uniforms, 72u);

    /* Bend field texture copy + cloud drag APIs. */
    uint32_t bend_dim = hemo_bend_grid_dim();
    check_no_trap("hemo_bend_grid_dim");
    if (bend_dim != 64u) {
        fail_msg("unexpected bend grid dim");
    }
    uint32_t *bend_texels = (uint32_t *)xmalloc((size_t)(bend_dim * bend_dim), sizeof(uint32_t));
    uint32_t bend_copied = hemo_copy_bend_field(handle, bend_texels, (size_t)(bend_dim * bend_dim));
    check_no_trap("hemo_copy_bend_field");
    if (bend_copied != bend_dim * bend_dim) {
        fail_msg("bend field copy count mismatch");
    }
    free(bend_texels);

    uint32_t cloud_hit = hemo_cloud_drag_begin(handle, 0.0f, 0.36f);
    check_no_trap("hemo_cloud_drag_begin");
    if (cloud_hit != 0u) {
        hemo_cloud_drag_move(handle, 0.04f, -0.05f);
        check_no_trap("hemo_cloud_drag_move");
        (void)hemo_cloud_drag_end(handle);
        check_no_trap("hemo_cloud_drag_end");
    }

    /* Query all dynamic per-frame counts after simulation. */
    uint32_t mesh_count = hemo_mesh_instance_count(handle);
    check_no_trap("hemo_mesh_instance_count");
    uint32_t grass_count = hemo_grass_instance_count(handle);
    check_no_trap("hemo_grass_instance_count");
    uint32_t light_count = hemo_point_light_count(handle);
    check_no_trap("hemo_point_light_count");
    uint32_t draw_count = hemo_draw_command_count(handle);
    check_no_trap("hemo_draw_command_count");
    uint32_t anchor_count = hemo_anchor_count(handle);
    check_no_trap("hemo_anchor_count");

    if (mesh_count == 0u || grass_count == 0u || light_count == 0u ||
        draw_count == 0u || anchor_count == 0u) {
        fail_msg("per-frame buffer counts must all be non-zero");
    }

    size_t mesh_floats = (size_t)mesh_count * 28u;
    size_t grass_floats = (size_t)grass_count * 8u;
    size_t light_floats = (size_t)light_count * 8u;
    size_t draw_u32s = (size_t)draw_count * 8u;
    size_t anchor_floats = (size_t)anchor_count * 8u;

    float *mesh_instances = (float *)xmalloc(mesh_floats, sizeof(float));
    float *grass_instances = (float *)xmalloc(grass_floats, sizeof(float));
    float *point_lights = (float *)xmalloc(light_floats, sizeof(float));
    uint32_t *draw_commands = (uint32_t *)xmalloc(draw_u32s, sizeof(uint32_t));
    float *anchors = (float *)xmalloc(anchor_floats, sizeof(float));
    uint32_t *anchor_colors = (uint32_t *)xmalloc((size_t)anchor_count, sizeof(uint32_t));

    if (hemo_copy_mesh_instances(handle, mesh_instances, mesh_floats) != mesh_count) {
        fail_msg("mesh instance copy count mismatch");
    }
    check_no_trap("hemo_copy_mesh_instances");
    check_all_finite("mesh_instances", mesh_instances, mesh_floats);

    if (hemo_copy_grass_instances(handle, grass_instances, grass_floats) != grass_count) {
        fail_msg("grass instance copy count mismatch");
    }
    check_no_trap("hemo_copy_grass_instances");
    check_all_finite("grass_instances", grass_instances, grass_floats);

    if (hemo_copy_point_lights(handle, point_lights, light_floats) != light_count) {
        fail_msg("point light copy count mismatch");
    }
    check_no_trap("hemo_copy_point_lights");
    check_all_finite("point_lights", point_lights, light_floats);

    if (hemo_copy_draw_commands(handle, draw_commands, draw_u32s) != draw_count) {
        fail_msg("draw command copy count mismatch");
    }
    check_no_trap("hemo_copy_draw_commands");
    for (uint32_t i = 0; i < draw_count; i++) {
        uint32_t pipe_kind = draw_commands[(size_t)i * 8u + 1u];
        if (pipe_kind > HEMO_PIPE_DISTANT_HILLS) {
            fail_msg("unexpected pipeline_kind in draw command");
        }
    }

    if (hemo_copy_anchors(handle, anchors, anchor_floats) != anchor_count) {
        fail_msg("anchor copy count mismatch");
    }
    check_no_trap("hemo_copy_anchors");
    check_all_finite("anchors", anchors, anchor_floats);

    if (hemo_copy_anchor_colors(handle, anchor_colors, (size_t)anchor_count) != anchor_count) {
        fail_msg("anchor color copy count mismatch");
    }
    check_no_trap("hemo_copy_anchor_colors");
    for (uint32_t i = 0; i < anchor_count; i++) {
        if ((anchor_colors[i] & 0xFFu) != 0xFFu) {
            fail_msg("expected opaque alpha on anchor color");
        }
    }

    uint32_t stats[12];
    if (hemo_copy_stats(handle, stats, 12u) != 12u) {
        fail_msg("stats copy count mismatch");
    }
    check_no_trap("hemo_copy_stats");

    uint32_t frame_index = stats[0];
    uint32_t grass_visible = stats[5];
    uint32_t flower_visible = stats[6];
    uint32_t draw_calls = stats[7];
    uint32_t triangles = stats[8];
    uint32_t stat_lights = stats[9];

    if (frame_index != 120u) {
        fprintf(stderr, "smoke_host FAIL: expected frame_index=120, got %u\n", frame_index);
        exit(1);
    }
    if (grass_visible == 0u || triangles == 0u || draw_calls != draw_count || stat_lights != light_count) {
        fail_msg("stats consistency check failed");
    }

    hemo_destroy(handle);
    check_no_trap("hemo_destroy");

    /* Verify explicit density creation + avatar setter + cloud spawning with zero traps and zero NaNs. */
    uint64_t handle2 = hemo_create_ex(1280u, 720u, 7ull, 2000u, 300u);
    check_no_trap("hemo_create_ex");
    if (handle2 == 0ull) {
        fail_msg("hemo_create_ex returned null handle");
    }
    uint32_t av_before = hemo_avatar_count(handle2);
    check_no_trap("hemo_avatar_count(before)");
    if (av_before != 4u) {
        fprintf(stderr, "smoke_host FAIL: expected 4 starting avatars, got %u\n", av_before);
        exit(1);
    }
    uint32_t av_after = hemo_spawn_from_cloud(handle2);
    check_no_trap("hemo_spawn_from_cloud");
    if (av_after != 5u || hemo_avatar_count(handle2) != 5u) {
        fprintf(stderr, "smoke_host FAIL: expected 5 avatars after spawn, got %u\n", av_after);
        exit(1);
    }
    hemo_set_avatar(handle2, 1u, 3u, 4u);
    check_no_trap("hemo_set_avatar(handle2)");
    for (uint32_t f = 0; f < 40u; f++) {
        hemo_step(handle2, dt);
        check_no_trap("hemo_step(handle2)");
    }
    uint32_t ex_grass_count = hemo_grass_instance_count(handle2);
    check_no_trap("hemo_grass_instance_count(handle2)");
    if (ex_grass_count == 0u || ex_grass_count > 2300u) {
        fprintf(stderr, "smoke_host FAIL: unexpected ex_grass_count=%u\n", ex_grass_count);
        exit(1);
    }
    float *ex_grass = (float *)xmalloc((size_t)ex_grass_count * 8u, sizeof(float));
    if (hemo_copy_grass_instances(handle2, ex_grass, (size_t)ex_grass_count * 8u) != ex_grass_count) {
        fail_msg("ex grass copy count mismatch");
    }
    check_no_trap("hemo_copy_grass_instances(handle2)");
    check_all_finite("ex_grass_instances", ex_grass, (size_t)ex_grass_count * 8u);
    free(ex_grass);

    uint32_t ex_stats[12];
    if (hemo_copy_stats(handle2, ex_stats, 12u) != 12u) {
        fail_msg("ex stats copy count mismatch");
    }
    check_no_trap("hemo_copy_stats(handle2)");
    if (ex_stats[4] == 0u || ex_stats[4] > 2300u) {
        fprintf(stderr, "smoke_host FAIL: unexpected ex grass_total=%u\n", ex_stats[4]);
        exit(1);
    }

    int32_t trap_code = blood_last_trap_code();
    hemo_destroy(handle2);
    check_no_trap("hemo_destroy(handle2)");

    free(anchor_colors);
    free(anchors);
    free(draw_commands);
    free(point_lights);
    free(grass_instances);
    free(mesh_instances);
    free(indices);
    free(vertices);

    blood_thread_leave();

    printf("hemoglobin-3d c-host ok: vertices=%u indices=%u grass_vis=%u wildflowers=%u draws=%u tris=%u lights=%u ex_grass=%u trap=%d\n",
           vertex_count, index_count, grass_visible, flower_visible,
           draw_calls, triangles, stat_lights, ex_stats[4], trap_code);
    return 0;
}
