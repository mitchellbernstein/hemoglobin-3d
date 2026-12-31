// Hemoglobin-3D WebGPU / WebGL2 Runtime & Blood WASM Bridge
// Loads ./hemoglobin.wasm (zero imports) and renders every frame strictly from Blood buffers.

const FLOAT_STRIDE_VERTEX = 12; // 48B
const FLOAT_STRIDE_MESH_INST = 28; // 112B
const FLOAT_STRIDE_GRASS_INST = 8; // 32B
const FLOAT_STRIDE_POINT_LIGHT = 8; // 32B
const U32_STRIDE_DRAW_CMD = 8; // 32B
const FLOAT_STRIDE_ANCHOR = 8; // 32B
const U32_STRIDE_STATS = 12; // 48B
const FLOAT_STRIDE_UNIFORMS = 72; // 288B
const BEND_GRID_DIM = 64;
const BEND_GRID_CELLS = 4096;

const PIPE_SKY = 0;
const PIPE_TERRAIN = 1;
const PIPE_GRASS_INSTANCED = 2;
const PIPE_CHARACTER_OPAQUE = 3;
const PIPE_DISTANT_HILLS = 5;

const MAX_POINT_LIGHTS_GL = 16;

function unpackRgba8(packed) {
    const u = packed >>> 0;
    const r = (u >>> 24) & 0xff;
    const g = (u >>> 16) & 0xff;
    const b = (u >>> 8) & 0xff;
    const a = (u & 0xff) / 255;
    const hex = '#' + [r, g, b].map((v) => v.toString(16).padStart(2, '0')).join('');
    return { r, g, b, a, hex, css: `rgb(${r}, ${g}, ${b})` };
}

async function estimateGzipBytes(rawBytes) {
    if (typeof CompressionStream === 'function') {
        try {
            const cs = new CompressionStream('gzip');
            const writer = cs.writable.getWriter();
            writer.write(rawBytes);
            writer.close();
            const compressed = await new Response(cs.readable).arrayBuffer();
            return compressed.byteLength;
        } catch {
            // Fall through to approximation
        }
    }
    return 76118; // Verified gzipped size of web/hemoglobin.wasm
}

/**
 * Wrapper around the zero-import Blood WebAssembly module.
 * Re-creates TypedArray views after every call that might grow linear memory.
 */
class HemoglobinWasm {
    constructor(instance, rawBytes, gzipBytes) {
        this.instance = instance;
        this.ex = instance.exports;
        this.rawBytes = rawBytes;
        this.gzipBytes = gzipBytes;
        this.handle = 0n;
        this.scratch = new Map();
        this.frameUniforms = new Float32Array(FLOAT_STRIDE_UNIFORMS);
        this.statsBuf = new Uint32Array(U32_STRIDE_STATS);
        this.anchorFloats = new Float32Array(0);
        this.anchorColors = new Uint32Array(0);
        this.drawCmds = new Uint32Array(0);
        this.meshInstances = new Float32Array(0);
        this.grassInstances = new Float32Array(0);
        this.pointLights = new Float32Array(0);
        this.bendTexels = new Uint32Array(BEND_GRID_CELLS);
        this.bendBytes = new Uint8Array(this.bendTexels.buffer);
        this.lastStepMs = 0;

        if (typeof this.ex.__wasm_call_ctors === 'function') {
            this.ex.__wasm_call_ctors();
        }
    }

    static async load(url = './hemoglobin.wasm') {
        let rawBytes = null;
        let instance = null;
        try {
            const resp = await fetch(url);
            if (!resp.ok) {
                throw new Error(`Failed to fetch ${url} (HTTP ${resp.status})`);
            }
            if (typeof WebAssembly.instantiateStreaming === 'function') {
                const clone = resp.clone();
                try {
                    const result = await WebAssembly.instantiateStreaming(resp, {});
                    instance = result.instance;
                    rawBytes = new Uint8Array(await clone.arrayBuffer());
                } catch {
                    // Fallback when server omits application/wasm MIME type
                    rawBytes = new Uint8Array(await clone.arrayBuffer());
                    const result = await WebAssembly.instantiate(rawBytes, {});
                    instance = result.instance;
                }
            } else {
                rawBytes = new Uint8Array(await resp.arrayBuffer());
                const result = await WebAssembly.instantiate(rawBytes, {});
                instance = result.instance;
            }
        } catch (err) {
            throw new Error(`Unable to load Hemoglobin-3D WASM module (${err.message})`);
        }
        const gzipBytes = await estimateGzipBytes(rawBytes);
        return new HemoglobinWasm(instance, rawBytes.byteLength, gzipBytes);
    }

    ensureScratch(key, bytes) {
        const needed = Math.max(bytes, 16);
        const entry = this.scratch.get(key);
        if (entry && entry.bytes >= needed) {
            return entry.ptr;
        }
        if (entry) {
            this.ex.blood_free(entry.ptr, entry.bytes);
        }
        const allocBytes = Math.ceil(needed * 1.25 / 16) * 16;
        const ptr = this.ex.blood_alloc(allocBytes, 16);
        if (!ptr) {
            throw new Error(`blood_alloc(${allocBytes}) returned null for ${key}`);
        }
        this.scratch.set(key, { ptr, bytes: allocBytes });
        return ptr;
    }

    create(width, height, seed = 42n) {
        if (this.handle !== 0n) {
            this.ex.hemo_destroy(this.handle);
        }
        this.handle = this.ex.hemo_create(width >>> 0, height >>> 0, BigInt(seed));
        if (this.handle === 0n) {
            throw new Error('hemo_create returned a null handle');
        }
    }

    createEx(width, height, seed, grassCount, flowerCount) {
        if (this.handle !== 0n) {
            this.ex.hemo_destroy(this.handle);
        }
        this.handle = this.ex.hemo_create_ex(
            width >>> 0,
            height >>> 0,
            BigInt(seed),
            grassCount >>> 0,
            flowerCount >>> 0,
        );
        if (this.handle === 0n) {
            throw new Error('hemo_create_ex returned a null handle');
        }
    }

    resize(width, height) {
        if (this.handle === 0n) return;
        this.ex.hemo_resize(this.handle, Math.max(1, width >>> 0), Math.max(1, height >>> 0));
    }

    step(dt) {
        if (this.handle === 0n) return;
        const t0 = performance.now();
        this.ex.hemo_step(this.handle, dt);
        this.lastStepMs = performance.now() - t0;
    }

    setPointer(nx, ny, down = 0) {
        if (this.handle === 0n) return;
        this.ex.hemo_set_pointer(this.handle, nx, ny, down ? 1 : 0);
    }

    orbitCamera(dx, dy, zoom) {
        if (this.handle === 0n) return;
        this.ex.hemo_orbit_camera(this.handle, dx, dy, zoom);
    }

    setOnboardingStep(step) {
        if (this.handle === 0n) return;
        this.ex.hemo_set_onboarding_step(this.handle, step >>> 0);
    }

    triggerTalk(characterIdx) {
        if (this.handle === 0n) return;
        this.ex.hemo_trigger_talk(this.handle, characterIdx >>> 0);
    }

    randomizeAvatars(seed) {
        if (this.handle === 0n) return;
        this.ex.hemo_randomize_avatars(this.handle, BigInt(seed));
    }

    setAvatar(idx, archetype, paletteIdx) {
        if (this.handle === 0n) return;
        this.ex.hemo_set_avatar(this.handle, idx >>> 0, archetype >>> 0, paletteIdx >>> 0);
    }

    spawnFromCloud() {
        if (this.handle === 0n) return 0;
        return this.ex.hemo_spawn_from_cloud(this.handle) >>> 0;
    }

    cloudDragBegin(nx, ny) {
        if (this.handle === 0n) return false;
        return (this.ex.hemo_cloud_drag_begin(this.handle, nx, ny) >>> 0) !== 0;
    }

    cloudDragMove(nx, ny) {
        if (this.handle === 0n) return;
        this.ex.hemo_cloud_drag_move(this.handle, nx, ny);
    }

    cloudDragEnd() {
        if (this.handle === 0n) return 0;
        return this.ex.hemo_cloud_drag_end(this.handle) >>> 0;
    }

    get avatarCount() {
        if (this.handle === 0n) return 0;
        return this.ex.hemo_avatar_count(this.handle) >>> 0;
    }

    readGeometry() {
        const vCount = this.ex.hemo_vertex_count(this.handle);
        const iCount = this.ex.hemo_index_count(this.handle);
        const vFloats = vCount * FLOAT_STRIDE_VERTEX;
        const vBytes = vFloats * 4;
        const iBytes = iCount * 4;

        const vPtr = this.ensureScratch('vertices_init', vBytes);
        this.ex.hemo_copy_vertices(this.handle, vPtr, vFloats);
        const vertices = new Float32Array(this.ex.memory.buffer, vPtr, vFloats).slice();

        const iPtr = this.ensureScratch('indices_init', iBytes);
        this.ex.hemo_copy_indices(this.handle, iPtr, iCount);
        const indices = new Uint32Array(this.ex.memory.buffer, iPtr, iCount).slice();

        this.ex.blood_free(vPtr, this.scratch.get('vertices_init').bytes);
        this.scratch.delete('vertices_init');
        this.ex.blood_free(iPtr, this.scratch.get('indices_init').bytes);
        this.scratch.delete('indices_init');

        return { vertices, indices, vertexCount: vCount, indexCount: iCount };
    }

    readFrame() {
        const h = this.handle;

        // 1. FrameUniforms (64 floats = 256B)
        const uPtr = this.ensureScratch('uniforms', FLOAT_STRIDE_UNIFORMS * 4);
        this.ex.hemo_copy_frame_uniforms(h, uPtr, FLOAT_STRIDE_UNIFORMS);
        this.frameUniforms.set(new Float32Array(this.ex.memory.buffer, uPtr, FLOAT_STRIDE_UNIFORMS));

        // 2. Mesh instances (28 floats = 112B each)
        const mCount = this.ex.hemo_mesh_instance_count(h);
        const mFloats = mCount * FLOAT_STRIDE_MESH_INST;
        if (mCount > 0) {
            const mPtr = this.ensureScratch('mesh_inst', mFloats * 4);
            this.ex.hemo_copy_mesh_instances(h, mPtr, mFloats);
            if (this.meshInstances.length < mFloats) {
                this.meshInstances = new Float32Array(Math.ceil(mFloats * 1.25));
            }
            this.meshInstances.set(new Float32Array(this.ex.memory.buffer, mPtr, mFloats));
        }

        // 3. Grass & wildflower instances (8 floats = 32B each)
        const gCount = this.ex.hemo_grass_instance_count(h);
        const gFloats = gCount * FLOAT_STRIDE_GRASS_INST;
        if (gCount > 0) {
            const gPtr = this.ensureScratch('grass_inst', gFloats * 4);
            this.ex.hemo_copy_grass_instances(h, gPtr, gFloats);
            if (this.grassInstances.length < gFloats) {
                this.grassInstances = new Float32Array(Math.ceil(gFloats * 1.25));
            }
            this.grassInstances.set(new Float32Array(this.ex.memory.buffer, gPtr, gFloats));
        }

        // 4. Point lights (8 floats = 32B each)
        const lCount = this.ex.hemo_point_light_count(h);
        const lFloats = lCount * FLOAT_STRIDE_POINT_LIGHT;
        if (lCount > 0) {
            const lPtr = this.ensureScratch('lights', lFloats * 4);
            this.ex.hemo_copy_point_lights(h, lPtr, lFloats);
            if (this.pointLights.length < lFloats) {
                this.pointLights = new Float32Array(Math.max(lFloats, MAX_POINT_LIGHTS_GL * 8));
            }
            this.pointLights.set(new Float32Array(this.ex.memory.buffer, lPtr, lFloats));
        }

        // 5. Draw commands (8 u32 = 32B each)
        const dCount = this.ex.hemo_draw_command_count(h);
        const dWords = dCount * U32_STRIDE_DRAW_CMD;
        if (dCount > 0) {
            const dPtr = this.ensureScratch('draws', dWords * 4);
            this.ex.hemo_copy_draw_commands(h, dPtr, dWords);
            if (this.drawCmds.length < dWords) {
                this.drawCmds = new Uint32Array(Math.ceil(dWords * 1.5));
            }
            this.drawCmds.set(new Uint32Array(this.ex.memory.buffer, dPtr, dWords));
        }

        // 6. Screen anchors + packed RGBA colors
        const aCount = this.ex.hemo_anchor_count(h);
        const aFloats = aCount * FLOAT_STRIDE_ANCHOR;
        if (aCount > 0) {
            const aPtr = this.ensureScratch('anchors', aFloats * 4);
            const cPtr = this.ensureScratch('anchor_colors', aCount * 4);
            this.ex.hemo_copy_anchors(h, aPtr, aFloats);
            this.ex.hemo_copy_anchor_colors(h, cPtr, aCount);
            if (this.anchorFloats.length < aFloats) {
                this.anchorFloats = new Float32Array(aFloats);
            }
            if (this.anchorColors.length < aCount) {
                this.anchorColors = new Uint32Array(aCount);
            }
            this.anchorFloats.set(new Float32Array(this.ex.memory.buffer, aPtr, aFloats));
            this.anchorColors.set(new Uint32Array(this.ex.memory.buffer, cPtr, aCount));
        }

        // 7. Stats (12 u32 = 48B)
        const sPtr = this.ensureScratch('stats', U32_STRIDE_STATS * 4);
        this.ex.hemo_copy_stats(h, sPtr, U32_STRIDE_STATS);
        this.statsBuf.set(new Uint32Array(this.ex.memory.buffer, sPtr, U32_STRIDE_STATS));

        // 8. Persistent 64x64 malleable grass bend field (4096 RGBA8 u32 texels)
        const bPtr = this.ensureScratch('bend', BEND_GRID_CELLS * 4);
        this.ex.hemo_copy_bend_field(h, bPtr, BEND_GRID_CELLS);
        this.bendTexels.set(new Uint32Array(this.ex.memory.buffer, bPtr, BEND_GRID_CELLS));

        const anchors = [];
        for (let i = 0; i < aCount; i++) {
            const off = i * 8;
            const col = unpackRgba8(this.anchorColors[i]);
            anchors.push({
                entityId: Math.round(this.anchorFloats[off]),
                visible: this.anchorFloats[off + 1] > 0.5,
                screenX: this.anchorFloats[off + 2],
                screenY: this.anchorFloats[off + 3],
                ndcDepth: this.anchorFloats[off + 4],
                talkingWeight: this.anchorFloats[off + 5],
                rgba: this.anchorColors[i] >>> 0,
                colorHex: col.hex,
                colorCss: col.css,
                archetype: Math.round(this.anchorFloats[off + 7]),
            });
        }

        const drawCommands = [];
        for (let i = 0; i < dCount; i++) {
            const off = i * 8;
            drawCommands.push({
                meshId: this.drawCmds[off],
                pipelineKind: this.drawCmds[off + 1],
                firstIndex: this.drawCmds[off + 2],
                indexCount: this.drawCmds[off + 3],
                firstInstance: this.drawCmds[off + 4],
                instanceCount: this.drawCmds[off + 5],
                baseVertex: this.drawCmds[off + 6] | 0,
                sortKey: this.drawCmds[off + 7],
            });
        }

        const s = this.statsBuf;
        const stepTimeMs = s[10] > 0 ? s[10] / 1e6 : this.lastStepMs;
        const stats = {
            frameIndex: s[0],
            totalEntities: s[1],
            visibleEntities: s[2],
            culledEntities: s[3],
            grassTotal: s[4],
            grassVisible: s[5],
            flowerVisible: s[6],
            drawCalls: s[7],
            triangleCount: s[8],
            lightCount: s[9],
            stepTimeNs: s[10],
            stepMs: stepTimeMs,
        };

        return {
            uniforms: this.frameUniforms,
            meshInstances: this.meshInstances,
            meshInstanceCount: mCount,
            grassInstances: this.grassInstances,
            grassInstanceCount: gCount,
            pointLights: this.pointLights,
            pointLightCount: lCount,
            bendBytes: this.bendBytes,
            drawCommands,
            anchors,
            stats,
        };
    }

    destroy() {
        for (const [, entry] of this.scratch) {
            this.ex.blood_free(entry.ptr, entry.bytes);
        }
        this.scratch.clear();
        if (this.handle !== 0n) {
            this.ex.hemo_destroy(this.handle);
            this.handle = 0n;
        }
    }
}

// ============================================================================
// Primary Renderer: WebGPU
// ============================================================================

function isMobileViewport() {
    if (typeof window === 'undefined') return false;
    const w = window.innerWidth || 1280;
    const h = window.innerHeight || 720;
    const coarse = typeof window.matchMedia === 'function' && window.matchMedia('(pointer: coarse)').matches;
    return w <= 720 || (coarse && Math.min(w, h) <= 900);
}

const CLOUD_CELL_N = 48;
const CLOUD_BAKE_W = 96;
const CLOUD_BAKE_H = 48;
const CLOUD_BAKE_D = 64;
const CLOUD_ORIGIN = [0.0, 26.0, -98.0];
const CLOUD_SPAN = [196.0, 38.0, 66.0];
const CLOUD_SUN_RAW = [0.46, 0.36, -0.81];
const CLOUD_SUN_LEN = Math.hypot(CLOUD_SUN_RAW[0], CLOUD_SUN_RAW[1], CLOUD_SUN_RAW[2]);
const CLOUD_SUN_DIR = [CLOUD_SUN_RAW[0] / CLOUD_SUN_LEN, CLOUD_SUN_RAW[1] / CLOUD_SUN_LEN, CLOUD_SUN_RAW[2] / CLOUD_SUN_LEN];

let cachedCloudVolumes = null;

function smoothstepJS(e0, e1, x) {
    const t = Math.max(0, Math.min(1, (x - e0) / (e1 - e0)));
    return t * t * (3 - 2 * t);
}

function smaxJS(a, b, k) {
    const h = Math.max(k - Math.abs(a - b), 0) / k;
    return Math.max(a, b) + h * h * k * 0.25;
}

function buildCloudVolumes(sunDir = CLOUD_SUN_DIR) {
    let seed = 773134 >>> 0;
    const rand = () => {
        seed = (Math.imul(1664525, seed) + 1013904223) >>> 0;
        return seed / 4294967296;
    };
    const lerp = (a, b, t) => a + (b - a) * t;
    const smooth = (t) => t * t * (3 - 2 * t);

    const makeValueLattice = (n) => {
        const a = new Float32Array(n * n * n);
        for (let i = 0; i < a.length; i++) a[i] = rand();
        const mask = n - 1;
        return (x, y, z) => {
            const sx = x * n, sy = y * n, sz = z * n;
            const ix = Math.floor(sx), iy = Math.floor(sy), iz = Math.floor(sz);
            const u = smooth(sx - ix), v = smooth(sy - iy), w = smooth(sz - iz);
            const x0 = ix & mask, x1 = (ix + 1) & mask;
            const y0 = (iy & mask) * n, y1 = ((iy + 1) & mask) * n;
            const z0 = (iz & mask) * n * n, z1 = ((iz + 1) & mask) * n * n;
            const c000 = a[x0 + y0 + z0], c100 = a[x1 + y0 + z0];
            const c010 = a[x0 + y1 + z0], c110 = a[x1 + y1 + z0];
            const c001 = a[x0 + y0 + z1], c101 = a[x1 + y0 + z1];
            const c011 = a[x0 + y1 + z1], c111 = a[x1 + y1 + z1];
            const ab0 = lerp(c000, c100, u), cd0 = lerp(c010, c110, u);
            const ab1 = lerp(c001, c101, u), cd1 = lerp(c011, c111, u);
            return lerp(lerp(ab0, cd0, v), lerp(ab1, cd1, v), w);
        };
    };

    const makeWorleyLattice = (n) => {
        const a = new Float32Array(n * n * n * 3);
        for (let i = 0; i < a.length; i++) a[i] = rand();
        const mask = n - 1;
        return (x, y, z) => {
            const sx = x * n, sy = y * n, sz = z * n;
            const ix = Math.floor(sx), iy = Math.floor(sy), iz = Math.floor(sz);
            let minD2 = 9.0;
            for (let dz = -1; dz <= 1; dz++) {
                const cz = ((iz + dz) & mask) * n * n;
                const pz = iz + dz - sz;
                for (let dy = -1; dy <= 1; dy++) {
                    const cy = ((iy + dy) & mask) * n;
                    const py = iy + dy - sy;
                    for (let dx = -1; dx <= 1; dx++) {
                        const cx = (ix + dx) & mask;
                        const q = (cx + cy + cz) * 3;
                        const rx = ix + dx + a[q] - sx;
                        const ry = py + a[q + 1];
                        const rz = pz + a[q + 2];
                        const d2 = rx * rx + ry * ry + rz * rz;
                        if (d2 < minD2) minD2 = d2;
                    }
                }
            }
            return Math.max(0, 1 - Math.sqrt(minD2));
        };
    };

    const f4 = makeValueLattice(4), f8 = makeValueLattice(8), f16 = makeValueLattice(16), f32 = makeValueLattice(32);
    const w4 = makeWorleyLattice(4), w8 = makeWorleyLattice(8), w16 = makeWorleyLattice(16);

    const N = CLOUD_CELL_N;
    const cellsData = new Uint8Array(N * N * N * 4);
    const cellsF = new Float32Array(N * N * N * 4);
    let idx = 0;
    for (let z = 0; z < N; z++) {
        const nz = (z + 0.5) / N;
        for (let y = 0; y < N; y++) {
            const ny = (y + 0.5) / N;
            for (let x = 0; x < N; x++) {
                const nx = (x + 0.5) / N;
                const r = 0.55 * f4(nx, ny, nz) + 0.25 * f8(nx, ny, nz) + 0.13 * f16(nx, ny, nz) + 0.07 * f32(nx, ny, nz);
                const g = w4(nx, ny, nz);
                const b = w8(nx, ny, nz);
                const a = w16(nx, ny, nz);
                cellsF[idx] = r; cellsData[idx++] = Math.min(255, Math.max(0, Math.round(r * 255)));
                cellsF[idx] = g; cellsData[idx++] = Math.min(255, Math.max(0, Math.round(g * 255)));
                cellsF[idx] = b; cellsData[idx++] = Math.min(255, Math.max(0, Math.round(b * 255)));
                cellsF[idx] = a; cellsData[idx++] = Math.min(255, Math.max(0, Math.round(a * 255)));
            }
        }
    }

    const wrapN = (i) => {
        let m = i % N;
        return m < 0 ? m + N : m;
    };
    const sampleCells = (x, y, z, out) => {
        const sx = x * N - 0.5, sy = y * N - 0.5, sz = z * N - 0.5;
        const ix = Math.floor(sx), iy = Math.floor(sy), iz = Math.floor(sz);
        const fx = sx - ix, fy = sy - iy, fz = sz - iz;
        const x0 = wrapN(ix), x1 = wrapN(ix + 1);
        const y0 = wrapN(iy) * N, y1 = wrapN(iy + 1) * N;
        const z0 = wrapN(iz) * N * N, z1 = wrapN(iz + 1) * N * N;
        const i000 = (x0 + y0 + z0) * 4, i100 = (x1 + y0 + z0) * 4;
        const i010 = (x0 + y1 + z0) * 4, i110 = (x1 + y1 + z0) * 4;
        const i001 = (x0 + y0 + z1) * 4, i101 = (x1 + y0 + z1) * 4;
        const i011 = (x0 + y1 + z1) * 4, i111 = (x1 + y1 + z1) * 4;
        for (let c = 0; c < 4; c++) {
            const c00 = cellsF[i000 + c] + (cellsF[i100 + c] - cellsF[i000 + c]) * fx;
            const c10 = cellsF[i010 + c] + (cellsF[i110 + c] - cellsF[i010 + c]) * fx;
            const c01 = cellsF[i001 + c] + (cellsF[i101 + c] - cellsF[i001 + c]) * fx;
            const c11 = cellsF[i011 + c] + (cellsF[i111 + c] - cellsF[i011 + c]) * fx;
            const c0 = c00 + (c10 - c00) * fy;
            const c1 = c01 + (c11 - c01) * fy;
            out[c] = c0 + (c1 - c0) * fz;
        }
    };

    // High volumetric cumulus bank lobes [cx, cy, cz, rx, ry, rz] crowning the 3-range alpine horizon.
    const lobes = [
        [  0.0, 21.5, -96.0, 18.0,  9.8, 14.0],
        [  8.5, 27.8, -98.5, 11.8,  9.2, 11.2],
        [-12.5, 24.4, -97.0, 13.0,  8.8, 11.4],
        [ 21.0, 22.8, -95.0, 15.2,  9.0, 12.2],
        [-27.5, 20.6, -93.8, 14.2,  8.0, 11.0],
        [ 38.0, 19.8, -93.0, 13.5,  7.4, 10.6],
        [ -6.2, 28.4, -95.8,  9.4,  7.2,  9.0],
        [ 17.5, 27.6, -97.4,  8.8,  6.6,  8.6],
        [-64.0, 23.0, -101.0, 19.2, 10.8, 14.0],
        [-49.5, 19.6, -96.5, 13.6,  7.6, 10.8],
        [ 66.5, 23.8, -100.0, 19.8, 11.2, 14.4],
        [ 52.0, 20.2, -96.0, 14.0,  7.8, 10.8],
        [-42.0, 33.4, -107.0, 11.8,  6.2,  8.4],
        [ 44.5, 34.0, -108.0, 12.0,  6.4,  8.6],
    ];

    const macroField = (px, py, pz) => {
        let d = -2.0;
        for (let i = 0; i < lobes.length; i++) {
            const L = lobes[i];
            const dx = (px - L[0]) / L[3];
            const dy = (py - L[1]) / L[4];
            const dz = (pz - L[2]) / L[5];
            const v = (1.0 - Math.sqrt(dx * dx + dy * dy + dz * dz)) * 1.15;
            d = smaxJS(d, v, 0.20);
        }
        return d;
    };

    const W = CLOUD_BAKE_W, H = CLOUD_BAKE_H, D = CLOUD_BAKE_D;
    const totalVox = W * H * D;
    const fieldD = new Float32Array(totalVox);
    const fieldCov = new Float32Array(totalVox);
    const ox = CLOUD_ORIGIN[0], oy = CLOUD_ORIGIN[1], oz = CLOUD_ORIGIN[2];
    const sx = CLOUD_SPAN[0], sy = CLOUD_SPAN[1], sz = CLOUD_SPAN[2];
    const m = [0, 0, 0, 0], ca = [0, 0, 0, 0], cb = [0, 0, 0, 0];

    let vi = 0;
    for (let z = 0; z < D; z++) {
        const vz = (z + 0.5) / D;
        const pz = (vz - 0.5) * sz + oz;
        const wzEdge = Math.abs(vz - 0.5);
        for (let y = 0; y < H; y++) {
            const vy = (y + 0.5) / H;
            const py = (vy - 0.5) * sy + oy;
            const wyEdge = Math.abs(vy - 0.5);
            for (let x = 0; x < W; x++) {
                const vx = (x + 0.5) / W;
                const px = (vx - 0.5) * sx + ox;
                const wxEdge = Math.abs(vx - 0.5);

                const baseD = macroField(px, py, pz);
                if (baseD < -0.58) {
                    fieldD[vi] = -0.5;
                    fieldCov[vi] = 0.0;
                    vi++;
                    continue;
                }

                sampleCells(px * 0.014, py * 0.014, pz * 0.014, m);
                const qx = px + (m[2] - 0.5) * 7.8;
                const qy = py + (m[1] - 0.5) * 5.6;
                const qz = pz + (m[3] - 0.5) * 7.8;
                sampleCells(qx * 0.030, qy * 0.030, qz * 0.030, ca);
                sampleCells(qx * 0.074 + (ca[2] - 0.5) * 0.07, qy * 0.074 + (ca[0] - 0.5) * 0.07, qz * 0.074 + (ca[1] - 0.5) * 0.07, cb);

                const cA = 0.64 * ca[1] + 0.265 * ca[2] + 0.095 * ca[3] - 0.485;
                const cB = 0.64 * cb[1] + 0.265 * cb[2] + 0.095 * cb[3] - 0.485;
                let d = macroField(qx, qy, qz) + 0.52 * (m[0] - 0.5) + 0.62 * cA + 0.40 * cB - 0.03;

                const dx1 = (px + 4.4) / 7.0, dy1 = (py - 25.0) / 5.4, dz1 = (pz + 85.0) / 6.6;
                const scoop1 = 0.24 * Math.exp(-(dx1 * dx1 + dy1 * dy1 + dz1 * dz1));
                const dx2 = (px - 12.2) / 7.6, dy2 = (py - 23.0) / 5.8, dz2 = (pz + 86.5) / 7.2;
                const scoop2 = 0.20 * Math.exp(-(dx2 * dx2 + dy2 * dy2 + dz2 * dz2));
                d -= scoop1 + scoop2;

                const baseCut = (py - 14.2) * 0.16 + 0.12 * (m[1] - 0.5);
                d = Math.min(d, baseCut);

                const wall = Math.max(wxEdge, Math.max(wyEdge, wzEdge));
                const edgeFade = smoothstepJS(0.44, 0.495, wall);
                d = d + (-0.5 - d) * edgeFade;

                fieldD[vi] = d;
                fieldCov[vi] = smoothstepJS(-0.018, 0.18, d);
                vi++;
            }
        }
    }

    // Pass 2: Bake 12-step sun optical depth cone, 4-tap widening upward sky AO, and neighbor outgoing mass.
    const covAt = (u, v, w) => {
        if (u < 0 || u >= 1 || v < 0 || v >= 1 || w < 0 || w >= 1) return 0;
        const ix = Math.min(W - 1, Math.floor(u * W));
        const iy = Math.min(H - 1, Math.floor(v * H));
        const iz = Math.min(D - 1, Math.floor(w * D));
        return fieldCov[ix + (iy + iz * H) * W];
    };

    const mip0 = new Uint8Array(totalVox * 4);
    const sdx = sunDir[0] / sx, sdy = sunDir[1] / sy, sdz = sunDir[2] / sz;
    const ext = 24.0;
    vi = 0;
    for (let z = 0; z < D; z++) {
        const uz = (z + 0.5) / D;
        for (let y = 0; y < H; y++) {
            const uy = (y + 0.5) / H;
            for (let x = 0; x < W; x++) {
                const ux = (x + 0.5) / W;
                const dVal = fieldD[vi];
                const cov = fieldCov[vi];

                let tau = 0.0;
                let step = 0.024;
                let cu = ux, cv = uy, cw = uz;
                for (let k = 0; k < 12; k++) {
                    const sd = covAt(cu + sdx * step * 0.5, cv + sdy * step * 0.5, cw + sdz * step * 0.5);
                    tau += step * sd * ext;
                    if (tau > 65.0) break;
                    cu += sdx * step;
                    cv += sdy * step;
                    cw += sdz * step;
                    step *= 1.28;
                }
                const lightCache = 1.0 / (1.0 + 0.24 * tau);

                const cover = 0.31 * covAt(ux, uy + 0.06, uz)
                    + 0.30 * covAt(ux, uy + 0.15, uz)
                    + 0.23 * covAt(ux, uy + 0.30, uz)
                    + 0.16 * covAt(ux, uy + 0.52, uz);
                const openSky = Math.exp(-3.6 * cover);
                const outgoing = cov * (0.67 * Math.exp(-0.21 * tau) + 0.33 * Math.exp(-0.047 * tau));

                const bi = vi * 4;
                mip0[bi]     = Math.min(255, Math.max(0, Math.round((dVal + 0.5) * 255)));
                mip0[bi + 1] = Math.min(255, Math.max(0, Math.round(lightCache * 255)));
                mip0[bi + 2] = Math.min(255, Math.max(0, Math.round(openSky * 255)));
                mip0[bi + 3] = Math.min(255, Math.max(0, Math.round(outgoing * 255)));
                vi++;
            }
        }
    }

    // Pass 3: Build 3D 2x2x2 box-averaged mip chain (4 levels total)
    const bakeMips = [{ data: mip0, w: W, h: H, d: D }];
    for (let lv = 1; lv < 4; lv++) {
        const prev = bakeMips[lv - 1];
        const nw = Math.max(1, prev.w >> 1);
        const nh = Math.max(1, prev.h >> 1);
        const nd = Math.max(1, prev.d >> 1);
        const dst = new Uint8Array(nw * nh * nd * 4);
        const pd = prev.data;
        const pw = prev.w, ph = prev.h;
        for (let z = 0; z < nd; z++) {
            const pz = z * 2;
            for (let y = 0; y < nh; y++) {
                const py = y * 2;
                for (let x = 0; x < nw; x++) {
                    const px = x * 2;
                    let r = 0, g = 0, b = 0, a = 0;
                    for (let dz = 0; dz < 2; dz++) {
                        for (let dy = 0; dy < 2; dy++) {
                            for (let dx = 0; dx < 2; dx++) {
                                const si = ((px + dx) + ((py + dy) + (pz + dz) * ph) * pw) * 4;
                                r += pd[si]; g += pd[si + 1]; b += pd[si + 2]; a += pd[si + 3];
                            }
                        }
                    }
                    const di = (x + (y + z * nh) * nw) * 4;
                    dst[di]     = r >> 3;
                    dst[di + 1] = g >> 3;
                    dst[di + 2] = b >> 3;
                    dst[di + 3] = a >> 3;
                }
            }
        }
        bakeMips.push({ data: dst, w: nw, h: nh, d: nd });
    }

    return { cells: { data: cellsData, size: N }, bakeMips };
}

function getCloudVolumes() {
    if (!cachedCloudVolumes) {
        cachedCloudVolumes = buildCloudVolumes(CLOUD_SUN_DIR);
    }
    return cachedCloudVolumes;
}

const HALTON_2_3 = [
    [0.5 - 0.5, 0.3333333 - 0.5],
    [0.25 - 0.5, 0.6666667 - 0.5],
    [0.75 - 0.5, 0.1111111 - 0.5],
    [0.125 - 0.5, 0.4444444 - 0.5],
    [0.625 - 0.5, 0.7777778 - 0.5],
    [0.375 - 0.5, 0.2222222 - 0.5],
    [0.875 - 0.5, 0.5555556 - 0.5],
    [0.0625 - 0.5, 0.8888889 - 0.5],
];

function mat4InvertCol(m, out) {
    const a00 = m[0], a01 = m[1], a02 = m[2], a03 = m[3];
    const a10 = m[4], a11 = m[5], a12 = m[6], a13 = m[7];
    const a20 = m[8], a21 = m[9], a22 = m[10], a23 = m[11];
    const a30 = m[12], a31 = m[13], a32 = m[14], a33 = m[15];
    const b00 = a00 * a11 - a01 * a10;
    const b01 = a00 * a12 - a02 * a10;
    const b02 = a00 * a13 - a03 * a10;
    const b03 = a01 * a12 - a02 * a11;
    const b04 = a01 * a13 - a03 * a11;
    const b05 = a02 * a13 - a03 * a12;
    const b06 = a20 * a31 - a21 * a30;
    const b07 = a20 * a32 - a22 * a30;
    const b08 = a20 * a33 - a23 * a30;
    const b09 = a21 * a32 - a22 * a31;
    const b10 = a21 * a33 - a23 * a31;
    const b11 = a22 * a33 - a23 * a32;
    let det = b00 * b11 - b01 * b10 + b02 * b09 + b03 * b08 - b04 * b07 + b05 * b06;
    if (Math.abs(det) < 1e-10) {
        out.set(m);
        return false;
    }
    det = 1.0 / det;
    out[0] = (a11 * b11 - a12 * b10 + a13 * b09) * det;
    out[1] = (a02 * b10 - a01 * b11 - a03 * b09) * det;
    out[2] = (a31 * b05 - a32 * b04 + a33 * b03) * det;
    out[3] = (a22 * b04 - a21 * b05 - a23 * b03) * det;
    out[4] = (a12 * b08 - a10 * b11 - a13 * b07) * det;
    out[5] = (a00 * b11 - a02 * b08 + a03 * b07) * det;
    out[6] = (a32 * b02 - a30 * b05 - a33 * b01) * det;
    out[7] = (a20 * b05 - a22 * b02 + a23 * b01) * det;
    out[8] = (a10 * b10 - a11 * b08 + a13 * b06) * det;
    out[9] = (a01 * b08 - a00 * b10 - a03 * b06) * det;
    out[10] = (a30 * b04 - a31 * b02 + a33 * b00) * det;
    out[11] = (a21 * b02 - a20 * b04 - a23 * b00) * det;
    out[12] = (a11 * b07 - a10 * b09 - a12 * b06) * det;
    out[13] = (a00 * b09 - a01 * b07 + a02 * b06) * det;
    out[14] = (a31 * b01 - a30 * b03 - a32 * b00) * det;
    out[15] = (a20 * b03 - a21 * b01 + a22 * b00) * det;
    return true;
}

function updatePostExtraAndJitter(srcUniforms, w, h, frameIdx, prevVP, resetFlag, outUniformsJ, outPostExtra, flipY) {
    outUniformsJ.set(srcUniforms);
    const j = HALTON_2_3[frameIdx & 7];
    const jx = (j[0] * 2.0) / Math.max(w, 1);
    const jy = (j[1] * 2.0) / Math.max(h, 1);
    for (let c = 0; c < 4; c++) {
        const b = c * 4;
        const cw = srcUniforms[b + 3];
        outUniformsJ[b] = srcUniforms[b] + jx * cw;
        outUniformsJ[b + 1] = srcUniforms[b + 1] + jy * cw;
    }
    const vpJ = outUniformsJ.subarray(0, 16);
    const invVpJ = outUniformsJ.subarray(16, 32);
    mat4InvertCol(vpJ, invVpJ);

    // PostExtra layout: prev_vp (0..15), curr_inv_vp (16..31), jitter_reset (32..35), sun_uv_info (36..39)
    outPostExtra.set(prevVP, 0);
    outPostExtra.set(srcUniforms.subarray(16, 32), 16);
    outPostExtra[32] = jx;
    outPostExtra[33] = jy;
    outPostExtra[34] = frameIdx & 15;
    outPostExtra[35] = resetFlag ? 1.0 : 0.0;

    // Project distant sun point into screen UV for crepuscular sun shafts.
    const camX = srcUniforms[32], camY = srcUniforms[33], camZ = srcUniforms[34];
    const sx = srcUniforms[36], sy = srcUniforms[37], sz = srcUniforms[38];
    const slen = Math.hypot(sx, sy, sz) || 1.0;
    const dx = sx / slen, dy = sy / slen, dz = sz / slen;
    const px = camX + dx * 200.0, py = camY + dy * 200.0, pz = camZ + dz * 200.0;
    const m = srcUniforms;
    const cx = m[0] * px + m[4] * py + m[8] * pz + m[12];
    const cy = m[1] * px + m[5] * py + m[9] * pz + m[13];
    const cw = m[3] * px + m[7] * py + m[11] * pz + m[15];
    const forward = cw > 0.1;
    const ndcX = forward ? cx / cw : 0.5;
    const ndcY = forward ? cy / cw : 0.5;
    const sunU = ndcX * 0.5 + 0.5;
    const sunV = flipY ? (0.5 - ndcY * 0.5) : (ndcY * 0.5 + 0.5);
    const dirFwdX = m[3], dirFwdY = m[7], dirFwdZ = m[11];
    const flen = Math.hypot(dirFwdX, dirFwdY, dirFwdZ) || 1.0;
    const dotSun = (dx * dirFwdX + dy * dirFwdY + dz * dirFwdZ) / flen;
    const facing = forward ? Math.max(0.0, Math.min(1.0, (dotSun - 0.10) / 0.65)) : 0.0;
    outPostExtra[36] = sunU;
    outPostExtra[37] = sunV;
    outPostExtra[38] = facing;
    outPostExtra[39] = 1.0;
    prevVP.set(srcUniforms.subarray(0, 16));
}

/**
 * Pure WebAudio procedural DSP soundscape (zero assets, zero network fetches, CSP-safe).
 * Generates meadow breeze rustle, cursor grass sweep, elastic cloud stretch/pop, and pentatonic chimes.
 */
class MeadowAudioSynth {
    constructor() {
        this.ctx = null;
        this.master = null;
        this.enabled = false;
        this.windLow = null;
        this.windHigh = null;
        this.windGain = null;
        this.brushGain = null;
        this.pullOsc = null;
        this.pullGain = null;
        this.notes = [523.25, 587.33, 659.25, 783.99, 880.0];
        this.noteIdx = 0;
    }

    _ensureInit() {
        if (this.ctx) return true;
        const AC = window.AudioContext || window.webkitAudioContext;
        if (!AC) return false;
        try {
            const ctx = new AC();
            const master = ctx.createGain();
            master.gain.value = 0.0;
            master.connect(ctx.destination);

            // Looping 2s pink-ish noise buffer shared by wind & brush filters.
            const len = Math.floor(ctx.sampleRate * 2.0);
            const buf = ctx.createBuffer(1, len, ctx.sampleRate);
            const data = buf.getChannelData(0);
            let b0 = 0, b1 = 0, b2 = 0;
            for (let i = 0; i < len; i++) {
                const w = Math.random() * 2 - 1;
                b0 = 0.997 * b0 + w * 0.029;
                b1 = 0.985 * b1 + w * 0.032;
                b2 = 0.950 * b2 + w * 0.048;
                data[i] = (b0 + b1 + b2 + w * 0.18) * 0.45;
            }
            const noise = ctx.createBufferSource();
            noise.buffer = buf;
            noise.loop = true;

            const windLow = ctx.createBiquadFilter();
            windLow.type = 'bandpass';
            windLow.frequency.value = 310;
            windLow.Q.value = 0.7;

            const windHigh = ctx.createBiquadFilter();
            windHigh.type = 'bandpass';
            windHigh.frequency.value = 1050;
            windHigh.Q.value = 1.1;

            const windGain = ctx.createGain();
            windGain.gain.value = 0.18;

            const brushFilter = ctx.createBiquadFilter();
            brushFilter.type = 'highpass';
            brushFilter.frequency.value = 1400;
            const brushGain = ctx.createGain();
            brushGain.gain.value = 0.0;

            noise.connect(windLow);
            noise.connect(windHigh);
            noise.connect(brushFilter);
            windLow.connect(windGain);
            windHigh.connect(windGain);
            windGain.connect(master);
            brushFilter.connect(brushGain);
            brushGain.connect(master);
            noise.start();

            const pullOsc = ctx.createOscillator();
            pullOsc.type = 'triangle';
            pullOsc.frequency.value = 140;
            const pullFilt = ctx.createBiquadFilter();
            pullFilt.type = 'lowpass';
            pullFilt.frequency.value = 420;
            const pullGain = ctx.createGain();
            pullGain.gain.value = 0.0;
            pullOsc.connect(pullFilt);
            pullFilt.connect(pullGain);
            pullGain.connect(master);
            pullOsc.start();

            this.ctx = ctx;
            this.master = master;
            this.windLow = windLow;
            this.windHigh = windHigh;
            this.windGain = windGain;
            this.brushGain = brushGain;
            this.pullOsc = pullOsc;
            this.pullGain = pullGain;
            return true;
        } catch {
            return false;
        }
    }

    setEnabled(flag) {
        this.enabled = Boolean(flag);
        if (this.enabled) {
            if (!this._ensureInit()) {
                this.enabled = false;
                return false;
            }
            if (this.ctx.state === 'suspended') {
                this.ctx.resume().catch(() => {});
            }
            const t = this.ctx.currentTime;
            this.master.gain.setTargetAtTime(0.42, t, 0.08);
        } else if (this.ctx && this.master) {
            this.master.gain.setTargetAtTime(0.0, this.ctx.currentTime, 0.06);
        }
        return this.enabled;
    }

    update(windStrength = 1.0, cursorSpeed = 0.0, dragPull = 0.0) {
        if (!this.enabled || !this.ctx) return;
        const t = this.ctx.currentTime;
        const w = Math.max(0.6, Math.min(1.6, windStrength));
        this.windLow.frequency.setTargetAtTime(260 + w * 110, t, 0.12);
        this.windHigh.frequency.setTargetAtTime(920 + w * 240, t, 0.14);
        this.windGain.gain.setTargetAtTime(0.11 + (w - 0.7) * 0.14, t, 0.15);
        this.brushGain.gain.setTargetAtTime(Math.min(0.22, cursorSpeed * 0.09), t, 0.05);
        this.pullOsc.frequency.setTargetAtTime(125 + Math.min(1.0, dragPull) * 185, t, 0.04);
        this.pullGain.gain.setTargetAtTime(dragPull > 0.02 ? 0.08 * Math.min(1.0, dragPull * 1.4) : 0.0, t, 0.04);
    }

    playChime(pitchScale = 1.0) {
        if (!this.enabled || !this.ctx) return;
        const t = this.ctx.currentTime;
        const freq = this.notes[this.noteIdx % this.notes.length] * pitchScale;
        this.noteIdx++;
        const osc = this.ctx.createOscillator();
        const over = this.ctx.createOscillator();
        const env = this.ctx.createGain();
        osc.type = 'sine';
        osc.frequency.setValueAtTime(freq, t);
        over.type = 'triangle';
        over.frequency.setValueAtTime(freq * 2.0, t);
        const overG = this.ctx.createGain();
        overG.gain.value = 0.18;
        env.gain.setValueAtTime(0.0001, t);
        env.gain.linearRampToValueAtTime(0.16, t + 0.012);
        env.gain.exponentialRampToValueAtTime(0.0001, t + 0.55);
        osc.connect(env);
        over.connect(overG);
        overG.connect(env);
        env.connect(this.master);
        osc.start(t);
        over.start(t);
        osc.stop(t + 0.6);
        over.stop(t + 0.6);
    }

    playPop() {
        if (!this.enabled || !this.ctx) return;
        const t = this.ctx.currentTime;
        const osc = this.ctx.createOscillator();
        const env = this.ctx.createGain();
        osc.type = 'sine';
        osc.frequency.setValueAtTime(210, t);
        osc.frequency.exponentialRampToValueAtTime(640, t + 0.09);
        env.gain.setValueAtTime(0.0001, t);
        env.gain.linearRampToValueAtTime(0.18, t + 0.01);
        env.gain.exponentialRampToValueAtTime(0.0001, t + 0.16);
        osc.connect(env);
        env.connect(this.master);
        osc.start(t);
        osc.stop(t + 0.18);
        this.playChime(1.25);
    }

    destroy() {
        if (this.ctx) {
            this.ctx.close().catch(() => {});
            this.ctx = null;
        }
    }
}

async function createWebGPURenderer(canvas, geometry, shaderUrl = './shaders.wgsl') {
    if (!navigator.gpu) {
        return null;
    }

    let adapter = await navigator.gpu.requestAdapter({ powerPreference: 'high-performance' });
    if (!adapter) {
        adapter = await navigator.gpu.requestAdapter();
    }
    if (!adapter) {
        return null;
    }

    const device = await adapter.requestDevice();
    if (!device) {
        return null;
    }

    const swapFormat = navigator.gpu.getPreferredCanvasFormat();

    const shaderResp = await fetch(shaderUrl);
    if (!shaderResp.ok) {
        device.destroy();
        throw new Error(`Failed to fetch ${shaderUrl} (HTTP ${shaderResp.status})`);
    }
    const wgslCode = await shaderResp.text();
    const shaderModule = device.createShaderModule({ label: 'hemo_wgsl', code: wgslCode });

    if (typeof shaderModule.getCompilationInfo === 'function') {
        const info = await shaderModule.getCompilationInfo();
        const errors = info.messages.filter((m) => m.type === 'error');
        if (errors.length > 0) {
            device.destroy();
            const msg = errors.map((e) => `L${e.lineNum}:${e.linePos} ${e.message}`).join('; ');
            throw new Error(`WGSL compile error: ${msg}`);
        }
    }

    const hdrFormat = 'rgba16float';
    const depthFormat = 'depth24plus';

    device.pushErrorScope('validation');

    // Explicit bind group layouts (distinct binding numbers 0..19 in @group(0))
    const shadowBGL = device.createBindGroupLayout({
        label: 'shadow_bgl',
        entries: [
            { binding: 0, visibility: GPUShaderStage.VERTEX, buffer: { type: 'uniform' } },
            { binding: 1, visibility: GPUShaderStage.VERTEX, buffer: { type: 'read-only-storage' } },
        ],
    });

    const sceneBGL = device.createBindGroupLayout({
        label: 'scene_bgl',
        entries: [
            { binding: 0, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, buffer: { type: 'uniform' } },
            { binding: 1, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, buffer: { type: 'read-only-storage' } },
            { binding: 2, visibility: GPUShaderStage.VERTEX, buffer: { type: 'read-only-storage' } },
            { binding: 3, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, buffer: { type: 'read-only-storage' } },
            { binding: 10, visibility: GPUShaderStage.VERTEX, texture: { sampleType: 'float' } },
            { binding: 11, visibility: GPUShaderStage.VERTEX, sampler: { type: 'filtering' } },
            { binding: 12, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float', viewDimension: '3d' } },
            { binding: 13, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float', viewDimension: '3d' } },
            { binding: 14, visibility: GPUShaderStage.FRAGMENT, sampler: { type: 'filtering' } },
            { binding: 15, visibility: GPUShaderStage.FRAGMENT, sampler: { type: 'filtering' } },
            { binding: 16, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, texture: { sampleType: 'depth' } },
            { binding: 17, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, sampler: { type: 'comparison' } },
        ],
    });

    const taaBGL = device.createBindGroupLayout({
        label: 'taa_bgl',
        entries: [
            { binding: 4, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float' } },
            { binding: 5, visibility: GPUShaderStage.FRAGMENT, sampler: { type: 'filtering' } },
            { binding: 8, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'depth' } },
            { binding: 18, visibility: GPUShaderStage.FRAGMENT, buffer: { type: 'uniform' } },
            { binding: 19, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float' } },
        ],
    });

    const extractBGL = device.createBindGroupLayout({
        label: 'extract_bgl',
        entries: [
            { binding: 4, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float' } },
            { binding: 5, visibility: GPUShaderStage.FRAGMENT, sampler: { type: 'filtering' } },
        ],
    });

    const blurBGL = device.createBindGroupLayout({
        label: 'blur_bgl',
        entries: [
            { binding: 4, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float' } },
            { binding: 5, visibility: GPUShaderStage.FRAGMENT, sampler: { type: 'filtering' } },
            { binding: 6, visibility: GPUShaderStage.FRAGMENT, buffer: { type: 'uniform' } },
        ],
    });

    const tonemapBGL = device.createBindGroupLayout({
        label: 'tonemap_bgl',
        entries: [
            { binding: 0, visibility: GPUShaderStage.FRAGMENT, buffer: { type: 'uniform' } },
            { binding: 4, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float' } },
            { binding: 5, visibility: GPUShaderStage.FRAGMENT, sampler: { type: 'filtering' } },
            { binding: 7, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float' } },
            { binding: 8, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'depth' } },
            { binding: 9, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float' } },
            { binding: 18, visibility: GPUShaderStage.FRAGMENT, buffer: { type: 'uniform' } },
        ],
    });

    const shadowLayout = device.createPipelineLayout({ bindGroupLayouts: [shadowBGL] });
    const sceneLayout = device.createPipelineLayout({ bindGroupLayouts: [sceneBGL] });
    const taaLayout = device.createPipelineLayout({ bindGroupLayouts: [taaBGL] });
    const extractLayout = device.createPipelineLayout({ bindGroupLayouts: [extractBGL] });
    const blurLayout = device.createPipelineLayout({ bindGroupLayouts: [blurBGL] });
    const tonemapLayout = device.createPipelineLayout({ bindGroupLayouts: [tonemapBGL] });

    const vertexLayout = {
        arrayStride: 48,
        attributes: [
            { shaderLocation: 0, offset: 0, format: 'float32x4' },
            { shaderLocation: 1, offset: 16, format: 'float32x4' },
            { shaderLocation: 2, offset: 32, format: 'float32x4' },
        ],
    };

    const shadowTerrainPipe = device.createRenderPipeline({
        label: 'shadow_terrain_pipe',
        layout: shadowLayout,
        vertex: { module: shaderModule, entryPoint: 'shadow_terrain_vs', buffers: [vertexLayout] },
        fragment: { module: shaderModule, entryPoint: 'shadow_terrain_fs', targets: [] },
        primitive: { topology: 'triangle-list', cullMode: 'none' },
        depthStencil: { format: depthFormat, depthWriteEnabled: true, depthCompare: 'less-equal', depthBias: 1, depthBiasSlopeScale: 1.4 },
    });

    const shadowCharPipe = device.createRenderPipeline({
        label: 'shadow_char_pipe',
        layout: shadowLayout,
        vertex: { module: shaderModule, entryPoint: 'shadow_char_vs', buffers: [vertexLayout] },
        primitive: { topology: 'triangle-list', cullMode: 'none' },
        depthStencil: { format: depthFormat, depthWriteEnabled: true, depthCompare: 'less-equal', depthBias: 1, depthBiasSlopeScale: 1.4 },
    });

    const makeScenePipeline = (label, vs, fs, { buffers = [], depthWrite = true, depthCompare = 'less-equal', blend = undefined } = {}) =>
        device.createRenderPipeline({
            label,
            layout: sceneLayout,
            vertex: { module: shaderModule, entryPoint: vs, buffers },
            fragment: { module: shaderModule, entryPoint: fs, targets: [{ format: hdrFormat, blend }] },
            primitive: { topology: 'triangle-list', cullMode: 'none' },
            depthStencil: { format: depthFormat, depthWriteEnabled: depthWrite, depthCompare },
        });

    const skyPipe = makeScenePipeline('sky_pipe', 'sky_vs', 'sky_fs', { depthWrite: false, depthCompare: 'less-equal' });
    const lowCloudPipe = makeScenePipeline('low_cloud_pipe', 'low_cloud_vs', 'low_cloud_fs', {
        depthWrite: false,
        depthCompare: 'less-equal',
        blend: {
            color: { srcFactor: 'one', dstFactor: 'one-minus-src-alpha', operation: 'add' },
            alpha: { srcFactor: 'zero', dstFactor: 'one-minus-src-alpha', operation: 'add' },
        },
    });
    const hillsPipe = makeScenePipeline('hills_pipe', 'hills_vs', 'hills_fs', { buffers: [vertexLayout] });
    const terrainPipe = makeScenePipeline('terrain_pipe', 'terrain_vs', 'terrain_fs', { buffers: [vertexLayout] });
    const grassPipe = makeScenePipeline('grass_pipe', 'grass_vs', 'grass_fs');
    const charPipe = makeScenePipeline('char_pipe', 'character_vs', 'character_fs', { buffers: [vertexLayout] });
    const haloPipe = makeScenePipeline('halo_pipe', 'halo_vs', 'halo_fs', {
        depthWrite: false,
        depthCompare: 'less-equal',
        blend: {
            color: { srcFactor: 'one', dstFactor: 'one', operation: 'add' },
            alpha: { srcFactor: 'zero', dstFactor: 'one', operation: 'add' },
        },
    });
    const particlePipe = makeScenePipeline('particle_pipe', 'particle_vs', 'particle_fs', {
        depthWrite: false,
        depthCompare: 'less-equal',
        blend: {
            color: { srcFactor: 'one', dstFactor: 'one', operation: 'add' },
            alpha: { srcFactor: 'zero', dstFactor: 'one', operation: 'add' },
        },
    });

    const taaPipe = device.createRenderPipeline({
        label: 'taa_pipe',
        layout: taaLayout,
        vertex: { module: shaderModule, entryPoint: 'tonemap_vs' },
        fragment: { module: shaderModule, entryPoint: 'taa_fs', targets: [{ format: hdrFormat }] },
        primitive: { topology: 'triangle-list' },
    });

    const extractPipe = device.createRenderPipeline({
        label: 'bloom_extract_pipe',
        layout: extractLayout,
        vertex: { module: shaderModule, entryPoint: 'tonemap_vs' },
        fragment: { module: shaderModule, entryPoint: 'bloom_extract_fs', targets: [{ format: hdrFormat }] },
        primitive: { topology: 'triangle-list' },
    });

    const kawaseDownPipe = device.createRenderPipeline({
        label: 'kawase_down_pipe',
        layout: blurLayout,
        vertex: { module: shaderModule, entryPoint: 'tonemap_vs' },
        fragment: { module: shaderModule, entryPoint: 'kawase_down_fs', targets: [{ format: hdrFormat }] },
        primitive: { topology: 'triangle-list' },
    });

    const kawaseUpPipe = device.createRenderPipeline({
        label: 'kawase_up_pipe',
        layout: blurLayout,
        vertex: { module: shaderModule, entryPoint: 'tonemap_vs' },
        fragment: {
            module: shaderModule,
            entryPoint: 'kawase_up_fs',
            targets: [{
                format: hdrFormat,
                blend: {
                    color: { srcFactor: 'one', dstFactor: 'one', operation: 'add' },
                    alpha: { srcFactor: 'zero', dstFactor: 'one', operation: 'add' },
                },
            }],
        },
        primitive: { topology: 'triangle-list' },
    });

    const blurPipe = device.createRenderPipeline({
        label: 'bloom_blur_pipe',
        layout: blurLayout,
        vertex: { module: shaderModule, entryPoint: 'tonemap_vs' },
        fragment: { module: shaderModule, entryPoint: 'bloom_blur_fs', targets: [{ format: hdrFormat }] },
        primitive: { topology: 'triangle-list' },
    });

    const tonemapPipe = device.createRenderPipeline({
        label: 'tonemap_pipe',
        layout: tonemapLayout,
        vertex: { module: shaderModule, entryPoint: 'tonemap_vs' },
        fragment: { module: shaderModule, entryPoint: 'tonemap_fs', targets: [{ format: swapFormat }] },
        primitive: { topology: 'triangle-list' },
    });

    const pipeErr = await device.popErrorScope();
    if (pipeErr) {
        device.destroy();
        throw new Error(`WebGPU pipeline validation error: ${pipeErr.message}`);
    }

    const context = canvas.getContext('webgpu');
    if (!context) {
        device.destroy();
        return null;
    }
    context.configure({
        device,
        format: swapFormat,
        alphaMode: 'opaque',
    });

    // Static unified geometry buffers
    const vertexBuffer = device.createBuffer({
        label: 'hemo_vb',
        size: Math.max(geometry.vertices.byteLength, 48),
        usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST,
    });
    device.queue.writeBuffer(vertexBuffer, 0, geometry.vertices);

    const indexBuffer = device.createBuffer({
        label: 'hemo_ib',
        size: Math.max(geometry.indices.byteLength, 16),
        usage: GPUBufferUsage.INDEX | GPUBufferUsage.COPY_DST,
    });
    device.queue.writeBuffer(indexBuffer, 0, geometry.indices);

    // Per-frame uniform & dynamic storage buffers
    const uniformBuffer = device.createBuffer({
        label: 'frame_uniforms',
        size: 288,
        usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST,
    });
    const postExtraBuffer = device.createBuffer({
        label: 'post_extra',
        size: 160,
        usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST,
    });

    let meshInstCap = 64;
    let grassInstCap = 40960;
    let lightCap = 16;

    const createStorageBuf = (label, bytes) =>
        device.createBuffer({
            label,
            size: Math.max(bytes, 32),
            usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST,
        });

    let meshInstBuf = createStorageBuf('mesh_inst', meshInstCap * 112);
    let grassInstBuf = createStorageBuf('grass_inst', grassInstCap * 32);
    let lightBuf = createStorageBuf('point_lights', lightCap * 32);

    const bendTex = device.createTexture({
        label: 'bend_field_64',
        size: [BEND_GRID_DIM, BEND_GRID_DIM],
        format: 'rgba8unorm',
        usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST,
    });
    const bendView = bendTex.createView();

    const SHADOW_SIZE = 2048;
    const shadowTex = device.createTexture({
        label: 'sun_shadow_2048',
        size: [SHADOW_SIZE, SHADOW_SIZE],
        format: depthFormat,
        usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
    });
    const shadowView = shadowTex.createView();
    const shadowSampler = device.createSampler({
        compare: 'less-equal',
        magFilter: 'linear',
        minFilter: 'linear',
        addressModeU: 'clamp-to-edge',
        addressModeV: 'clamp-to-edge',
    });

    const linearSampler = device.createSampler({
        magFilter: 'linear',
        minFilter: 'linear',
        addressModeU: 'clamp-to-edge',
        addressModeV: 'clamp-to-edge',
    });

    const cloudVols = getCloudVolumes();
    const cn = cloudVols.cells.size;
    const cloudCellsTex = device.createTexture({
        label: 'cloud_cells_48',
        dimension: '3d',
        size: [cn, cn, cn],
        format: 'rgba8unorm',
        usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST,
    });
    device.queue.writeTexture(
        { texture: cloudCellsTex },
        cloudVols.cells.data,
        { bytesPerRow: cn * 4, rowsPerImage: cn },
        [cn, cn, cn],
    );
    const cloudCellsView = cloudCellsTex.createView({ dimension: '3d' });

    const bm0 = cloudVols.bakeMips[0];
    const cloudBakeTex = device.createTexture({
        label: 'cloud_bake_96x48x64',
        dimension: '3d',
        mipLevelCount: cloudVols.bakeMips.length,
        size: [bm0.w, bm0.h, bm0.d],
        format: 'rgba8unorm',
        usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST,
    });
    for (let lv = 0; lv < cloudVols.bakeMips.length; lv++) {
        const m = cloudVols.bakeMips[lv];
        device.queue.writeTexture(
            { texture: cloudBakeTex, mipLevel: lv },
            m.data,
            { bytesPerRow: m.w * 4, rowsPerImage: m.h },
            [m.w, m.h, m.d],
        );
    }
    const cloudBakeView = cloudBakeTex.createView({ dimension: '3d' });

    const cloudRepeatSampler = device.createSampler({
        magFilter: 'linear',
        minFilter: 'linear',
        mipmapFilter: 'linear',
        addressModeU: 'repeat',
        addressModeV: 'repeat',
        addressModeW: 'repeat',
    });
    const cloudClampSampler = device.createSampler({
        magFilter: 'linear',
        minFilter: 'linear',
        mipmapFilter: 'linear',
        addressModeU: 'clamp-to-edge',
        addressModeV: 'clamp-to-edge',
        addressModeW: 'clamp-to-edge',
    });

    const kawaseBufs = [0, 1, 2, 3].map((idx) =>
        device.createBuffer({
            label: `kawase_p_${idx}`,
            size: 16,
            usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST,
        })
    );
    const dofBufs = [0, 1, 2, 3].map((idx) =>
        device.createBuffer({
            label: `dof_p_${idx}`,
            size: 16,
            usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST,
        })
    );

    let shadowBG = null;
    let sceneBG = null;
    const rebuildSceneBG = () => {
        shadowBG = device.createBindGroup({
            layout: shadowBGL,
            entries: [
                { binding: 0, resource: { buffer: uniformBuffer } },
                { binding: 1, resource: { buffer: meshInstBuf } },
            ],
        });
        sceneBG = device.createBindGroup({
            layout: sceneBGL,
            entries: [
                { binding: 0, resource: { buffer: uniformBuffer } },
                { binding: 1, resource: { buffer: meshInstBuf } },
                { binding: 2, resource: { buffer: grassInstBuf } },
                { binding: 3, resource: { buffer: lightBuf } },
                { binding: 10, resource: bendView },
                { binding: 11, resource: linearSampler },
                { binding: 12, resource: cloudCellsView },
                { binding: 13, resource: cloudBakeView },
                { binding: 14, resource: cloudRepeatSampler },
                { binding: 15, resource: cloudClampSampler },
                { binding: 16, resource: shadowView },
                { binding: 17, resource: shadowSampler },
            ],
        });
    };
    rebuildSceneBG();

    let hdrTex = null;
    let hdrView = null;
    let depthTex = null;
    let depthView = null;
    let taaTex = [null, null];
    let taaView = [null, null];
    let bloomHalf = null, bloomHalfV = null;
    let bloomQtr = null, bloomQtrV = null;
    let bloomEighth = null, bloomEighthV = null;
    let dofTexA = null, dofViewA = null;
    let dofTexB = null, dofViewB = null;
    let taaBGs = [];
    let extractBGs = [];
    let kawaseBGs = [];
    let dofBGs = [];
    let tonemapBGs = [];
    let curW = 0;
    let curH = 0;
    let lost = false;
    let taaSlot = 0;
    let frameIdx = 0;
    let taaReset = true;
    const prevVP = new Float32Array(16);
    const uniformsJ = new Float32Array(FLOAT_STRIDE_UNIFORMS);
    const postExtraData = new Float32Array(40);

    device.lost.then((info) => {
        if (info.reason !== 'destroyed') {
            lost = true;
            console.warn('WebGPU device lost:', info.message);
        }
    });

    const destroyTargets = () => {
        if (hdrTex) hdrTex.destroy();
        if (depthTex) depthTex.destroy();
        if (taaTex[0]) taaTex[0].destroy();
        if (taaTex[1]) taaTex[1].destroy();
        if (bloomHalf) bloomHalf.destroy();
        if (bloomQtr) bloomQtr.destroy();
        if (bloomEighth) bloomEighth.destroy();
        if (dofTexA) dofTexA.destroy();
        if (dofTexB) dofTexB.destroy();
    };

    const resize = (w, h) => {
        const nw = Math.max(1, Math.floor(w));
        const nh = Math.max(1, Math.floor(h));
        if (nw === curW && nh === curH && hdrTex) return;
        curW = nw;
        curH = nh;
        canvas.width = nw;
        canvas.height = nh;
        destroyTargets();
        taaReset = true;

        const mkColor = (label, tw, th) => device.createTexture({
            label,
            size: [Math.max(1, tw), Math.max(1, th)],
            format: hdrFormat,
            usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
        });

        hdrTex = mkColor('hdr_color', nw, nh);
        hdrView = hdrTex.createView();
        taaTex[0] = mkColor('taa_0', nw, nh);
        taaTex[1] = mkColor('taa_1', nw, nh);
        taaView[0] = taaTex[0].createView();
        taaView[1] = taaTex[1].createView();

        depthTex = device.createTexture({
            label: 'hdr_depth',
            size: [nw, nh],
            format: depthFormat,
            usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
        });
        depthView = depthTex.createView();

        const hw = Math.max(1, nw >> 1), hh = Math.max(1, nh >> 1);
        const qw = Math.max(1, nw >> 2), qh = Math.max(1, nh >> 2);
        const ew = Math.max(1, nw >> 3), eh = Math.max(1, nh >> 3);

        bloomHalf = mkColor('bloom_half', hw, hh);
        bloomHalfV = bloomHalf.createView();
        bloomQtr = mkColor('bloom_qtr', qw, qh);
        bloomQtrV = bloomQtr.createView();
        bloomEighth = mkColor('bloom_eighth', ew, eh);
        bloomEighthV = bloomEighth.createView();

        dofTexA = mkColor('dof_a', hw, hh);
        dofViewA = dofTexA.createView();
        dofTexB = mkColor('dof_b', hw, hh);
        dofViewB = dofTexB.createView();

        device.queue.writeBuffer(kawaseBufs[0], 0, new Float32Array([1.0 / hw, 1.0 / hh, 1.0, 0]));
        device.queue.writeBuffer(kawaseBufs[1], 0, new Float32Array([1.0 / qw, 1.0 / qh, 1.0, 0]));
        device.queue.writeBuffer(kawaseBufs[2], 0, new Float32Array([0.5 / ew, 0.5 / eh, 0.72, 0]));
        device.queue.writeBuffer(kawaseBufs[3], 0, new Float32Array([0.5 / qw, 0.5 / qh, 0.62, 0]));

        device.queue.writeBuffer(dofBufs[0], 0, new Float32Array([(1 / hw) * 1.0, 0, 0, 0]));
        device.queue.writeBuffer(dofBufs[1], 0, new Float32Array([0, (1 / hh) * 1.0, 0, 0]));
        device.queue.writeBuffer(dofBufs[2], 0, new Float32Array([(1 / hw) * 1.35, 0, 0, 0]));
        device.queue.writeBuffer(dofBufs[3], 0, new Float32Array([0, (1 / hh) * 1.35, 0, 0]));

        taaBGs = [0, 1].map((prevIdx) => device.createBindGroup({
            layout: taaBGL,
            entries: [
                { binding: 4, resource: hdrView },
                { binding: 5, resource: linearSampler },
                { binding: 8, resource: depthView },
                { binding: 18, resource: { buffer: postExtraBuffer } },
                { binding: 19, resource: taaView[prevIdx] },
            ],
        }));

        extractBGs = [0, 1].map((curIdx) => device.createBindGroup({
            layout: extractBGL,
            entries: [
                { binding: 4, resource: taaView[curIdx] },
                { binding: 5, resource: linearSampler },
            ],
        }));

        kawaseBGs = [
            device.createBindGroup({ layout: blurBGL, entries: [{ binding: 4, resource: bloomHalfV }, { binding: 5, resource: linearSampler }, { binding: 6, resource: { buffer: kawaseBufs[0] } }] }),
            device.createBindGroup({ layout: blurBGL, entries: [{ binding: 4, resource: bloomQtrV }, { binding: 5, resource: linearSampler }, { binding: 6, resource: { buffer: kawaseBufs[1] } }] }),
            device.createBindGroup({ layout: blurBGL, entries: [{ binding: 4, resource: bloomEighthV }, { binding: 5, resource: linearSampler }, { binding: 6, resource: { buffer: kawaseBufs[2] } }] }),
            device.createBindGroup({ layout: blurBGL, entries: [{ binding: 4, resource: bloomQtrV }, { binding: 5, resource: linearSampler }, { binding: 6, resource: { buffer: kawaseBufs[3] } }] }),
        ];

        dofBGs = [0, 1].map((curIdx) => [
            device.createBindGroup({ layout: blurBGL, entries: [{ binding: 4, resource: taaView[curIdx] }, { binding: 5, resource: linearSampler }, { binding: 6, resource: { buffer: dofBufs[0] } }] }),
            device.createBindGroup({ layout: blurBGL, entries: [{ binding: 4, resource: dofViewB }, { binding: 5, resource: linearSampler }, { binding: 6, resource: { buffer: dofBufs[1] } }] }),
            device.createBindGroup({ layout: blurBGL, entries: [{ binding: 4, resource: dofViewA }, { binding: 5, resource: linearSampler }, { binding: 6, resource: { buffer: dofBufs[2] } }] }),
            device.createBindGroup({ layout: blurBGL, entries: [{ binding: 4, resource: dofViewB }, { binding: 5, resource: linearSampler }, { binding: 6, resource: { buffer: dofBufs[3] } }] }),
        ]);

        tonemapBGs = [0, 1].map((curIdx) => device.createBindGroup({
            layout: tonemapBGL,
            entries: [
                { binding: 0, resource: { buffer: uniformBuffer } },
                { binding: 4, resource: taaView[curIdx] },
                { binding: 5, resource: linearSampler },
                { binding: 7, resource: bloomHalfV },
                { binding: 8, resource: depthView },
                { binding: 9, resource: dofViewA },
                { binding: 18, resource: { buffer: postExtraBuffer } },
            ],
        }));
    };

    const render = (frame) => {
        if (lost || !hdrView) return;

        let needRebuildBG = false;
        if (frame.meshInstanceCount > meshInstCap) {
            meshInstBuf.destroy();
            meshInstCap = Math.ceil(frame.meshInstanceCount * 1.5);
            meshInstBuf = createStorageBuf('mesh_inst', meshInstCap * 112);
            needRebuildBG = true;
        }
        if (frame.grassInstanceCount > grassInstCap) {
            grassInstBuf.destroy();
            grassInstCap = Math.ceil(frame.grassInstanceCount * 1.5);
            grassInstBuf = createStorageBuf('grass_inst', grassInstCap * 32);
            needRebuildBG = true;
        }
        if (frame.pointLightCount > lightCap) {
            lightBuf.destroy();
            lightCap = Math.ceil(frame.pointLightCount * 1.5);
            lightBuf = createStorageBuf('point_lights', lightCap * 32);
            needRebuildBG = true;
        }
        if (needRebuildBG) {
            rebuildSceneBG();
        }

        updatePostExtraAndJitter(frame.uniforms, curW, curH, frameIdx, prevVP, taaReset, uniformsJ, postExtraData, true);
        const prevSlot = taaSlot;
        const curSlot = 1 - taaSlot;
        taaSlot = curSlot;
        taaReset = false;
        frameIdx++;

        device.queue.writeBuffer(uniformBuffer, 0, uniformsJ, 0, FLOAT_STRIDE_UNIFORMS);
        device.queue.writeBuffer(postExtraBuffer, 0, postExtraData, 0, 40);
        if (frame.meshInstanceCount > 0) {
            device.queue.writeBuffer(meshInstBuf, 0, frame.meshInstances, 0, frame.meshInstanceCount * FLOAT_STRIDE_MESH_INST);
        }
        if (frame.grassInstanceCount > 0) {
            device.queue.writeBuffer(grassInstBuf, 0, frame.grassInstances, 0, frame.grassInstanceCount * FLOAT_STRIDE_GRASS_INST);
        }
        if (frame.pointLightCount > 0) {
            device.queue.writeBuffer(lightBuf, 0, frame.pointLights, 0, frame.pointLightCount * FLOAT_STRIDE_POINT_LIGHT);
        }
        if (frame.bendBytes) {
            device.queue.writeTexture(
                { texture: bendTex },
                frame.bendBytes,
                { bytesPerRow: BEND_GRID_DIM * 4, rowsPerImage: BEND_GRID_DIM },
                [BEND_GRID_DIM, BEND_GRID_DIM, 1],
            );
        }

        const encoder = device.createCommandEncoder();

        // Pass 0: 2048x2048 Directional Sun Shadow Map (alpha-tested botanical leaf cards + companions)
        const shadowPass = encoder.beginRenderPass({
            colorAttachments: [],
            depthStencilAttachment: {
                view: shadowView,
                depthClearValue: 1.0,
                depthLoadOp: 'clear',
                depthStoreOp: 'store',
            },
        });
        shadowPass.setBindGroup(0, shadowBG);
        shadowPass.setVertexBuffer(0, vertexBuffer);
        shadowPass.setIndexBuffer(indexBuffer, 'uint32');
        for (const dc of frame.drawCommands) {
            if (dc.pipelineKind === PIPE_TERRAIN) {
                shadowPass.setPipeline(shadowTerrainPipe);
                shadowPass.drawIndexed(dc.indexCount, dc.instanceCount, dc.firstIndex, dc.baseVertex, dc.firstInstance);
            } else if (dc.pipelineKind === PIPE_CHARACTER_OPAQUE) {
                shadowPass.setPipeline(shadowCharPipe);
                shadowPass.drawIndexed(dc.indexCount, dc.instanceCount, dc.firstIndex, dc.baseVertex, dc.firstInstance);
            }
        }
        shadowPass.end();

        // Pass 1: Main HDR 3D Scene (jittered Halton VP)
        const scenePass = encoder.beginRenderPass({
            colorAttachments: [{
                view: hdrView,
                clearValue: { r: 0.14, g: 0.28, b: 0.56, a: 0.0 },
                loadOp: 'clear',
                storeOp: 'store',
            }],
            depthStencilAttachment: {
                view: depthView,
                depthClearValue: 1.0,
                depthLoadOp: 'clear',
                depthStoreOp: 'store',
            },
        });

        scenePass.setBindGroup(0, sceneBG);
        scenePass.setVertexBuffer(0, vertexBuffer);
        scenePass.setIndexBuffer(indexBuffer, 'uint32');

        let hasSky = false;
        for (const dc of frame.drawCommands) {
            if (dc.pipelineKind === PIPE_SKY) {
                hasSky = true;
            } else if (dc.pipelineKind === PIPE_DISTANT_HILLS) {
                scenePass.setPipeline(hillsPipe);
                scenePass.drawIndexed(dc.indexCount, dc.instanceCount, dc.firstIndex, dc.baseVertex, dc.firstInstance);
            } else if (dc.pipelineKind === PIPE_TERRAIN) {
                scenePass.setPipeline(terrainPipe);
                scenePass.drawIndexed(dc.indexCount, dc.instanceCount, dc.firstIndex, dc.baseVertex, dc.firstInstance);
            } else if (dc.pipelineKind === PIPE_GRASS_INSTANCED) {
                scenePass.setPipeline(grassPipe);
                scenePass.draw(45, dc.instanceCount, 0, dc.firstInstance);
            } else if (dc.pipelineKind === PIPE_CHARACTER_OPAQUE) {
                scenePass.setPipeline(charPipe);
                scenePass.drawIndexed(dc.indexCount, dc.instanceCount, dc.firstIndex, dc.baseVertex, dc.firstInstance);
            }
        }

        if (hasSky) {
            scenePass.setPipeline(skyPipe);
            scenePass.draw(3, 1, 0, 0);
        }

        scenePass.setPipeline(lowCloudPipe);
        scenePass.draw(6, 10, 0, 0);

        if (frame.pointLightCount > 0) {
            scenePass.setPipeline(haloPipe);
            scenePass.draw(6, frame.pointLightCount, 0, 0);
        }
        scenePass.setPipeline(particlePipe);
        scenePass.draw(6, 220, 0, 0);
        scenePass.end();

        // Pass 2: Full-res YCoCg TAA resolve
        const taaPass = encoder.beginRenderPass({
            colorAttachments: [{ view: taaView[curSlot], clearValue: { r: 0, g: 0, b: 0, a: 0 }, loadOp: 'clear', storeOp: 'store' }],
        });
        taaPass.setPipeline(taaPipe);
        taaPass.setBindGroup(0, taaBGs[prevSlot]);
        taaPass.draw(3, 1, 0, 0);
        taaPass.end();

        // Pass 3: Karis 5-tap bloom extract -> 3-mip Dual-Kawase down/up
        const exPass = encoder.beginRenderPass({
            colorAttachments: [{ view: bloomHalfV, clearValue: { r: 0, g: 0, b: 0, a: 1 }, loadOp: 'clear', storeOp: 'store' }],
        });
        exPass.setPipeline(extractPipe);
        exPass.setBindGroup(0, extractBGs[curSlot]);
        exPass.draw(3, 1, 0, 0);
        exPass.end();

        for (const [bg, dstV] of [[kawaseBGs[0], bloomQtrV], [kawaseBGs[1], bloomEighthV]]) {
            const kp = encoder.beginRenderPass({
                colorAttachments: [{ view: dstV, clearValue: { r: 0, g: 0, b: 0, a: 1 }, loadOp: 'clear', storeOp: 'store' }],
            });
            kp.setPipeline(kawaseDownPipe);
            kp.setBindGroup(0, bg);
            kp.draw(3, 1, 0, 0);
            kp.end();
        }
        for (const [bg, dstV] of [[kawaseBGs[2], bloomQtrV], [kawaseBGs[3], bloomHalfV]]) {
            const kp = encoder.beginRenderPass({
                colorAttachments: [{ view: dstV, loadOp: 'load', storeOp: 'store' }],
            });
            kp.setPipeline(kawaseUpPipe);
            kp.setBindGroup(0, bg);
            kp.draw(3, 1, 0, 0);
            kp.end();
        }

        // Pass 4: Smooth 4-pass half-res separable DoF blur on TAA result
        const dofTargets = [dofViewB, dofViewA, dofViewB, dofViewA];
        const curDofBGs = dofBGs[curSlot];
        for (let i = 0; i < 4; i++) {
            const dp = encoder.beginRenderPass({
                colorAttachments: [{ view: dofTargets[i], clearValue: { r: 0, g: 0, b: 0, a: 1 }, loadOp: 'clear', storeOp: 'store' }],
            });
            dp.setPipeline(blurPipe);
            dp.setBindGroup(0, curDofBGs[i]);
            dp.draw(3, 1, 0, 0);
            dp.end();
        }

        // Pass 5: 32-tap hexagonal bokeh + crepuscular sun shafts + Dual-Kawase bloom + AgX Punchy
        const swapView = context.getCurrentTexture().createView();
        const tmPass = encoder.beginRenderPass({
            colorAttachments: [{ view: swapView, clearValue: { r: 0, g: 0, b: 0, a: 1 }, loadOp: 'clear', storeOp: 'store' }],
        });
        tmPass.setPipeline(tonemapPipe);
        tmPass.setBindGroup(0, tonemapBGs[curSlot]);
        tmPass.draw(3, 1, 0, 0);
        tmPass.end();

        device.queue.submit([encoder.finish()]);
    };

    const destroy = () => {
        destroyTargets();
        vertexBuffer.destroy();
        indexBuffer.destroy();
        uniformBuffer.destroy();
        postExtraBuffer.destroy();
        meshInstBuf.destroy();
        grassInstBuf.destroy();
        lightBuf.destroy();
        bendTex.destroy();
        shadowTex.destroy();
        cloudCellsTex.destroy();
        cloudBakeTex.destroy();
        kawaseBufs.forEach((b) => b.destroy());
        dofBufs.forEach((b) => b.destroy());
        device.destroy();
    };

    return { backend: 'webgpu', label: 'WebGPU', resize, render, destroy };
}

// ============================================================================
// Fallback Renderer: WebGL2 (Full feature parity incl. instanced daisies + bloom)
// ============================================================================

function compileGLProgram(gl, vsSrc, fsSrc, label) {
    const compile = (type, src) => {
        const sh = gl.createShader(type);
        gl.shaderSource(sh, src);
        gl.compileShader(sh);
        if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) {
            const log = gl.getShaderInfoLog(sh) || 'unknown shader error';
            gl.deleteShader(sh);
            throw new Error(`[WebGL2 ${label}] ${log}`);
        }
        return sh;
    };
    const vs = compile(gl.VERTEX_SHADER, vsSrc);
    const fs = compile(gl.FRAGMENT_SHADER, fsSrc);
    const prog = gl.createProgram();
    gl.attachShader(prog, vs);
    gl.attachShader(prog, fs);
    gl.linkProgram(prog);
    gl.deleteShader(vs);
    gl.deleteShader(fs);
    if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) {
        const log = gl.getProgramInfoLog(prog) || 'unknown link error';
        gl.deleteProgram(prog);
        throw new Error(`[WebGL2 ${label} link] ${log}`);
    }
    return prog;
}

const GLSL_COMMON = /* glsl */ `
float hash21(vec2 p) {
    vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}
vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.x, p.y, p.x) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy) * 2.0 - 1.0;
}
float gradNoise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u2 = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float g00 = dot(hash22(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0));
    float g10 = dot(hash22(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
    float g01 = dot(hash22(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
    float g11 = dot(hash22(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
    return mix(mix(g00, g10, u2.x), mix(g01, g11, u2.x), u2.y) * 0.5 + 0.5;
}
float valueNoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 s = f * f * (3.0 - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2(1.0, 0.0)), s.x),
        mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), s.x),
        s.y
    );
}
float hash31(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.zyx + 31.32);
    return fract((p.x + p.y) * p.z);
}
float valueNoise3D(vec3 x) {
    vec3 i = floor(x);
    vec3 f = fract(x);
    vec3 u = f * f * (3.0 - 2.0 * f);
    return mix(
        mix(mix(hash31(i + vec3(0,0,0)), hash31(i + vec3(1,0,0)), u.x),
            mix(hash31(i + vec3(0,1,0)), hash31(i + vec3(1,1,0)), u.x), u.y),
        mix(mix(hash31(i + vec3(0,0,1)), hash31(i + vec3(1,0,1)), u.x),
            mix(hash31(i + vec3(0,1,1)), hash31(i + vec3(1,1,1)), u.x), u.y),
        u.z
    );
}
float fbm3(vec3 p) {
    float sum = 0.0;
    float amp = 0.54;
    for (int i = 0; i < 3; i++) {
        sum += amp * valueNoise3D(p);
        p = p * 2.04 + vec3(7.1, 3.7, 11.3);
        amp *= 0.48;
    }
    return sum;
}
const vec3 CLOUD_ORIGIN = vec3(0.0, 26.0, -98.0);
const vec3 CLOUD_SPAN = vec3(196.0, 38.0, 66.0);
const vec3 SUN_DIRECT = vec3(3.45, 2.55, 1.72);
const vec3 SKY_BELOW = vec3(0.18, 0.30, 0.48);

float ignJitter(vec2 px) {
    return fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));
}
float cloudShadow(vec2 xz, float time) {
    vec2 uv = xz * 0.056 + vec2(time * 0.020, time * 0.009);
    float n = gradNoise2(uv) * 0.62 + gradNoise2(uv * 2.15 + vec2(4.3, -2.1)) * 0.38;
    return mix(0.58, 1.0, smoothstep(0.30, 0.72, n));
}
vec3 safeNorm(vec3 v) {
    float l2 = dot(v, v);
    return l2 > 1e-8 ? v * inversesqrt(l2) : vec3(0.0, 1.0, 0.0);
}
vec4 clipZoToGl(vec4 c) {
    return vec4(c.x, c.y, c.z * 2.0 - c.w, c.w);
}
float evalWindGust(vec2 xz, float timeSec, float wind) {
    float warp = gradNoise2(xz * 0.04) * 2.2;
    float wave = sin(dot(xz, vec2(0.76, 0.65)) * 0.14 - timeSec * 1.45 + warp);
    return pow(max(wave * 0.5 + 0.5, 1e-5), 2.6) * wind;
}
vec3 sunLightCoords(vec3 worldP, vec3 sunDir) {
    vec3 l = safeNorm(sunDir);
    vec3 c = vec3(0.0, 2.0, -10.0);
    vec3 upRef = abs(l.y) > 0.95 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
    vec3 xAx = safeNorm(cross(upRef, l));
    vec3 yAx = cross(l, xAx);
    vec3 d = worldP - c;
    return vec3(dot(d, xAx) / 34.0, dot(d, yAx) / 32.0, (75.0 - dot(d, l)) / 150.0);
}
float leafOvalSdf(vec2 p, vec2 center, float rot, float rx, float ry) {
    vec2 d = p - center;
    float c = cos(rot);
    float s = sin(rot);
    vec2 q = vec2(d.x * c - d.y * s, d.x * s + d.y * c);
    float taper = clamp(1.0 - max(q.y / max(ry, 1e-4), 0.0) * 0.35, 0.55, 1.0);
    vec2 lq = vec2(q.x / max(rx * taper, 1e-4), q.y / max(ry, 1e-4));
    float ang = atan(lq.y, lq.x);
    return 1.0 - length(lq) + 0.12 * sin(ang * 7.0);
}
vec2 evalFoliageAlpha(vec2 uv, float hueVar, float matId) {
    if (matId >= 2.5) {
        vec2 q = vec2(uv.x * 2.0 - 1.0, uv.y);
        float envW = mix(0.92, 0.08, pow(max(q.y, 1e-4), 0.9));
        float needles = abs(sin(q.y * 19.0 - abs(q.x) * 9.5 + hueVar * 6.0));
        float edge = envW * (0.64 + 0.36 * needles) - abs(q.x);
        float spine = 0.08 - abs(q.x) * (1.0 - q.y * 0.3);
        float mask = smoothstep(-0.02, 0.04, max(edge, spine)) * smoothstep(0.0, 0.06, q.y) * smoothstep(1.0, 0.92, q.y);
        float shade = clamp(0.42 + 0.42 * q.y + 0.24 * (abs(q.x) / max(envW, 0.15)), 0.35, 1.12);
        return vec2(mask, shade);
    }
    vec2 q0 = uv * 2.0 - vec2(1.0);
    float cr = cos(hueVar * 6.2831853);
    float sr = sin(hueVar * 6.2831853);
    vec2 q = vec2(q0.x * cr - q0.y * sr, q0.x * sr + q0.y * cr);
    float best = 0.055 - abs(q.x + sin(q.y * 3.0) * 0.04) - max(abs(q.y) - 0.56, 0.0) * 4.0;
    float shade = 0.55;
    float d = leafOvalSdf(q, vec2(0.0, 0.42), 0.0, 0.24, 0.42);
    if (d > best) { best = d; shade = 1.02; }
    d = leafOvalSdf(q, vec2(-0.34, 0.20), 0.72, 0.23, 0.36);
    if (d > best) { best = d; shade = 0.88; }
    d = leafOvalSdf(q, vec2(0.34, 0.20), -0.72, 0.23, 0.36);
    if (d > best) { best = d; shade = 0.96; }
    d = leafOvalSdf(q, vec2(-0.42, -0.14), 1.05, 0.22, 0.34);
    if (d > best) { best = d; shade = 0.74; }
    d = leafOvalSdf(q, vec2(0.42, -0.14), -1.05, 0.22, 0.34);
    if (d > best) { best = d; shade = 0.84; }
    d = leafOvalSdf(q, vec2(-0.24, -0.46), 0.85, 0.20, 0.30);
    if (d > best) { best = d; shade = 0.64; }
    d = leafOvalSdf(q, vec2(0.24, -0.46), -0.85, 0.20, 0.30);
    if (d > best) { best = d; shade = 0.70; }
    return vec2(best > 0.0 ? 1.0 : 0.0, shade);
}
float approxValleyHeight(vec2 xz) {
    float r = length(xz);
    float flank = smoothstep(18.0, 62.0, abs(xz.x)) * (6.0 + 18.0 * smoothstep(46.0, 125.0, r));
    float passDip = 1.0 - 0.56 * exp(-(xz.x * xz.x) * 0.00055);
    float ring = smoothstep(44.0, 145.0, r) * (20.0 + 14.0 * gradNoise2(xz * 0.015)) * passDip;
    return flank + ring;
}
vec3 displaceTreeVertex(vec3 wpIn, float swayW, float phase, float matId, float t, float wind) {
    vec3 wp = wpIn;
    if (matId >= 0.5) {
        float gust = evalWindGust(wp.xz, t, wind);
        float ph = matId >= 1.5 ? (wp.x * 0.23 + wp.z * 0.19) : phase;
        float sway = (sin(t * 1.15 + ph) * 0.18 + cos(t * 0.65 + wp.x * 0.08) * 0.12 + gust * 0.28) * swayW * swayW * wind;
        wp.x += sway;
        wp.z += sway * 0.52;
        if (matId >= 1.5) {
            float flutter = (sin(t * 3.2 + wp.x * 1.7 + wp.y * 1.4) * 0.048 + cos(t * 2.4 + wp.z * 2.1) * 0.032) * (0.6 + 0.7 * gust) * swayW;
            wp.x += flutter;
            wp.y += flutter * 0.45;
            wp.z -= flutter * 0.62;
        }
    }
    return wp;
}
vec3 computeSkyAir(vec3 rayDir, vec3 sunDir, vec3 zenith, vec3 horizonIn) {
    vec3 rd = safeNorm(rayDir);
    float mu = clamp(dot(rd, sunDir), -1.0, 1.0);
    float y = rd.y + 0.025;
    float fall = sqrt(0.0018 + y * y);
    vec3 azureMid = mix(zenith * 1.25 + vec3(0.04, 0.16, 0.26), vec3(0.20, 0.50, 0.92), 0.55);
    vec3 sunHorizon = horizonIn * vec3(1.06, 0.98, 0.88);
    vec3 antiHorizon = mix(vec3(0.46, 0.62, 0.90), horizonIn * vec3(0.86, 0.88, 0.95), 0.45);
    vec3 horizon = mix(antiHorizon, sunHorizon, smoothstep(-0.35, 0.85, mu));

    float band = exp(-6.0 * fall);
    vec3 upper = mix(zenith, azureMid, exp(-2.2 * max(y, 0.0)));
    vec3 high = mix(upper, horizon, band);
    vec3 low = mix(SKY_BELOW, horizon, exp(-5.0 * fall));
    vec3 air = mix(low, high, smoothstep(-0.08, 0.05, y));

    float a = max(0.0, 1.0 - mu);
    air += SUN_DIRECT * (0.040 * exp(-3.8 * a) + 0.16 * exp(-22.0 * a));
    air += vec3(0.22, 0.16, 0.09) * (exp(-16.0 * abs(y)) * smoothstep(-0.15, 0.9, mu) * 0.26);
    return max(air, vec3(0.0));
}
vec4 hoverCloudCenter(int idx, float timeSec) {
    vec3 base = vec3(-46.0, 17.5, -70.0);
    float rx = 12.8;
    float ph = 0.4;
    if (idx == 1) { base = vec3(48.0, 16.8, -68.0); rx = 12.2; ph = 1.3; }
    else if (idx == 2) { base = vec3(-24.5, 16.0, -62.0); rx = 12.6; ph = 2.2; }
    else if (idx == 3) { base = vec3(27.5, 15.6, -60.0); rx = 12.2; ph = 3.4; }
    else if (idx == 4) { base = vec3(0.8, 11.6, -46.0); rx = 9.2; ph = 4.6; }
    else if (idx == 5) { base = vec3(4.0, 17.2, 60.0); rx = 13.5; ph = 5.5; }
    else if (idx == 6) { base = vec3(-22.0, 24.5, -26.0); rx = 10.0; ph = 6.3; }
    else if (idx == 7) { base = vec3(24.0, 25.5, -20.0); rx = 9.8; ph = 7.2; }
    else if (idx >= 8) { base = vec3(-1.5, 28.0, 8.0); rx = 12.0; ph = 8.1; }
    float dx = sin(timeSec * 0.14 + ph * 1.7) * 0.85;
    float dy = sin(timeSec * 0.32 + ph) * 0.30;
    return vec4(base.x + dx, base.y + dy, base.z, rx);
}
vec3 hoverCloudRadii(int idx) {
    if (idx == 0) return vec3(12.8, 5.9, 8.2);
    if (idx == 1) return vec3(12.2, 5.6, 7.8);
    if (idx == 2) return vec3(12.6, 6.0, 8.4);
    if (idx == 3) return vec3(12.2, 5.8, 8.2);
    if (idx == 4) return vec3(9.2, 4.5, 6.0);
    if (idx == 5) return vec3(13.5, 6.2, 8.8);
    if (idx == 6) return vec3(10.0, 4.2, 7.0);
    if (idx == 7) return vec3(9.8, 4.0, 6.8);
    return vec3(12.0, 4.6, 8.2);
}
float cloudSmax(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / max(k, 1e-4);
    return max(a, b) + h * h * k * 0.25;
}
vec4 evalAerialHaze(float dist, float worldY, vec3 rd, vec3 sunDir, vec3 air) {
    float dEff = max(dist - 38.0, 0.0);
    float aerial = 1.0 - exp(-dEff * 0.0038);
    float mistDist = smoothstep(82.0, 195.0, dist);
    float valleyMist = exp(-max(worldY + 0.4, 0.0) * 0.16) * mistDist * 0.20;
    float hazeAmt = clamp(aerial * 0.72 + valleyMist, 0.0, 0.60);
    float sunDot = clamp(dot(rd, sunDir), 0.0, 1.0);
    float sunGlow = pow(max(sunDot, 1e-5), 3.2) * 0.30;
    vec3 hazeCol = mix(vec3(0.26, 0.50, 0.88), air * 0.98 + vec3(0.04, 0.05, 0.05), sunGlow + 0.16);
    return vec4(hazeCol, hazeAmt);
}
const float BEND_X_MIN = -10.5;
const float BEND_X_SPAN = 21.0;
const float BEND_Z_MIN = -9.5;
const float BEND_Z_SPAN = 18.0;
`;

const GLSL_SHADOW_FUNCS = /* glsl */ `
uniform highp sampler2DShadow uShadowMap;
float sampleSunShadow4(vec3 worldP, vec3 worldN, vec3 sunDir) {
    vec3 l = safeNorm(sunDir);
    vec3 pB = worldP + worldN * 0.08 + l * 0.06;
    vec3 sc = sunLightCoords(pB, l);
    vec2 uv = vec2(sc.x * 0.5 + 0.5, sc.y * 0.5 + 0.5);
    float refZ = clamp(sc.z - 0.0014, 0.0, 1.0);
    float edge = max(abs(uv.x - 0.5), abs(uv.y - 0.5)) * 2.0;
    float borderFade = smoothstep(0.88, 1.0, max(edge, abs(sc.z - 0.5) * 2.0));
    float rad = 2.0 / 2048.0;
    vec2 o0 = vec2(0.707, 0.707) * rad;
    vec2 o1 = vec2(-0.707, 0.707) * rad;
    float sh0 = texture(uShadowMap, vec3(clamp(uv + o0, vec2(0.001), vec2(0.999)), refZ));
    float sh1 = texture(uShadowMap, vec3(clamp(uv - o0, vec2(0.001), vec2(0.999)), refZ));
    float sh2 = texture(uShadowMap, vec3(clamp(uv + o1, vec2(0.001), vec2(0.999)), refZ));
    float sh3 = texture(uShadowMap, vec3(clamp(uv - o1, vec2(0.001), vec2(0.999)), refZ));
    float mapSh = (sh0 + sh1 + sh2 + sh3) * 0.25;
    return mix(mix(0.24, 1.0, mapSh), 1.0, borderFade);
}
float sampleSunShadow12(vec3 worldP, vec3 worldN, vec3 sunDir, vec2 px) {
    vec3 l = safeNorm(sunDir);
    vec3 pB = worldP + worldN * 0.08 + l * 0.06;
    vec3 sc = sunLightCoords(pB, l);
    vec2 uv = vec2(sc.x * 0.5 + 0.5, sc.y * 0.5 + 0.5);
    float refZ = clamp(sc.z - 0.0014, 0.0, 1.0);
    float edge = max(abs(uv.x - 0.5), abs(uv.y - 0.5)) * 2.0;
    float borderFade = smoothstep(0.88, 1.0, max(edge, abs(sc.z - 0.5) * 2.0));
    float rot = ignJitter(px) * 6.2831853;
    float rad = 2.4 / 2048.0;
    float acc = 0.0;
    for (int i = 0; i < 12; i++) {
        float fi = float(i) + 0.5;
        float r = sqrt(fi / 12.0) * rad;
        float ang = fi * 2.39996323 + rot;
        vec2 suv = clamp(uv + vec2(cos(ang), sin(ang)) * r, vec2(0.001), vec2(0.999));
        acc += texture(uShadowMap, vec3(suv, refZ));
    }
    return mix(mix(0.22, 1.0, acc / 12.0), 1.0, borderFade);
}
`;

const GLSL_POINT_LIGHTS = /* glsl */ `
uniform vec4 uLightPosRad[${MAX_POINT_LIGHTS_GL}];
uniform vec4 uLightColInt[${MAX_POINT_LIGHTS_GL}];
uniform int uLightCount;

float evalSunShadow(vec3 worldP, vec3 sunDir) {
    float minSh = 1.0;
    for (int i = 0; i < ${MAX_POINT_LIGHTS_GL}; i++) {
        if (i >= uLightCount) break;
        vec3 oc = uLightPosRad[i].xyz - worldP;
        float t = dot(oc, sunDir);
        if (t > 0.02) {
            float d = length(oc - sunDir * t);
            minSh = min(minSh, smoothstep(0.26, 0.62, d));
        }
    }
    return mix(0.22, 1.0, minSh);
}

vec3 evalPointLightsShadowed(vec3 worldP, vec3 worldN, float upBoost) {
    vec3 acc = vec3(0.0);
    for (int i = 0; i < ${MAX_POINT_LIGHTS_GL}; i++) {
        if (i >= uLightCount) break;
        vec4 pr = uLightPosRad[i];
        vec4 ci = uLightColInt[i];
        vec3 toL = pr.xyz - worldP;
        float rad = max(pr.w, 0.1);
        float d2 = dot(toL, toL);
        if (d2 < rad * rad * 2.4) {
            float dist = sqrt(d2 + 0.06);
            float fall = clamp(1.0 - dist / (rad * 1.32), 0.0, 1.0);
            float att = (fall * fall) / (0.44 + d2 * 1.18);
            vec3 ldir = toL / dist;

            float occ = 1.0;
            for (int j = 0; j < ${MAX_POINT_LIGHTS_GL}; j++) {
                if (j >= uLightCount) break;
                if (j == i) continue;
                vec3 oc = uLightPosRad[j].xyz - worldP;
                float t = dot(oc, ldir);
                if (t > 0.05 && t < dist - 0.18) {
                    float dPerp = length(oc - ldir * t);
                    occ = min(occ, smoothstep(0.22, 0.56, dPerp));
                }
            }
            occ = mix(0.12, 1.0, occ);

            float ndl = clamp(dot(worldN, ldir), 0.0, 1.0);
            float wrap = clamp(ndl * 0.72 + upBoost, 0.0, 1.0);
            acc += pow(max(ci.rgb, vec3(1e-5)), vec3(2.15)) * (ci.w * att * wrap * occ);
        }
    }
    return acc;
}
float evalContactAO(vec2 xz) {
    float ao = 1.0;
    for (int i = 0; i < ${MAX_POINT_LIGHTS_GL}; i++) {
        if (i >= uLightCount) break;
        vec2 d = xz - uLightPosRad[i].xz;
        ao *= mix(0.28, 1.0, smoothstep(0.05, 0.84, dot(d, d)));
    }
    return ao;
}
`;

const GLSL_TONEMAP_FUNCS = /* glsl */ `
float lumaHdr(vec3 c) {
    return dot(max(c, vec3(0.0)), vec3(0.2126, 0.7152, 0.0722));
}
vec3 rgbToYCoCg(vec3 c) {
    return vec3(
        dot(c, vec3(0.25, 0.5, 0.25)),
        dot(c, vec3(0.5, 0.0, -0.5)),
        dot(c, vec3(-0.25, 0.5, -0.25))
    );
}
vec3 ycocgToRgb(vec3 c) {
    return max(vec3(c.x + c.y - c.z, c.x + c.z, c.x - c.y - c.z), vec3(0.0));
}
vec3 agxContrastPoly(vec3 x) {
    vec3 x2 = x * x;
    vec3 x4 = x2 * x2;
    return 15.5 * x4 * x2 - 40.14 * x4 * x + 31.96 * x4 - 6.868 * x2 * x + 0.4298 * x2 + 0.1191 * x - 0.00232;
}
vec3 agxPunchy(vec3 colorIn) {
    const mat3 inset = mat3(
        vec3(0.842479062253094, 0.0423282422610123, 0.0423756549057051),
        vec3(0.0784335999999992, 0.878468636469772, 0.0784336),
        vec3(0.0792237451477643, 0.0791661274605434, 0.879142973793104)
    );
    const mat3 outset = mat3(
        vec3(1.19687900512017, -0.0528968517574562, -0.0529716355144438),
        vec3(-0.0980208811401368, 1.15190312990417, -0.0980434501171241),
        vec3(-0.0990297440797205, -0.0989611768448433, 1.15107367264116)
    );
    vec3 val = max(inset * clamp(colorIn * 1.24, vec3(0.0), vec3(100.0)), vec3(1e-10));
    val = clamp((log2(val) - (-12.47393)) / (4.026069 - (-12.47393)), vec3(0.0), vec3(1.0));
    val = agxContrastPoly(val);
    val = max(outset * val, vec3(0.0));
    float lum = dot(val, vec3(0.2126, 0.7152, 0.0722));
    val = max(mix(vec3(lum), pow(max(val, vec3(1e-5)), vec3(1.18)), 1.28), vec3(0.0));
    return clamp(pow(max(val, vec3(1e-5)), vec3(2.2)), vec3(0.0), vec3(1.0));
}
vec3 acesFilmic(vec3 x) {
    return agxPunchy(x);
}
vec3 linearToSrgb(vec3 c) {
    vec3 cl = max(c, 0.0);
    vec3 lo = cl * 12.92;
    vec3 hi = 1.055 * pow(max(cl, vec3(1e-5)), vec3(1.0 / 2.4)) - 0.055;
    return mix(hi, lo, vec3(lessThanEqual(cl, vec3(0.0031308))));
}
`;

function createWebGL2Renderer(canvas, geometry) {
    let gl = canvas.getContext('webgl2', { antialias: true, alpha: false, depth: true, powerPreference: 'high-performance' });
    if (!gl) {
        gl = canvas.getContext('webgl2');
    }
    if (!gl) {
        return null;
    }

    const extFloat = gl.getExtension('EXT_color_buffer_float');
    const extHalfFloat = gl.getExtension('EXT_color_buffer_half_float');
    const useHdr = Boolean(extFloat || extHalfFloat);
    const hdrInternal = extFloat ? gl.RGBA16F : extHalfFloat ? gl.RGBA16F : gl.RGBA8;
    const hdrType = extFloat || extHalfFloat ? gl.HALF_FLOAT : gl.UNSIGNED_BYTE;
    const hdrLinear = Boolean(extFloat || extHalfFloat || gl.getExtension('OES_texture_half_float_linear'));

    // --- Programs ---
    const skyProg = compileGLProgram(gl, `#version 300 es
        precision highp float;
        out vec2 vNdc;
        void main() {
            vec2 p = gl_VertexID == 0 ? vec2(-1.0, -1.0) : (gl_VertexID == 1 ? vec2(3.0, -1.0) : vec2(-1.0, 3.0));
            vNdc = p;
            gl_Position = vec4(p, 0.99999, 1.0);
        }`,
        `#version 300 es
        precision highp float;
        precision highp sampler3D;
        in vec2 vNdc;
        out vec4 fragColor;
        uniform mat4 uInvVP;
        uniform vec4 uCamPosTime;
        uniform vec4 uSunDirInt;
        uniform vec4 uSkyZenith;
        uniform vec4 uSkyHorizon;
        uniform vec4 uFogCol;
        uniform vec4 uCloudPull;
        uniform sampler3D uCloudCells;
        uniform sampler3D uCloudBake;
        uniform float uDirectOutput;
        uniform float uExposure;
        ${GLSL_COMMON}
        ${GLSL_TONEMAP_FUNCS}
        float hgPhase(float mu, float g) {
            float g2 = g * g;
            float denom = max(1.0 + g2 - 2.0 * g * mu, 0.02);
            return (1.0 - g2) / (4.0 * 3.14159265 * denom * sqrt(denom));
        }
        vec3 cloudCoord(vec3 p) {
            return (p - CLOUD_ORIGIN) / CLOUD_SPAN + vec3(0.5);
        }
        float cloudCellVal(vec4 c) {
            return dot(c.gba, vec3(0.64, 0.265, 0.095)) - 0.485;
        }
        float cloudMask(float d) {
            return smoothstep(-0.018, 0.181, d);
        }
        float cloudBoundary(vec3 p, float d, float time) {
            vec3 scroll = vec3(-time * 0.004, -time * 0.002, time * 0.001);
            vec4 a = textureLod(uCloudCells, p * 0.042 + scroll, 0.0);
            vec4 b = textureLod(uCloudCells, p * 0.112 + (a.gbr - vec3(0.5)) * 0.065 + scroll * 1.65, 0.0);
            float ripple = 0.26 * cloudCellVal(a) + 0.12 * (a.r - 0.5) + 0.16 * cloudCellVal(b);
            return d + ripple * 0.96;
        }
        vec2 intersectAABB(vec3 ro, vec3 rd, vec3 bmin, vec3 bmax) {
            vec3 safeRd = vec3(
                abs(rd.x) < 1e-6 ? (rd.x < 0.0 ? -1e-6 : 1e-6) : rd.x,
                abs(rd.y) < 1e-6 ? (rd.y < 0.0 ? -1e-6 : 1e-6) : rd.y,
                abs(rd.z) < 1e-6 ? (rd.z < 0.0 ? -1e-6 : 1e-6) : rd.z
            );
            vec3 invRd = 1.0 / safeRd;
            vec3 t0 = (bmin - ro) * invRd;
            vec3 t1 = (bmax - ro) * invRd;
            vec3 tlo = min(t0, t1);
            vec3 thi = max(t0, t1);
            return vec2(max(0.0, max(tlo.x, max(tlo.y, tlo.z))), min(thi.x, min(thi.y, thi.z)));
        }
        void main() {
            vec4 wf = uInvVP * vec4(vNdc, 1.0, 1.0);
            vec3 ro = uCamPosTime.xyz;
            vec3 rd = safeNorm(wf.xyz / max(wf.w, 1e-5) - ro);
            float time = uCamPosTime.w;
            vec3 sunDir = safeNorm(uSunDirInt.xyz);
            float mu = clamp(dot(rd, sunDir), -1.0, 1.0);
            float a = max(0.0, 1.0 - mu);

            vec3 air = computeSkyAir(rd, sunDir, uSkyZenith.rgb, uSkyHorizon.rgb);
            vec3 sky = air;
            vec3 skyAmb = uFogCol.rgb;

            if (rd.y > -0.02 && mu > 0.35) {
                float az = atan(rd.x - sunDir.x * 0.45, max(rd.y + 0.08, 0.05));
                float shafts = pow(max(0.5 + 0.5 * sin(az * 13.0 + time * 0.06), 0.0), 4.0)
                             * pow(max(0.5 + 0.5 * cos(az * 7.0 - 0.8), 0.0), 2.0);
                float fanEnv = exp(-5.2 * a) * smoothstep(-0.02, 0.14, rd.y) * (1.0 - smoothstep(0.32, 0.85, rd.y));
                sky += SUN_DIRECT * (shafts * fanEnv * 0.065);
            }

            if (rd.y > 0.025) {
                float tDome = 1.0 / (rd.y + 0.16);
                vec3 dUv = vec3(rd.x * tDome * 0.24 - time * 0.0028, rd.z * tDome * 0.18 + time * 0.0008, 0.34);
                vec4 c0 = textureLod(uCloudCells, dUv, 0.0);
                vec4 c1 = textureLod(uCloudCells, dUv * 2.35 + (c0.gbr - vec3(0.5)) * 0.18, 0.0);
                float deckRaw = c0.r * 0.56 + cloudCellVal(c0) * 0.24 + c1.r * 0.28 + 0.10;
                float deckCov = smoothstep(0.52, 0.84, deckRaw) * smoothstep(0.025, 0.20, rd.y);
                vec3 sunUv = dUv + vec3(sunDir.x * 0.075, sunDir.z * 0.075, 0.0);
                vec4 cs = textureLod(uCloudCells, sunUv, 0.0);
                float sunLit = clamp(1.0 - smoothstep(0.42, 0.82, cs.r * 0.72 + c0.g * 0.28) * 0.78, 0.22, 1.0);
                vec3 dWarm = vec3(1.02, 0.98, 0.93) * (0.78 + 0.22 * smoothstep(-0.1, 0.88, mu)) + SUN_DIRECT * (0.14 * sunLit);
                vec3 dCool = vec3(0.54, 0.69, 0.92) * (0.78 + 0.22 * rd.y);
                vec3 deckCol = mix(dCool, dWarm, clamp(sunLit * 0.82 + smoothstep(0.05, 0.92, mu) * 0.24, 0.0, 1.0));
                sky = mix(sky, deckCol, deckCov * (0.04 + 0.05 * smoothstep(0.32, 0.82, rd.y)));

                float invY = 1.0 / (max(rd.y, 0.0) + 0.18);
                vec3 cUv = vec3(rd.x * invY * 0.36 - time * 0.0020, rd.z * invY * 0.24, 0.18);
                vec4 va0 = textureLod(uCloudCells, cUv, 0.0);
                vec4 va1 = textureLod(uCloudCells, cUv * 2.5 + (va0.rga - vec3(0.5)) * 0.18, 0.0);
                float cirrus = smoothstep(0.52, 0.84, va0.r * 0.58 + va1.r * 0.42) * smoothstep(0.04, 0.18, rd.y) * exp(-1.5 * max(rd.y - 0.30, 0.0));
                vec3 cTint = mix(vec3(0.76, 0.86, 0.98), SUN_DIRECT * 0.34 + vec3(0.52, 0.50, 0.48), smoothstep(0.10, 0.92, mu));
                sky += cTint * (cirrus * 0.14);
            }

            float rimEnv = exp(-24.0 * abs(rd.y - 0.05));
            if (rimEnv > 0.02 && rd.y > -0.01 && rd.y < 0.12) {
                float rAng = atan(rd.x, rd.z);
                float rn = gradNoise2(vec2(rAng * 4.5 + time * 0.005, rd.y * 14.0)) * 0.65
                         + gradNoise2(vec2(rAng * 10.5 - time * 0.004, rd.y * 26.0)) * 0.35;
                float rimCov = smoothstep(0.52, 0.80, rn) * rimEnv * smoothstep(-0.01, 0.04, rd.y);
                vec3 rimCol = mix(skyAmb * 0.72 + vec3(0.58, 0.64, 0.74), vec3(0.98, 0.94, 0.88), smoothstep(-0.2, 0.85, mu));
                sky = mix(sky, rimCol, rimCov * 0.34);
            }

            sky += SUN_DIRECT * (0.34 * exp(-130.0 * a) + 1.35 * exp(-1100.0 * a));
            float disk = smoothstep(0.99945, 0.99982, mu);
            sky += SUN_DIRECT * (14.0 * disk);

            float bakeRef = textureLod(uCloudBake, vec3(0.5, 0.5, 0.5), 0.0).r * 0.0;
            sky = max(sky + vec3(bakeRef), vec3(0.0));
            if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(sky * uExposure)), 1.0);
            else fragColor = vec4(sky, 0.0);
        }`, 'sky');

    const lowCloudProg = compileGLProgram(gl, `#version 300 es
        precision highp float;
        uniform mat4 uVP;
        uniform mat4 uInvVP;
        uniform vec4 uCamPosTime;
        uniform vec4 uCloudPull;
        out vec3 vWorldP;
        out vec4 vCenterR;
        flat out int vCloudIdx;
        ${GLSL_COMMON}
        void main() {
            int iid = gl_InstanceID;
            int vid = gl_VertexID;
            float t = uCamPosTime.w;
            vec3 camP = uCamPosTime.xyz;
            bool isRecoil = uCloudPull.w >= 20.5;
            bool hasTether = uCloudPull.w > 1.005 && !isRecoil;
            int activeIdx = hasTether ? int(clamp(floor((uCloudPull.w - 1.0) * 0.5), 0.0, 8.0)) : 99;
            int recoilIdx = isRecoil ? int(clamp(floor((uCloudPull.w - 21.0) * 0.5), 0.0, 8.0)) : 99;
            float recoilT = isRecoil ? clamp(uCloudPull.w - (21.0 + float(recoilIdx) * 2.0), 0.0, 1.0) : 0.0;
            vec2 q = vid == 0 ? vec2(-1.0, -1.0) : (vid == 1 ? vec2(1.0, -1.0) : (vid == 2 ? vec2(-1.0, 1.0) : (vid == 3 ? vec2(1.0, -1.0) : (vid == 4 ? vec2(1.0, 1.0) : vec2(-1.0, 1.0)))));
            if (iid < 9) {
                if (hasTether && iid == activeIdx) {
                    gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
                    vWorldP = vec3(0.0);
                    vCenterR = vec4(0.0);
                    vCloudIdx = iid;
                    return;
                }
                vec3 c = hoverCloudCenter(iid, t).xyz;
                vec3 rads = hoverCloudRadii(iid);
                if (isRecoil && iid == recoilIdx) {
                    float el = 1.0 - recoilT;
                    float bounce = sin(el * 16.0) * exp(-el * 3.8);
                    c.y += bounce * 1.45;
                    rads = vec3(rads.x * (1.0 - bounce * 0.07), rads.y * (1.0 + bounce * 0.14), rads.z * (1.0 - bounce * 0.07));
                }
                vec3 camFwd = safeNorm(camP - c);
                vec3 camRight = safeNorm(cross(vec3(0.0, 1.0, 0.0), camFwd));
                vec3 camUp = safeNorm(cross(camFwd, camRight));
                vec3 wp = c + camRight * (q.x * rads.x * 1.56) + camUp * (q.y * rads.y * 1.72);
                gl_Position = clipZoToGl(uVP * vec4(wp, 1.0));
                vWorldP = wp;
                vCenterR = vec4(c, float(iid));
                vCloudIdx = iid;
                return;
            }
            bool showPuff = (uCloudPull.w > 0.01 && uCloudPull.w <= 1.005) || (isRecoil && uCloudPull.y > -50.0);
            if (!hasTether && !showPuff) {
                gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
                vWorldP = vec3(0.0);
                vCenterR = vec4(0.0);
                vCloudIdx = 9;
                return;
            }
            if (hasTether) {
                vec3 anchorC = hoverCloudCenter(activeIdx, t).xyz;
                vec3 anchorR = hoverCloudRadii(activeIdx);
                vec3 bMin = min(anchorC - anchorR * vec3(1.56, 1.62, 1.56), uCloudPull.xyz - vec3(3.2));
                vec3 bMax = max(anchorC + anchorR * vec3(1.56, 1.62, 1.56), uCloudPull.xyz + vec3(3.2));
                vec2 ndcMin = vec2(1.0);
                vec2 ndcMax = vec2(-1.0);
                bool anyBehind = false;
                for (int ci = 0; ci < 8; ci++) {
                    vec3 corner = vec3(
                        (ci & 1) != 0 ? bMax.x : bMin.x,
                        (ci & 2) != 0 ? bMax.y : bMin.y,
                        (ci & 4) != 0 ? bMax.z : bMin.z
                    );
                    vec4 cl = uVP * vec4(corner, 1.0);
                    if (cl.w <= 0.1) anyBehind = true;
                    else {
                        vec2 pn = cl.xy / cl.w;
                        ndcMin = min(ndcMin, pn);
                        ndcMax = max(ndcMax, pn);
                    }
                }
                if (anyBehind) { ndcMin = vec2(-1.0); ndcMax = vec2(1.0); }
                else {
                    ndcMin = clamp(ndcMin - vec2(0.02), -1.0, 1.0);
                    ndcMax = clamp(ndcMax + vec2(0.02), -1.0, 1.0);
                }
                vec2 ndcXy = mix(ndcMin, ndcMax, q * 0.5 + 0.5);
                vec3 toCamTip = safeNorm(camP - uCloudPull.xyz);
                vec4 tipCl = uVP * vec4(uCloudPull.xyz + toCamTip * 1.4, 1.0);
                float ndcZ = clamp(tipCl.z / max(tipCl.w, 1e-4), 0.0, 0.9998);
                vec4 wf = uInvVP * vec4(ndcXy, 1.0, 1.0);
                gl_Position = vec4(ndcXy, ndcZ * 2.0 - 1.0, 1.0);
                vWorldP = wf.xyz / max(wf.w, 1e-5);
                vCenterR = vec4(anchorC, uCloudPull.w);
                vCloudIdx = 9;
                return;
            }
            float puffHalf = isRecoil ? 2.5 : 2.2;
            vec3 camFwd = safeNorm(camP - uCloudPull.xyz);
            vec3 camRight = safeNorm(cross(vec3(0.0, 1.0, 0.0), camFwd));
            vec3 camUp = safeNorm(cross(camFwd, camRight));
            vec3 wp = uCloudPull.xyz + camRight * (q.x * puffHalf) + camUp * (q.y * puffHalf);
            gl_Position = clipZoToGl(uVP * vec4(wp, 1.0));
            vWorldP = wp;
            vCenterR = vec4(uCloudPull.xyz, uCloudPull.w);
            vCloudIdx = 9;
        }`,
        `#version 300 es
        precision highp float;
        precision highp sampler3D;
        in vec3 vWorldP;
        in vec4 vCenterR;
        flat in int vCloudIdx;
        out vec4 fragColor;
        uniform vec4 uCamPosTime;
        uniform vec4 uSunDirInt;
        uniform vec4 uSkyZenith;
        uniform vec4 uSkyHorizon;
        uniform vec4 uFogCol;
        uniform vec4 uCloudPull;
        uniform sampler3D uCloudCells;
        uniform float uDirectOutput;
        uniform float uExposure;
        ${GLSL_COMMON}
        ${GLSL_TONEMAP_FUNCS}
        float hgPhase(float mu, float g) {
            float g2 = g * g;
            float denom = max(1.0 + g2 - 2.0 * g * mu, 0.02);
            return (1.0 - g2) / (4.0 * 3.14159265 * denom * sqrt(denom));
        }
        float cloudCellVal(vec4 c) {
            return dot(c.gba, vec3(0.64, 0.265, 0.095)) - 0.485;
        }
        vec2 intersectSphere(vec3 ro, vec3 rd, vec3 c, float r) {
            vec3 oc = ro - c;
            float b = dot(oc, rd);
            float cq = dot(oc, oc) - r * r;
            float disc = b * b - cq;
            if (disc <= 0.0) return vec2(1e9, -1e9);
            float sq = sqrt(disc);
            return vec2(-b - sq, -b + sq);
        }
        vec2 intersectCapsule(vec3 ro, vec3 rd, vec3 pa, vec3 pb, float r) {
            vec2 iv = intersectSphere(ro, rd, pa, r);
            vec2 sb = intersectSphere(ro, rd, pb, r);
            iv = vec2(min(iv.x, sb.x), max(iv.y, sb.y));
            vec3 ba = pb - pa;
            vec3 oa = ro - pa;
            float baba = max(dot(ba, ba), 1e-4);
            float bard = dot(ba, rd);
            float baoa = dot(ba, oa);
            float rdoa = dot(rd, oa);
            float oaoa = dot(oa, oa);
            float a = baba - bard * bard;
            if (a > 1e-4) {
                float b = baba * rdoa - baoa * bard;
                float cq = baba * oaoa - baoa * baoa - r * r * baba;
                float disc = b * b - a * cq;
                if (disc >= 0.0) {
                    float sq = sqrt(disc);
                    float tlo = (-b - sq) / a;
                    float thi = (-b + sq) / a;
                    if (abs(bard) > 1e-4) {
                        float ty0 = -baoa / bard;
                        float ty1 = (baba - baoa) / bard;
                        tlo = max(tlo, min(ty0, ty1));
                        thi = min(thi, max(ty0, ty1));
                    } else if (baoa < 0.0 || baoa > baba) thi = -1e9;
                    if (thi > tlo) iv = vec2(min(iv.x, tlo), max(iv.y, thi));
                }
            }
            return vec2(max(0.0, iv.x), iv.y);
        }
        float evalLowPuffSdf(vec3 p, vec3 c, vec3 rads, int idx, vec3 pullTip, float pullAmt) {
            vec3 q = (p - c) / rads;
            if (pullAmt > 0.001) {
                float belly = smoothstep(0.35, -0.82, q.y) * smoothstep(1.35, 0.0, length(q.xz));
                vec3 tug = clamp((pullTip - c) * vec3(0.10, 0.14, 0.10), vec3(-0.34), vec3(0.34));
                q -= tug * (belly * pullAmt);
            }
            float fi = float(idx);
            float s1 = sin(fi * 2.15 + 0.5);
            float s2 = cos(fi * 1.63);
            float d0 = 0.98 - length((q - vec3(0.0, -0.26, 0.0)) * vec3(0.84, 1.54, 0.98));
            float d1 = 0.92 - length((q - vec3(s1 * 0.14, 0.24, 0.04)) * vec3(1.18, 1.02, 1.12));
            float d2 = 0.82 - length((q - vec3(s2 * 0.42, 0.30 + s1 * 0.08, -0.06)) * vec3(1.32, 1.10, 1.22));
            float d3 = 0.80 - length((q - vec3(-0.56 - s1 * 0.10, -0.06, 0.08)) * vec3(1.28, 1.26, 1.18));
            float d4 = 0.78 - length((q - vec3(0.58 + s2 * 0.08, -0.08, -0.06)) * vec3(1.30, 1.28, 1.22));
            float d5 = 0.68 - length((q - vec3(-s2 * 0.80, -0.20, -0.10)) * vec3(1.38, 1.56, 1.32));
            float d6 = 0.74 - length((q - vec3(-0.18 + s2 * 0.14, 0.48, -0.08)) * vec3(1.42, 1.20, 1.34));
            float d7 = 0.66 - length((q - vec3(0.76 - s1 * 0.08, -0.22, 0.12)) * vec3(1.44, 1.60, 1.36));
            float gBase = cloudSmax(d0, cloudSmax(d3, d4, 0.24), 0.26);
            float gTop = cloudSmax(d1, cloudSmax(d2, d6, 0.26), 0.28);
            float gWings = cloudSmax(d5, d7, 0.20);
            return cloudSmax(cloudSmax(gBase, gTop, 0.28), gWings, 0.24);
        }
        float evalCumulusCarve(vec3 p, vec3 c, vec3 rads, int idx, float t) {
            float fi = float(idx);
            vec3 scP = (p - c) / max(rads.y, 1.0) * 0.42;
            vec3 drift = vec3(-t * 0.012 + fi * 1.93, -t * 0.004, fi * 0.71);
            vec4 n1 = textureLod(uCloudCells, scP + drift, 0.0);
            vec4 n2 = textureLod(uCloudCells, scP * 2.66 + (n1.gbr - vec3(0.5)) * 0.14 + drift * 1.5, 0.0);
            vec4 n3 = textureLod(uCloudCells, scP * 5.83 + (n2.rbg - vec3(0.5)) * 0.10 - drift * 2.1, 0.0);
            return 0.40 * cloudCellVal(n1) + 0.18 * (n1.r - 0.5) + 0.28 * cloudCellVal(n2) + 0.16 * cloudCellVal(n3);
        }
        float evalLowPuffDensity(vec3 p, vec3 c, vec3 rads, int idx, float t) {
            float qY = (p.y - c.y) / max(rads.y, 0.5);
            float d = evalLowPuffSdf(p, c, rads, idx, c, 0.0);
            if (d < -0.34) return 0.0;
            float billow = evalCumulusCarve(p, c, rads, idx, t);
            float flatBase = smoothstep(-0.56, -0.06, qY);
            float env = smoothstep(-0.32, 0.20, d);
            return smoothstep(0.08, 0.28, (d + billow * 1.05 * env) * (0.52 + 0.48 * flatBase));
        }
        float evalFusedDragDensity(vec3 p, vec3 parentC, vec3 rads, int idx, vec3 anchor, vec3 tip, float morph, float t) {
            float pullAmt = smoothstep(0.02, 0.65, morph);
            float dParent = evalLowPuffSdf(p, parentC, rads, idx, tip, pullAmt);
            float zScale = clamp((-tip.z) / 14.0, 1.0, 2.5);
            float puffR = mix(0.68, 1.15, morph) * mix(1.0, zScale, smoothstep(0.32, 0.95, morph));
            vec3 qp = (p - tip) / puffR;
            float l0 = 0.94 - length(qp * vec3(0.94, 1.08, 1.0));
            float l1 = 0.80 - length((qp - vec3(-0.36, 0.16, 0.08)) * vec3(1.16, 1.14, 1.14));
            float l2 = 0.78 - length((qp - vec3(0.34, 0.12, -0.06)) * vec3(1.16, 1.16, 1.14));
            float dPuff = cloudSmax(l0, cloudSmax(l1, l2, 0.24), 0.26);

            vec3 seg = tip - anchor;
            float segLen = length(seg);
            float h = clamp(dot(p - anchor, seg) / max(dot(seg, seg), 0.1), 0.0, 1.0);
            float arch = sin(h * 3.14159);
            float swayAmp = 0.22 * mix(1.0, 2.2, smoothstep(4.0, 32.0, segLen));
            vec3 spine = anchor + seg * h + vec3(sin(h * 4.6 + t * 2.1) * swayAmp, arch * 0.34 * pullAmt, cos(h * 3.8 - t * 1.7) * swayAmp * 0.72) * arch;
            float waist = 1.0 - arch * 0.52 * smoothstep(0.18, 0.56, morph);
            float neckVis = smoothstep(0.05, 0.38, morph);
            float rNeck = (mix(rads.y * 0.74, max(puffR * 0.52, 0.44), pow(max(h, 1e-4), 0.76)) * waist) * (0.50 + 0.50 * neckVis);
            float dStrand = (1.0 - length(p - spine) / max(rNeck, 0.14)) - (1.0 - neckVis) * 1.5;

            vec3 perpA = safeNorm(cross(seg, vec3(0.0, 1.0, 0.0)));
            vec3 perpB = safeNorm(cross(seg, perpA));
            float dKnots = -2.0;
            float hs[4] = float[4](0.22, 0.44, 0.66, 0.84);
            for (int ki = 0; ki < 4; ki++) {
                float kh = hs[ki];
                float fk = float(ki);
                float kArch = sin(kh * 3.14159);
                vec3 kSway = vec3(sin(kh * 4.6 + t * 2.1) * swayAmp, kArch * 0.34 * pullAmt, cos(kh * 3.8 - t * 1.7) * swayAmp * 0.72) * kArch;
                vec3 kOff = perpA * (sin(fk * 2.7 + t * 1.5) * 0.34 * kArch) + perpB * (cos(fk * 3.1 - t * 1.2) * 0.24 * kArch);
                vec3 kc = anchor + seg * kh + kSway + kOff;
                float kr = max(mix(rads.y * 0.42, puffR * 0.72, kh) * (0.72 + 0.28 * sin(fk * 1.9 + t * 2.6)) * waist, 0.32);
                float dk = (1.0 - length(p - kc) / kr) - (1.0 - neckVis) * 1.5;
                dKnots = cloudSmax(dKnots, dk, 0.38);
            }

            float dWisps = -2.0;
            float wispVis = smoothstep(0.18, 0.55, morph);
            for (int wi = 0; wi < 3; wi++) {
                float fw = float(wi);
                float wh = 0.30 + fw * 0.21;
                float wSide = ((wi & 1) == 0) ? 1.0 : -1.0;
                vec3 wc = anchor + seg * wh
                    + perpA * (wSide * (1.15 + 0.55 * fw) * (0.65 + 0.35 * sin(t * 1.9 + fw * 2.1)))
                    + vec3(0.0, 0.35 + sin(t * 2.3 + fw * 3.0) * 0.28, 0.0);
                float wr = max(0.38 + 0.16 * fw, 0.30) * wispVis;
                float dw = (1.0 - length(p - wc) / max(wr, 0.08)) - (1.0 - wispVis) * 1.6;
                dWisps = max(dWisps, dw);
            }

            float dNeck = cloudSmax(dStrand, dKnots, 0.38);
            float dTip = cloudSmax(dNeck, dPuff, 0.50);
            float dMain = cloudSmax(dParent, dTip, 0.72);
            float d = max(dMain, dWisps);
            if (d < -0.34) return 0.0;
            float billow = evalCumulusCarve(p, parentC, rads, idx, t);
            float qY = (p.y - parentC.y) / max(rads.y, 0.5);
            float tetherOverride = smoothstep(-0.35, 0.18, max(dTip, dWisps));
            float flatBase = mix(smoothstep(-0.56, -0.06, qY), 1.0, max(tetherOverride, smoothstep(0.15, 0.55, h)));
            float carveGain = mix(1.02, 1.28, clamp(tetherOverride, 0.0, 1.0));
            float env = smoothstep(-0.32, 0.20, d);
            return smoothstep(0.08, 0.28, (d + billow * carveGain * env) * (0.52 + 0.48 * flatBase));
        }
        float evalWoolPuffDensity(vec3 p, vec3 tip, float puffR, float vis, float t) {
            vec3 q = (p - tip) / max(puffR, 0.25);
            float l0 = 0.96 - length(q * vec3(0.94, 1.06, 0.98));
            float l1 = 0.82 - length((q - vec3(-0.38, 0.14, 0.08)) * vec3(1.14, 1.12, 1.12));
            float l2 = 0.80 - length((q - vec3(0.36, 0.10, -0.08)) * vec3(1.14, 1.14, 1.12));
            float l3 = 0.72 - length((q - vec3(0.02, 0.36, 0.04)) * vec3(1.24, 1.18, 1.20));
            float d = cloudSmax(cloudSmax(l0, l1, 0.24), cloudSmax(l2, l3, 0.24), 0.22);
            if (d < -0.28 || vis <= 0.005) return 0.0;
            vec3 sc = p * (0.55 / max(puffR, 0.80));
            vec4 n1 = textureLod(uCloudCells, sc + vec3(-t * 0.03, t * 0.06, 0.0), 0.0);
            vec4 n2 = textureLod(uCloudCells, sc * 2.35 + (n1.gbr - vec3(0.5)) * 0.14, 0.0);
            vec4 n3 = textureLod(uCloudCells, sc * 4.8 + (n2.rbg - vec3(0.5)) * 0.10, 0.0);
            float erode = 0.38 * cloudCellVal(n1) + 0.16 * (n1.r - 0.5) + 0.26 * cloudCellVal(n2) + 0.14 * cloudCellVal(n3);
            float env = smoothstep(-0.26, 0.18, d);
            return smoothstep(0.08, 0.34, d + erode * 0.92 * env) * vis;
        }
        void main() {
            vec3 ro = uCamPosTime.xyz;
            vec3 rd = safeNorm(vWorldP - ro);
            float t = uCamPosTime.w;
            vec3 sunDir = safeNorm(uSunDirInt.xyz);
            float mu = clamp(dot(rd, sunDir), -1.0, 1.0);
            vec3 skyAmb = uFogCol.rgb;
            float phase = 0.20 + 0.40 * hgPhase(mu, 0.78) + 0.24 * hgPhase(mu, 0.42) + 0.14 * hgPhase(mu, -0.25);

            bool isInst9 = vCloudIdx >= 9;
            float pullW = uCloudPull.w;
            vec3 tip = uCloudPull.xyz;
            bool isRecoil = pullW >= 20.5;
            bool hasTether = pullW > 1.005 && !isRecoil;
            int activeIdx = int(clamp(floor((pullW - 1.0) * 0.5), 0.0, 8.0));
            int recoilIdx = int(clamp(floor((pullW - 21.0) * 0.5), 0.0, 8.0));
            float recoilT = isRecoil ? clamp(pullW - (21.0 + float(recoilIdx) * 2.0), 0.0, 1.0) : 0.0;
            float morph = hasTether ? clamp(pullW - (1.0 + float(activeIdx) * 2.0), 0.0, 1.0) : (isRecoil ? clamp(0.45 + 0.35 * recoilT, 0.2, 0.95) : clamp(pullW, 0.0, 1.0));

            vec3 c = vCenterR.xyz;
            vec3 rads = vec3(1.0);
            vec3 anchor = c;
            float t0 = 0.0, t1 = 0.0;
            float zScale = clamp((-tip.z) / 14.0, 1.0, 2.5);
            float puffR = isRecoil ? mix(0.48, 1.15, smoothstep(0.05, 0.95, recoilT)) : (mix(0.68, 1.12, morph) * mix(1.0, zScale, smoothstep(0.32, 0.95, morph)));
            float puffVis = isRecoil ? smoothstep(0.08, 0.65, recoilT) : smoothstep(0.02, 0.28, morph);

            if (!isInst9) {
                rads = hoverCloudRadii(vCloudIdx);
                if (isRecoil && vCloudIdx == recoilIdx) {
                    float el = 1.0 - recoilT;
                    float bounce = sin(el * 16.0) * exp(-el * 3.8);
                    rads = vec3(rads.x * (1.0 - bounce * 0.07), rads.y * (1.0 + bounce * 0.14), rads.z * (1.0 - bounce * 0.07));
                }
                vec3 boxR = rads * 1.56;
                vec3 oc = (ro - c) / boxR;
                vec3 dv = rd / boxR;
                float aQ = max(dot(dv, dv), 1e-6);
                float bQ = dot(oc, dv);
                float cQ = dot(oc, oc) - 1.0;
                float disc = bQ * bQ - aQ * cQ;
                if (disc <= 0.0) discard;
                float sD = sqrt(disc);
                t0 = max(0.0, (-bQ - sD) / aQ);
                t1 = (-bQ + sD) / aQ;
            } else if (hasTether) {
                rads = hoverCloudRadii(activeIdx);
                anchor = c + vec3(0.0, -rads.y * 0.12, rads.z * 0.18);
                vec3 boxR = rads * 1.58;
                vec3 oc = (ro - c) / boxR;
                vec3 dv = rd / boxR;
                float aQ = max(dot(dv, dv), 1e-6);
                float bQ = dot(oc, dv);
                float cQ = dot(oc, oc) - 1.0;
                float disc = bQ * bQ - aQ * cQ;
                vec2 iv = vec2(1e9, -1e9);
                if (disc > 0.0) { float sD = sqrt(disc); iv = vec2(max(0.0, (-bQ - sD) / aQ), (-bQ + sD) / aQ); }
                vec2 cap = intersectCapsule(ro, rd, anchor, tip, max(rads.y * 0.72, 2.8));
                if (cap.y > cap.x) iv = (iv.y > iv.x) ? vec2(min(iv.x, cap.x), max(iv.y, cap.y)) : cap;
                vec2 sph = intersectSphere(ro, rd, tip, puffR * 1.75);
                if (sph.y > sph.x) {
                    vec2 sCl = vec2(max(0.0, sph.x), sph.y);
                    iv = (iv.y > iv.x) ? vec2(min(iv.x, sCl.x), max(iv.y, sCl.y)) : sCl;
                }
                t0 = max(0.0, iv.x);
                t1 = iv.y;
            } else {
                if (puffVis <= 0.005 || (isRecoil && tip.y <= -50.0)) discard;
                vec2 sph = intersectSphere(ro, rd, tip, puffR * 1.75);
                t0 = max(0.0, sph.x);
                t1 = sph.y;
            }
            if (t1 <= t0 + 0.01) discard;

            bool useAdaptive = isInst9 && hasTether;
            float fixedDs = clamp((t1 - t0) / 34.0, 0.22, 1.05);
            float tempJit = fract(ignJitter(gl_FragCoord.xy) + fract(t * 37.18033989));
            float marchT = t0 + tempJit * (useAdaptive ? clamp(0.060 * t0, 0.15, 1.45) : fixedDs);
            float trans = 1.0;
            vec3 lightAcc = vec3(0.0);
            float firstT = 0.0;
            int maxSteps = useAdaptive ? 64 : 40;
            float tapR = (isInst9 && !hasTether) ? max(puffR, 0.90) : max(rads.y, 1.0);

            for (int i = 0; i < 64; i++) {
                if (i >= maxSteps || marchT >= t1 || trans < 0.015) break;
                float ds = useAdaptive ? clamp(0.060 * marchT, 0.15, 1.45) : fixedDs;
                vec3 p = ro + rd * marchT;
                float dens = !isInst9 ? evalLowPuffDensity(p, c, rads, vCloudIdx, t)
                    : (hasTether ? evalFusedDragDensity(p, c, rads, activeIdx, anchor, tip, morph, t)
                                 : evalWoolPuffDensity(p, tip, puffR, puffVis, t));
                float hNorm;
                if (!isInst9) {
                    hNorm = clamp((p.y - c.y) / max(rads.y, 0.5) * 0.5 + 0.5, 0.0, 1.0);
                } else if (hasTether) {
                    float hParent = clamp((p.y - c.y) / max(rads.y, 0.5) * 0.5 + 0.5, 0.0, 1.0);
                    float hTip = clamp((p.y - tip.y) / max(puffR, 0.5) * 0.5 + 0.5, 0.0, 1.0);
                    float hSeg = clamp(dot(p - anchor, tip - anchor) / max(dot(tip - anchor, tip - anchor), 0.1), 0.0, 1.0);
                    hNorm = mix(hParent, hTip, smoothstep(0.22, 0.78, hSeg));
                } else {
                    hNorm = clamp((p.y - tip.y) / max(puffR, 0.5) * 0.5 + 0.5, 0.0, 1.0);
                }
                if (dens > 0.008) {
                    float s0, s1, s2, s3;
                    if (!isInst9) {
                        s0 = evalLowPuffDensity(p + sunDir * (0.14 * tapR), c, rads, vCloudIdx, t);
                        s1 = evalLowPuffDensity(p + sunDir * (0.42 * tapR), c, rads, vCloudIdx, t);
                        s2 = evalLowPuffDensity(p + sunDir * (0.90 * tapR), c, rads, vCloudIdx, t);
                        s3 = evalLowPuffDensity(p + sunDir * (1.65 * tapR), c, rads, vCloudIdx, t);
                    } else if (hasTether) {
                        s0 = evalFusedDragDensity(p + sunDir * (0.14 * tapR), c, rads, activeIdx, anchor, tip, morph, t);
                        s1 = evalFusedDragDensity(p + sunDir * (0.42 * tapR), c, rads, activeIdx, anchor, tip, morph, t);
                        s2 = evalFusedDragDensity(p + sunDir * (0.90 * tapR), c, rads, activeIdx, anchor, tip, morph, t);
                        s3 = evalFusedDragDensity(p + sunDir * (1.65 * tapR), c, rads, activeIdx, anchor, tip, morph, t);
                    } else {
                        s0 = evalWoolPuffDensity(p + sunDir * (0.18 * tapR), tip, puffR, puffVis, t);
                        s1 = evalWoolPuffDensity(p + sunDir * (0.48 * tapR), tip, puffR, puffVis, t);
                        s2 = evalWoolPuffDensity(p + sunDir * (0.92 * tapR), tip, puffR, puffVis, t);
                        s3 = evalWoolPuffDensity(p + sunDir * (1.50 * tapR), tip, puffR, puffVis, t);
                    }
                    float heightOcc = mix(0.42, 1.0, smoothstep(0.06, 0.78, hNorm));
                    float tau = (dens * 0.24 + s0 * 0.78 + s1 * 1.32 + s2 * 1.65 + s3 * 1.35) * 2.15;
                    float scatter = 0.0;
                    float aMs = 1.0;
                    float bMs = 1.0;
                    float cMs = 1.0;
                    for (int ms = 0; ms < 4; ms++) {
                        float pN = mix(0.25, hgPhase(mu, 0.78 * cMs) * 0.68 + hgPhase(mu, -0.28 * cMs) * 0.32, 0.72);
                        scatter += aMs * exp(-tau * bMs) * pN;
                        aMs *= 0.54;
                        bMs *= 0.46;
                        cMs *= 0.52;
                    }
                    float powder = (1.0 - exp(-dens * 4.2)) * (0.50 + 0.50 * heightOcc);
                    vec3 deepBelly = vec3(0.34, 0.48, 0.74);
                    vec3 midSky = mix(vec3(0.58, 0.74, 0.96), skyAmb + vec3(0.24, 0.22, 0.14), 0.35);
                    vec3 meadowUp = vec3(0.12, 0.16, 0.08) * ((1.0 - hNorm) * (1.0 - hNorm));
                    vec3 fill = (mix(deepBelly, midSky, smoothstep(0.08, 0.85, hNorm)) + meadowUp) * (0.62 + 0.38 * exp(-dens * 1.1));
                    vec3 cCol = SUN_DIRECT * (scatter * (0.54 + 0.24 * powder) * heightOcc + (phase * 0.18 * exp(-tau * 1.10))) + fill * 0.92;
                    if (isInst9) {
                        float coreD = length(p - tip) / max(puffR, 0.25);
                        float condenseGlow = exp(-coreD * coreD * 2.6) * smoothstep(0.88, 0.32, morph) * smoothstep(0.04, 0.24, morph);
                        cCol += vec3(1.15, 0.94, 0.72) * (condenseGlow * 0.40);
                    }
                    float ext = (isInst9 && !hasTether) ? 3.8 : (4.8 / max(rads.y * 0.38, 0.65));
                    float w = trans * (1.0 - exp(-dens * ds * ext));
                    firstT += w * marchT;
                    lightAcc += w * cCol;
                    trans -= w;
                }
                marchT += ds;
            }
            float alpha = 1.0 - trans;
            if (alpha < 0.006) discard;
            float avgT = firstT / max(alpha, 1e-4);
            vec3 air = computeSkyAir(rd, sunDir, uSkyZenith.rgb, uSkyHorizon.rgb);
            float haze = (1.0 - exp(-max(avgT - 22.0, 0.0) * 0.0024)) * 0.38;
            vec3 rgb = max(mix(lightAcc, air * alpha, haze), vec3(0.0));
            if (uDirectOutput > 0.5) {
                vec3 mapped = linearToSrgb(acesFilmic((rgb / max(alpha, 1e-4)) * uExposure));
                fragColor = vec4(mapped * alpha, alpha);
            } else {
                fragColor = vec4(rgb, alpha);
            }
        }`, 'lowCloud');

    const hillsProg = compileGLProgram(gl, `#version 300 es
        precision highp float;
        layout(location = 0) in vec4 aPosU;
        layout(location = 1) in vec4 aNormV;
        layout(location = 2) in vec4 aColor;
        uniform mat4 uVP;
        out vec3 vWorldP;
        out vec3 vWorldN;
        out float vVR;
        out float vElevHint;
        ${GLSL_COMMON}
        void main() {
            gl_Position = clipZoToGl(uVP * vec4(aPosU.xyz, 1.0));
            vWorldP = aPosU.xyz;
            vWorldN = safeNorm(aNormV.xyz);
            vVR = aNormV.w;
            vElevHint = aColor.w;
        }`,
        `#version 300 es
        precision highp float;
        in vec3 vWorldP;
        in vec3 vWorldN;
        in float vVR;
        in float vElevHint;
        out vec4 fragColor;
        uniform vec4 uCamPosTime;
        uniform vec4 uSunDirInt;
        uniform vec4 uSkyZenith;
        uniform vec4 uSkyHorizon;
        uniform vec4 uFogCol;
        uniform vec4 uGroundAmbExp;
        uniform float uWind;
        uniform float uDirectOutput;
        uniform float uExposure;
        ${GLSL_COMMON}
        ${GLSL_TONEMAP_FUNCS}
        float rockDetail(vec2 xz, float y) {
            vec2 p = xz * 0.042;
            float acc = 0.0;
            float amp = 0.50;
            for (int i = 0; i < 4; i++) {
                float gv = gradNoise2(p) * 2.0 - 1.0;
                float ridge = 1.0 - abs(gv);
                acc += (ridge * ridge * 0.55 + (gv * 0.5 + 0.5) * 0.45) * amp;
                p = vec2(p.x * 1.62 - p.y * 1.32, p.x * 1.32 + p.y * 1.62) + vec2(3.1, 7.3);
                amp *= 0.48;
            }
            return acc + sin(y * 0.36 + gradNoise2(xz * 0.022) * 3.8) * 0.04;
        }
        void main() {
            vec3 ro = uCamPosTime.xyz;
            vec3 toCam = ro - vWorldP;
            float dist = length(toCam);
            vec3 rd = -toCam / max(dist, 1e-4);
            vec3 sunDir = safeNorm(uSunDirInt.xyz);
            vec3 skyAmb = uFogCol.rgb;
            float t = uCamPosTime.w;

            vec2 xz = vWorldP.xz;
            float r = length(xz);
            float e = 0.55;
            float r0 = rockDetail(xz, vWorldP.y);
            float rx = rockDetail(xz + vec2(e, 0.0), vWorldP.y);
            float rz = rockDetail(xz + vec2(0.0, e), vWorldP.y);
            vec2 gradXZ = vec2((rx - r0) / e, (rz - r0) / e);
            float detailAtten = 1.0 - smoothstep(68.0, 195.0, dist) * 0.62;
            float rockBump = smoothstep(44.0, 78.0, r);
            float micro = gradNoise2(xz * 0.48) * 0.55 + gradNoise2(xz * 1.42 + vec2(4.2, -3.1)) * 0.45;
            vec3 n = safeNorm(vWorldN + vec3(-gradXZ.x * 0.78 * detailAtten * rockBump, (micro - 0.5) * 0.12 * detailAtten * rockBump, -gradXZ.y * 0.78 * detailAtten * rockBump));

            float slope = clamp(n.y, 0.0, 1.0);
            float hNorm = clamp((vWorldP.y + 0.5) / 42.0, 0.0, 1.0);
            float pineStipple = gradNoise2(xz * 0.72) * 0.55 + gradNoise2(xz * 1.85) * 0.45;
            float heatherN = gradNoise2(xz * 0.085 + vec2(11.2, -7.4));

            vec3 pasture = vec3(0.046, 0.158, 0.024) * (0.76 + 0.44 * micro);
            vec3 heather = vec3(0.135, 0.118, 0.048) * (0.80 + 0.36 * micro);
            vec3 darkPine = vec3(0.010, 0.058, 0.024) * (0.70 + 0.52 * pineStipple);
            vec3 ridgeSlate = vec3(0.052, 0.082, 0.116) * (0.72 + 0.48 * r0);

            float heatherMask = smoothstep(0.56, 0.78, heatherN) * smoothstep(0.16, 0.65, hNorm) * smoothstep(0.58, 0.85, slope);
            float hollowMask = (1.0 - smoothstep(0.62, 0.90, slope)) * 0.65 + (1.0 - smoothstep(0.18, 0.62, pineStipple)) * 0.35;
            float upperCrest = smoothstep(0.46, 0.92, hNorm + (r0 - 0.5) * 0.24);
            vec3 albedo = mix(pasture, heather, heatherMask * 0.68);
            albedo = mix(albedo, darkPine, clamp(hollowMask * 0.72, 0.0, 0.88));
            albedo = mix(albedo, ridgeSlate, upperCrest * 0.68 + (1.0 - smoothstep(0.52, 0.80, slope)) * 0.40);

            float valleySh = 1.0;
            float steps[5] = float[5](8.0, 18.0, 34.0, 58.0, 92.0);
            for (int si = 0; si < 5; si++) {
                vec3 sp = vWorldP + sunDir * steps[si];
                float terrH = approxValleyHeight(sp.xz);
                valleySh = min(valleySh, 1.0 - smoothstep(0.6, 8.5, terrH - sp.y));
            }
            valleySh = mix(0.28, 1.0, valleySh);

            float cShadow = mix(0.64, 1.0, cloudShadow(xz * 0.32, t * 0.45));
            float ndl = clamp(dot(n, sunDir), 0.0, 1.0);
            float ndv = clamp(dot(n, -rd), 0.0, 1.0);
            vec3 key = SUN_DIRECT * (ndl * cShadow * valleySh * 0.78);
            vec3 fill = skyAmb * ((0.28 + 0.72 * clamp(n.y, 0.0, 1.0)) * 0.44);
            float rim = pow(max(1.0 - ndv, 1e-5), 3.0) * smoothstep(-0.05, 0.85, dot(rd, sunDir) + 0.25) * valleySh;
            vec3 litMtn = albedo * (key + fill) + SUN_DIRECT * (rim * 0.14 * (0.28 + 0.72 * hNorm));
            litMtn = mix(litMtn, litMtn * 0.78 + vec3(0.03, 0.07, 0.13), smoothstep(90.0, 210.0, dist) * 0.36);

            vec3 gBounce = uGroundAmbExp.rgb;
            float farGust = evalWindGust(xz, t, uWind);
            float bladeMicro = valueNoise(xz * 3.8 + vec2(0.0, -t * 0.15)) * 0.5 + gradNoise2(xz * 0.14) * 0.5;
            vec3 meadowAlbedo = mix(vec3(0.018, 0.092, 0.014), vec3(0.068, 0.205, 0.024), smoothstep(0.16, 0.84, bladeMicro));
            meadowAlbedo += vec3(0.065, 0.145, 0.022) * farGust * 0.36;
            float fleck = smoothstep(0.84, 0.93, valueNoise(xz * 2.4 + vec2(13.7, -9.2)));
            float fleckEnv = smoothstep(5.0, 14.0, r) * (1.0 - smoothstep(28.0, 62.0, r));
            meadowAlbedo = mix(meadowAlbedo, vec3(0.55, 0.54, 0.46), fleck * fleckEnv * 0.34);
            float cShadowNear = cloudShadow(xz, t);
            vec3 directMeadow = SUN_DIRECT * (ndl * cShadowNear * valleySh * 0.58);
            vec3 ambMeadow = skyAmb * (0.24 + 0.36 * clamp(n.y, 0.0, 1.0)) + gBounce * 0.16;
            float farBackSun = pow(max(clamp(dot(rd, sunDir), 0.0, 1.0), 1e-5), 2.6) * cShadowNear * valleySh;
            vec3 litMeadow = meadowAlbedo * (directMeadow + ambMeadow)
                + vec3(0.22, 0.36, 0.055) * SUN_DIRECT * (farBackSun * 0.24);

            float stitchLock = 1.0 - smoothstep(48.0, 68.0, r);
            float pastureNoise = (micro - 0.5) * 3.8 + (r0 - 0.5) * 3.2;
            float elevMeadow = 1.0 - smoothstep(4.5, 17.0, vWorldP.y + pastureNoise);
            float slopeMeadow = smoothstep(0.58, 0.86, slope);
            float rangeMeadow = 1.0 - smoothstep(90.0, 175.0, r);
            float meadowMask = clamp(max(stitchLock, elevMeadow * slopeMeadow * rangeMeadow), 0.0, 1.0);
            vec3 lit = mix(litMtn, litMeadow, meadowMask);

            vec3 air = computeSkyAir(rd, sunDir, uSkyZenith.rgb, uSkyHorizon.rgb);
            vec4 haze = evalAerialHaze(dist, vWorldP.y, rd, sunDir, air);
            vec3 col = max(mix(lit, haze.rgb, haze.w), vec3(0.0));
            if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(col * uExposure)), 1.0);
            else fragColor = vec4(col, 0.0);
        }`, 'hills');

    const shadowTerrainProg = compileGLProgram(gl, `#version 300 es
        precision highp float;
        layout(location = 0) in vec4 aPosU;
        layout(location = 1) in vec4 aNormV;
        layout(location = 2) in vec4 aColor;
        uniform vec4 uCamPosTime;
        uniform vec4 uSunDirInt;
        uniform float uWind;
        out vec2 vUv;
        flat out vec2 vMatHue;
        ${GLSL_COMMON}
        void main() {
            float matId = aColor.w;
            float swayP = matId >= 1.5 ? aColor.b : aPosU.w;
            vec3 wp = displaceTreeVertex(aPosU.xyz, swayP, aNormV.w, matId, uCamPosTime.w, uWind);
            vec3 sc = sunLightCoords(wp, uSunDirInt.xyz);
            gl_Position = vec4(sc.x, sc.y, clamp(sc.z, 0.0, 1.0) * 2.0 - 1.0, 1.0);
            vUv = vec2(aPosU.w, aNormV.w);
            vMatHue = vec2(matId, aColor.g);
        }`,
        `#version 300 es
        precision highp float;
        in vec2 vUv;
        flat in vec2 vMatHue;
        ${GLSL_COMMON}
        void main() {
            if (vMatHue.x >= 1.5) {
                vec2 fA = evalFoliageAlpha(vUv, vMatHue.y, vMatHue.x);
                if (fA.x < 0.5) discard;
            }
        }`, 'shadowTerrain');

    const shadowCharProg = compileGLProgram(gl, `#version 300 es
        precision highp float;
        layout(location = 0) in vec4 aPosU;
        layout(location = 1) in vec4 aNormV;
        layout(location = 2) in vec4 aColor;
        uniform mat4 uModel;
        uniform vec4 uEmissiveMetal;
        uniform vec4 uSunDirInt;
        ${GLSL_COMMON}
        void main() {
            float cloudMorph = clamp(uEmissiveMetal.w, 0.0, 1.0);
            if (cloudMorph >= 0.72) {
                gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
                return;
            }
            vec3 localP = aPosU.xyz;
            if (cloudMorph > 0.001) {
                float emerge = smoothstep(0.72, 0.20, cloudMorph);
                localP = mix(vec3(0.0, 0.44, 0.0), localP, 0.22 + 0.78 * emerge);
            }
            vec3 wp = (uModel * vec4(localP, 1.0)).xyz;
            vec3 sc = sunLightCoords(wp, uSunDirInt.xyz);
            gl_Position = vec4(sc.x, sc.y, clamp(sc.z, 0.0, 1.0) * 2.0 - 1.0, 1.0);
        }`,
        `#version 300 es
        precision highp float;
        void main() {}`, 'shadowChar');

    const terrainProg = compileGLProgram(gl, `#version 300 es
        precision highp float;
        layout(location = 0) in vec4 aPosU;
        layout(location = 1) in vec4 aNormV;
        layout(location = 2) in vec4 aColor;
        uniform mat4 uVP;
        uniform vec4 uCamPosTime;
        uniform float uWind;
        out vec3 vWorldP;
        out vec3 vWorldN;
        out vec3 vColor;
        out vec2 vUv;
        flat out float vMatId;
        ${GLSL_COMMON}
        void main() {
            float matId = aColor.w;
            float swayP = matId >= 1.5 ? aColor.b : aPosU.w;
            vec3 wp = displaceTreeVertex(aPosU.xyz, swayP, aNormV.w, matId, uCamPosTime.w, uWind);
            gl_Position = clipZoToGl(uVP * vec4(wp, 1.0));
            vWorldP = wp;
            vWorldN = safeNorm(aNormV.xyz);
            vColor = aColor.rgb;
            vUv = vec2(aPosU.w, aNormV.w);
            vMatId = matId;
        }`,
        `#version 300 es
        precision highp float;
        in vec3 vWorldP;
        in vec3 vWorldN;
        in vec3 vColor;
        in vec2 vUv;
        flat in float vMatId;
        out vec4 fragColor;
        uniform vec4 uCamPosTime;
        uniform vec4 uSunDirInt;
        uniform vec4 uSkyZenith;
        uniform vec4 uSkyHorizon;
        uniform vec4 uGroundAmbExp;
        uniform vec4 uFogCol;
        uniform float uWind;
        uniform float uDirectOutput;
        ${GLSL_COMMON}
        ${GLSL_SHADOW_FUNCS}
        ${GLSL_POINT_LIGHTS}
        ${GLSL_TONEMAP_FUNCS}
        void main() {
            float t = uCamPosTime.w;
            vec3 sunDir = safeNorm(uSunDirInt.xyz);
            vec3 skyAmb = uFogCol.rgb;
            vec3 gBounce = uGroundAmbExp.rgb;
            vec3 toPt = vWorldP - uCamPosTime.xyz;
            float dist = length(toPt);
            vec3 rd = toPt / max(dist, 1e-4);
            vec3 air = computeSkyAir(rd, sunDir, uSkyZenith.rgb, uSkyHorizon.rgb);
            vec4 haze = evalAerialHaze(dist, vWorldP.y, rd, sunDir, air);

            if (vMatId >= 0.5) {
                float aoV = clamp(vColor.r, 0.35, 1.0);
                float hueV = clamp(vColor.g, 0.0, 1.0);
                float fShade = 1.0;
                if (vMatId >= 1.5) {
                    vec2 fA = evalFoliageAlpha(vUv, hueV, vMatId);
                    if (fA.x < 0.5) discard;
                    fShade = fA.y;
                }
                vec3 n = safeNorm(vWorldN);
                float ndl = clamp(dot(n, sunDir), 0.0, 1.0);
                float cShadow = mix(0.68, 1.0, cloudShadow(vWorldP.xz * 0.35, t * 0.45));
                float sMap = sampleSunShadow12(vWorldP, n, sunDir, gl_FragCoord.xy);
                vec3 col;
                if (vMatId < 1.5) {
                    float barkN = gradNoise2(vec2((vWorldP.x + vWorldP.z) * 5.8, vWorldP.y * 1.8));
                    float barkFurrow = gradNoise2(vec2((vWorldP.x - vWorldP.z) * 14.0, vWorldP.y * 3.2));
                    vec3 barkCol = mix(vec3(0.048, 0.033, 0.022), vec3(0.112, 0.078, 0.050), barkN * 0.65 + barkFurrow * 0.35) * aoV;
                    float moss = (1.0 - smoothstep(0.05, 0.38, vUv.x)) * 0.38;
                    col = mix(barkCol, vec3(0.022, 0.068, 0.016), moss) * (SUN_DIRECT * (ndl * cShadow * sMap * 0.62) + skyAmb * 0.32 + gBounce * 0.14);
                } else {
                    vec3 leafCol = (vMatId >= 2.5)
                        ? mix(vec3(0.010, 0.052, 0.028), vec3(0.030, 0.115, 0.042), clamp(hueV * 0.48 + (fShade - 0.5) * 0.52, 0.0, 1.0))
                        : mix(vec3(0.014, 0.068, 0.012), vec3(0.056, 0.165, 0.024), clamp(hueV * 0.52 + (fShade - 0.5) * 0.48, 0.0, 1.0));
                    leafCol *= (0.76 + 0.38 * fShade);
                    float wrap = 0.22 + 0.78 * ndl;
                    float sh = cShadow * mix(0.45, 1.0, sMap);
                    float backTrans = pow(max(clamp(dot(rd, sunDir), 0.0, 1.0), 1e-5), 2.8) * sh * (0.35 + 0.65 * aoV);
                    col = leafCol * (SUN_DIRECT * (wrap * sh * 0.62) + skyAmb * (0.28 + 0.36 * clamp(n.y, 0.0, 1.0)) + gBounce * 0.20) * aoV
                        + vec3(0.28, 0.44, 0.06) * SUN_DIRECT * (backTrans * 0.38);
                }
                col = max(mix(col, haze.rgb, haze.w), vec3(0.0));
                if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(col * uGroundAmbExp.w)), 1.0);
                else fragColor = vec4(col, 0.0);
                return;
            }

            vec2 xz = vWorldP.xz;
            float r = length(xz);
            float n1 = gradNoise2(xz * 0.28);
            float n2 = gradNoise2(xz * 1.9 + vec2(4.1, -2.7));
            float n3 = valueNoise(xz * 10.5 - vec2(1.9, 5.4));
            float turf = n1 * 0.38 + n2 * 0.36 + n3 * 0.26;
            float nxDet = (valueNoise((xz + vec2(0.09, 0.0)) * 10.5) - n3) * 0.55;
            float nzDet = (valueNoise((xz + vec2(0.0, 0.09)) * 10.5) - n3) * 0.55;
            vec3 n = safeNorm(vWorldN + vec3(-nxDet, 0.0, -nzDet));
            float ndl = clamp(dot(n, sunDir), 0.0, 1.0);
            float cShadow = cloudShadow(xz, t);
            float sAn = evalSunShadow(vWorldP, sunDir);
            float sMap = sampleSunShadow12(vWorldP, n, sunDir, gl_FragCoord.xy);
            float sShadow = min(sAn, sMap);
            float ao = evalContactAO(xz);

            vec3 nearAlbedo = mix(vec3(0.007, 0.034, 0.006), vec3(0.034, 0.128, 0.016), smoothstep(0.18, 0.86, turf));
            float farGust = evalWindGust(xz, t, uWind);
            float bladeMicro = valueNoise(xz * 3.8 + vec2(0.0, -t * 0.15)) * 0.5 + gradNoise2(xz * 0.14) * 0.5;
            vec3 farAlbedo = mix(vec3(0.018, 0.092, 0.014), vec3(0.068, 0.205, 0.024), smoothstep(0.16, 0.84, bladeMicro));
            farAlbedo += vec3(0.065, 0.145, 0.022) * farGust * 0.36;
            float fleck = smoothstep(0.84, 0.93, valueNoise(xz * 2.4 + vec2(13.7, -9.2)));
            float fleckEnv = smoothstep(5.0, 14.0, r) * (1.0 - smoothstep(28.0, 62.0, r));
            farAlbedo = mix(farAlbedo, vec3(0.55, 0.54, 0.46), fleck * fleckEnv * 0.34);
            float blendFar = smoothstep(5.5, 22.0, r);
            vec3 albedo = mix(nearAlbedo, farAlbedo, blendFar);
            float farBackSun = pow(max(clamp(dot(rd, sunDir), 0.0, 1.0), 1e-5), 2.6) * cShadow * sShadow * blendFar;

            vec3 pt = evalPointLightsShadowed(vWorldP, n, 0.42);
            vec3 directL = SUN_DIRECT * (ndl * cShadow * sShadow * mix(0.48, 0.58, blendFar));
            vec3 ambL = skyAmb * ((0.24 + 0.36 * clamp(n.y, 0.0, 1.0)) * ao) + gBounce * (0.16 * ao);
            vec3 col = albedo * (directL + ambL) + pt * (0.06 + albedo * 0.45)
                + vec3(0.22, 0.36, 0.055) * SUN_DIRECT * (farBackSun * 0.24);
            col = max(mix(col, haze.rgb, haze.w), vec3(0.0));
            float bloomW = clamp((pt.r + pt.g + pt.b) * 0.022, 0.0, 0.16) * (1.0 - haze.w);
            if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(col * uGroundAmbExp.w)), 1.0);
            else fragColor = vec4(col, bloomW);
        }`, 'terrain');

    const grassProg = compileGLProgram(gl, `#version 300 es
        precision highp float;
        layout(location = 0) in vec4 aPosScale;
        layout(location = 1) in vec4 aDirPhaseKind;
        uniform mat4 uVP;
        uniform vec4 uCamPosTime;
        uniform vec4 uSunDirInt;
        uniform vec4 uSkyZenith;
        uniform vec4 uSkyHorizon;
        uniform vec4 uFogCol;
        uniform vec4 uCursorRad;
        uniform float uWind;
        uniform sampler2D uBendTex;
        out vec3 vColor;
        out vec2 vUv;
        out vec2 vKindFog;
        out vec2 vPhaseBloom;
        out vec3 vPtGlow;
        out vec3 vAirCol;
        ${GLSL_COMMON}
        ${GLSL_SHADOW_FUNCS}
        ${GLSL_POINT_LIGHTS}
        void main() {
            int vid = gl_VertexID;
            vec3 tuftBase = aPosScale.xyz;
            float sc = aPosScale.w;
            vec2 lean = aDirPhaseKind.xy;
            float basePhase = aDirPhaseKind.z;
            float kind = aDirPhaseKind.w;
            vec3 camP = uCamPosTime.xyz;
            vec3 toCam = camP - tuftBase;
            float dist = length(toCam);
            if (dist > 68.0) {
                gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
                vColor = vec3(0.0); vUv = vec2(0.0); vKindFog = vec2(-1.0, 1.0); vPhaseBloom = vec2(0.0); vPtGlow = vec3(0.0); vAirCol = vec3(0.0);
                return;
            }
            float t = uCamPosTime.w;
            float rXz = length(tuftBase.xz);
            float farTaper = 1.0 - smoothstep(16.0, 42.0, rXz);
            vec3 sunDir = safeNorm(uSunDirInt.xyz);
            vec3 skyAmb = uFogCol.rgb;
            vec3 camFwd = safeNorm(toCam);
            vec3 rawAir = computeSkyAir(-camFwd, sunDir, uSkyZenith.rgb, uSkyHorizon.rgb);
            vec4 haze = evalAerialHaze(dist, tuftBase.y, -camFwd, sunDir, rawAir);
            vec3 air = haze.rgb;
            vec3 camRight = safeNorm(cross(vec3(0.0, 1.0, 0.0), safeNorm(vec3(toCam.x, 0.0, toCam.z))));
            vec3 camUp = safeNorm(cross(camRight, camFwd));
            float fog = haze.w;

            vec2 rawBUv = vec2((tuftBase.x - BEND_X_MIN) / BEND_X_SPAN, (tuftBase.z - BEND_Z_MIN) / BEND_Z_SPAN);
            float edgeFade = smoothstep(0.0, 0.08, rawBUv.x) * smoothstep(1.0, 0.92, rawBUv.x)
                           * smoothstep(0.0, 0.08, rawBUv.y) * smoothstep(1.0, 0.92, rawBUv.y);
            vec2 bUv = clamp(rawBUv, 0.0, 1.0);
            vec4 bSample = textureLod(uBendTex, bUv, 0.0);
            vec2 fieldBend = (bSample.rg * 2.0 - 1.0) * (0.72 * edgeFade);
            float crush = bSample.b * (0.42 * edgeFade);

            if (uCursorRad.w > 0.01) {
                vec2 cd = tuftBase.xz - uCursorRad.xz;
                float cdLen = length(cd);
                float cp = 1.0 - smoothstep(0.0, uCursorRad.w, cdLen);
                if (cp > 0.01 && cdLen > 1e-4) {
                    fieldBend += (cd / cdLen) * (cp * cp * 1.18);
                    crush = max(crush, cp * 0.86);
                }
            }

            float flowerPartMult = kind >= 0.5 ? 0.92 : 0.85;
            for (int i = 0; i < ${MAX_POINT_LIGHTS_GL}; i++) {
                if (i >= uLightCount) break;
                vec2 ld = tuftBase.xz - uLightPosRad[i].xz;
                float lLen = length(ld);
                float lp = 1.0 - smoothstep(0.34, 1.04, lLen);
                if (lp > 0.01 && lLen > 1e-4) {
                    fieldBend += (ld / lLen) * (lp * flowerPartMult);
                    crush = max(crush, lp * 0.56);
                }
            }

            float cShadow = cloudShadow(tuftBase.xz, t);
            float sAn = evalSunShadow(tuftBase + vec3(0.0, 0.08, 0.0), sunDir);
            float sMap = sampleSunShadow4(tuftBase + vec3(0.0, 0.08, 0.0), vec3(0.0, 1.0, 0.0), sunDir);
            float sShadow = min(sAn, sMap);
            float ao = evalContactAO(tuftBase.xz);
            float gustWave = evalWindGust(tuftBase.xz, t, uWind);

            if (kind < 0.5) {
                int bladeIdx = vid / 15;
                int lt = vid - bladeIdx * 15;
                int lv = lt == 0 ? 0 : (lt == 1 ? 1 : (lt == 2 ? 2 : (lt == 3 ? 1 : (lt == 4 ? 3 : (lt == 5 ? 2 : (lt == 6 ? 2 : (lt == 7 ? 3 : (lt == 8 ? 4 : (lt == 9 ? 3 : (lt == 10 ? 5 : (lt == 11 ? 4 : (lt == 12 ? 4 : (lt == 13 ? 5 : 6)))))))))))));
                vec2 rootOff = vec2(0.0);
                float yaw = 0.0, hMult = 1.22, baseHw = 0.036, phaseOff = 0.0;
                if (bladeIdx == 1) { rootOff = vec2(-0.048, -0.026); yaw = 2.08; hMult = 0.66; baseHw = 0.031; phaseOff = 2.1; }
                else if (bladeIdx == 2) { rootOff = vec2(0.046, 0.028); yaw = -2.15; hMult = 0.94; baseHw = 0.033; phaseOff = 4.2; }
                float phase = basePhase + phaseOff;
                float s = 0.0, wFac = 1.0, sideSign = 0.0;
                if (lv == 0) { s = 0.0; wFac = 1.0; sideSign = -1.0; }
                else if (lv == 1) { s = 0.0; wFac = 1.0; sideSign = 1.0; }
                else if (lv == 2) { s = 0.34; wFac = 0.82; sideSign = -1.0; }
                else if (lv == 3) { s = 0.34; wFac = 0.82; sideSign = 1.0; }
                else if (lv == 4) { s = 0.68; wFac = 0.48; sideSign = -1.0; }
                else if (lv == 5) { s = 0.68; wFac = 0.48; sideSign = 1.0; }
                else { s = 1.0; wFac = 0.0; sideSign = 0.0; }

                vec3 baseP = tuftBase + vec3(rootOff.x * sc, 0.0, rootOff.y * sc);
                float bladeLen = 0.30 * sc * hMult * (0.35 + 0.65 * farTaper);
                float flutter = sin(t * 2.5 + phase + baseP.x * 0.8) * 0.06 * uWind;
                vec2 windXZ = vec2((0.055 + gustWave * 0.28) * uWind + flutter, (0.030 + gustWave * 0.16) * uWind + flutter * 0.55);
                vec2 totalBend = lean * 0.55 + windXZ + fieldBend;
                float bendMag = length(totalBend);
                vec2 bendDir = bendMag > 1e-4 ? (totalBend / bendMag) : vec2(1.0, 0.0);

                float rootAng = clamp(crush * 0.68 + max(length(fieldBend) - 0.28, 0.0) * 0.40, 0.0, 1.12);
                float curveTheta = clamp(bendMag * 0.92 + crush * 0.50, 0.0, 1.44);
                float segAng = rootAng + curveTheta * (s * s);
                float midAng = rootAng + curveTheta * (s * s * 0.42);
                float horiz = bladeLen * s * sin(midAng);
                float vert = max(0.018, bladeLen * s * cos(midAng));
                float distW = mix(1.0, 1.80, smoothstep(8.0, 36.0, dist));
                vec3 sideDir = safeNorm(mix(vec3(cos(yaw), 0.0, sin(yaw)), camRight, 0.45));
                vec3 wp = baseP + sideDir * (sideSign * baseHw * wFac * sc * distW) + vec3(bendDir.x * horiz, vert, bendDir.y * horiz);

                vec3 bentN = safeNorm(mix(vec3(bendDir.x * sin(segAng), max(0.22, cos(segAng)), bendDir.y * sin(segAng)), vec3(0.0, 1.0, 0.0), 0.45));
                float sv = 0.68 + 0.44 * sin(phase * 2.7);
                float hueMix = fract(phase * 3.17);
                float rootLift = smoothstep(9.0, 24.0, rXz);
                vec3 rootCol = mix(vec3(0.005, 0.032, 0.005), vec3(0.022, 0.095, 0.014), rootLift);
                vec3 tipCol = mix(vec3(0.042, 0.165, 0.020), vec3(0.092, 0.242, 0.032), hueMix) * sv;
                float straw = smoothstep(0.84, 0.98, fract(phase * 5.71)) * s;
                tipCol = mix(tipCol, vec3(0.165, 0.175, 0.048), straw * 0.45);
                vec3 bCol = mix(rootCol, tipCol, pow(max(s, 1e-5), 0.84));
                bCol += vec3(0.065, 0.145, 0.022) * (gustWave * s * 0.36);
                bCol += vec3(0.04, 0.08, 0.016) * (crush * (0.35 + 0.65 * s));

                float ndl = clamp(dot(bentN, sunDir), 0.0, 1.0);
                float sunWrap = 0.18 + 0.82 * ndl;
                float backSun = pow(max(clamp(dot(-camFwd, sunDir), 0.0, 1.0), 1e-5), 2.8) * (0.28 + 0.72 * s) * sShadow * cShadow;
                float sheen = pow(max(clamp(dot(bentN, safeNorm(sunDir + camFwd)), 0.0, 1.0), 1e-5), 12.0) * s * sShadow * cShadow;
                vec3 pt = evalPointLightsShadowed(wp, bentN, 0.66);

                vec3 keyL = SUN_DIRECT * (sunWrap * cShadow * sShadow * 0.46);
                vec3 ambL = skyAmb * ((0.20 + 0.34 * s) * mix(ao, 1.0, s * 0.35));
                vColor = bCol * (keyL + ambL)
                    + vec3(0.22, 0.36, 0.055) * SUN_DIRECT * (backSun * 0.38)
                    + SUN_DIRECT * (sheen * 0.10)
                    + pt * (0.14 + 0.24 * s);
                vUv = vec2(0.0, s);
                vKindFog = vec2(0.0, fog);
                vPhaseBloom = vec2(phase, clamp((pt.r + pt.g + pt.b) * 0.030 * s, 0.0, 0.18));
                vPtGlow = pt;
                vAirCol = air;
                gl_Position = clipZoToGl(uVP * vec4(wp, 1.0));
                return;
            }

            if (vid >= 12) {
                gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
                vColor = vec3(0.0); vUv = vec2(0.0); vKindFog = vec2(-1.0, 1.0); vPhaseBloom = vec2(0.0); vPtGlow = vec3(0.0); vAirCol = air;
                return;
            }
            float sway = ((0.035 + gustWave * 0.22) + sin(t * 2.2 + basePhase) * 0.045) * uWind;
            vec2 totalBend = lean + vec2(sway, sway * 0.55) + fieldBend;
            float bMag = length(totalBend);
            vec2 bDir = bMag > 1e-4 ? (totalBend / bMag) : vec2(1.0, 0.0);
            float ang = clamp(bMag * 0.85 + crush * 0.90, 0.0, 1.32);
            float headLen = (0.19 + fract(basePhase * 2.17) * 0.22) * sc * (0.4 + 0.6 * farTaper);
            vec3 headP = tuftBase + vec3(bDir.x * headLen * sin(ang), max(0.025, headLen * cos(ang)), bDir.y * headLen * sin(ang));
            vec3 pt = evalPointLightsShadowed(headP, vec3(0.0, 1.0, 0.0), 0.78);
            float fTrans = pow(max(clamp(dot(-camFwd, sunDir), 0.0, 1.0), 1e-5), 2.5) * 0.28 * cShadow * sShadow;
            if (vid >= 6) {
                int svIdx = vid - 6;
                float cx = (svIdx == 0 || svIdx == 2 || svIdx == 5) ? -1.0 : 1.0;
                float cy = (svIdx == 2 || svIdx == 4 || svIdx == 5) ? 1.0 : 0.0;
                vec3 wp = mix(tuftBase, headP, cy) + camRight * (cx * 0.008 * sc);
                vec3 stemAlbedo = mix(vec3(0.012, 0.052, 0.008), vec3(0.056, 0.155, 0.022), cy);
                vColor = stemAlbedo * (SUN_DIRECT * (0.34 * cShadow * sShadow) + skyAmb * (0.28 * ao)) + pt * 0.10;
                vUv = vec2(0.0, cy);
                vKindFog = vec2(3.0, fog);
                vPhaseBloom = vec2(basePhase, 0.0);
                vPtGlow = pt;
                vAirCol = air;
                gl_Position = clipZoToGl(uVP * vec4(wp, 1.0));
                return;
            }
            vec2 quv = vid == 0 ? vec2(-1.0, -1.0) : (vid == 1 ? vec2(1.0, -1.0) : (vid == 2 ? vec2(-1.0, 1.0) : (vid == 3 ? vec2(1.0, -1.0) : (vid == 4 ? vec2(1.0, 1.0) : vec2(-1.0, 1.0)))));
            float fR = 0.048 * sc * mix(1.0, 1.48, smoothstep(8.0, 32.0, dist)) * farTaper;
            vec3 headUp = safeNorm(mix(camUp, vec3(0.0, 1.0, 0.0), 0.24));
            vec3 wp = headP + camFwd * (0.014 * sc) + (camRight * quv.x + headUp * (quv.y * 0.86)) * fR;
            gl_Position = clipZoToGl(uVP * vec4(wp, 1.0));
            vColor = SUN_DIRECT * (0.32 * cShadow * sShadow + fTrans * 0.44) + skyAmb * 0.42;
            vUv = quv;
            vKindFog = vec2(kind, fog);
            vPhaseBloom = vec2(basePhase, clamp((pt.r + pt.g + pt.b) * 0.015, 0.0, 0.06));
            vPtGlow = pt;
            vAirCol = air;
        }`,
        `#version 300 es
        precision highp float;
        in vec3 vColor;
        in vec2 vUv;
        in vec2 vKindFog;
        in vec2 vPhaseBloom;
        in vec3 vPtGlow;
        in vec3 vAirCol;
        uniform vec4 uFogCol;
        uniform float uDirectOutput;
        uniform float uExposure;
        out vec4 fragColor;
        ${GLSL_TONEMAP_FUNCS}
        void main() {
            float kind = vKindFog.x;
            if (kind < -0.5) discard;
            float fog = vKindFog.y;
            vec3 fogCol = vAirCol;
            if (kind < 0.5 || kind > 2.5) {
                vec3 col = mix(vColor, fogCol, fog);
                if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(col * uExposure)), 1.0);
                else fragColor = vec4(col, vPhaseBloom.y * (1.0 - fog));
                return;
            }
            float r = length(vUv);
            float ang = atan(vUv.y, vUv.x);
            float phase = vPhaseBloom.x;
            float petals = fract(phase * 1.73) > 0.5 ? 5.0 : 6.0;
            float pWave = abs(cos(ang * petals * 0.5 + phase));
            float pR = 0.42 + 0.56 * pow(max(pWave, 1e-5), 0.72);
            if (r > pR) discard;
            vec3 shadeRgb = vColor;
            vec3 pBase = kind > 1.5 ? vec3(0.94, 0.82, 0.52) : vec3(0.88, 0.88, 0.90);
            vec3 pCol = pBase * mix(0.80, 1.02, smoothstep(0.26, 0.80, r)) * shadeRgb + vPtGlow * 0.14;
            float discM = 1.0 - smoothstep(0.24, 0.34, r);
            vec3 discCol = vec3(0.88, 0.48, 0.04) * shadeRgb;
            vec3 col = mix(mix(pCol, discCol, discM), fogCol, fog * 0.72);
            if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(col * uExposure)), 1.0);
            else fragColor = vec4(col, vPhaseBloom.y * (1.0 - fog));
        }`, 'grass');

    const charProg = compileGLProgram(gl, `#version 300 es
        precision highp float;
        layout(location = 0) in vec4 aPosU;
        layout(location = 1) in vec4 aNormV;
        layout(location = 2) in vec4 aColor;
        uniform mat4 uVP;
        uniform mat4 uModel;
        uniform vec4 uEmissiveMetal;
        uniform vec4 uParams;
        uniform vec4 uCursorRad;
        uniform float uTime;
        uniform float uWind;
        out vec3 vWorldP;
        out vec3 vWorldN;
        out vec4 vVertCol;
        out float vLocalY;
        ${GLSL_COMMON}
        void main() {
            float cloudMorph = clamp(uEmissiveMetal.w, 0.0, 1.0);
            if (cloudMorph >= 0.72) {
                gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
                vWorldP = vec3(0.0);
                vWorldN = vec3(0.0, 1.0, 0.0);
                vVertCol = vec4(0.0);
                vLocalY = 0.0;
                return;
            }
            vec3 localP = aPosU.xyz;
            vec3 localN = aNormV.xyz;
            float matId = aColor.w;
            float origY = localP.y;
            float entId = uParams.w;
            float squashP = uParams.z - 1.0;

            if (cloudMorph < 0.5 && (matId < 0.5 || matId > 2.5) && origY > 0.62) {
                float earW = smoothstep(0.62, 1.08, origY);
                float sway = sin(uTime * 2.8 + entId * 2.13) * 0.022 * uWind + squashP * 0.095;
                localP.x += sway * earW;
                localP.y -= abs(squashP) * 0.055 * earW;
                localP.z += cos(uTime * 2.3 + entId * 1.41) * 0.016 * uWind * earW;
            }
            if (matId > 0.5 && matId < 2.5 && cloudMorph < 0.44) {
                float blinkPhase = fract((uTime + hash21(vec2(entId * 3.17, 7.9)) * 9.0) / 4.2);
                float blinkT = smoothstep(0.0, 0.015, blinkPhase) * (1.0 - smoothstep(0.015, 0.032, blinkPhase));
                float blinkScale = mix(1.0, 0.14, blinkT);
                localP.y = 0.43 + (localP.y - 0.43) * blinkScale;
                if (uCursorRad.w > 0.01) {
                    vec3 delta = uCursorRad.xyz - uModel[3].xyz;
                    vec2 gaze = clamp(delta.xy * 0.008, vec2(-0.018), vec2(0.018));
                    localP.x += gaze.x;
                    localP.y += gaze.y * 0.55;
                }
            }

            if (cloudMorph > 0.001) {
                if (matId > 0.5 && matId < 2.5) {
                    float eyeVis = smoothstep(0.44, 0.16, cloudMorph);
                    localP = mix(vec3(0.0, 0.44, 0.0), localP, eyeVis);
                } else {
                    float emerge = smoothstep(0.72, 0.20, cloudMorph);
                    localP = mix(vec3(0.0, 0.44, 0.0), localP, 0.22 + 0.78 * emerge);
                }
            }
            vec4 wp = uModel * vec4(localP, 1.0);
            vec3 c0 = uModel[0].xyz;
            vec3 c1 = uModel[1].xyz;
            vec3 c2 = uModel[2].xyz;
            vWorldN = safeNorm(
                c0 * (localN.x / max(dot(c0, c0), 1e-6)) +
                c1 * (localN.y / max(dot(c1, c1), 1e-6)) +
                c2 * (localN.z / max(dot(c2, c2), 1e-6))
            );
            vWorldP = wp.xyz;
            vVertCol = aColor;
            vLocalY = origY;
            gl_Position = clipZoToGl(uVP * wp);
        }`,
        `#version 300 es
        precision highp float;
        in vec3 vWorldP;
        in vec3 vWorldN;
        in vec4 vVertCol;
        in float vLocalY;
        uniform vec4 uCamPosTime;
        uniform vec4 uSunDirInt;
        uniform vec4 uFogCol;
        uniform vec4 uGroundAmbExp;
        uniform vec4 uAlbedoRough;
        uniform vec4 uEmissiveMetal;
        uniform vec4 uParams;
        uniform float uDirectOutput;
        uniform float uExposure;
        out vec4 fragColor;
        ${GLSL_COMMON}
        ${GLSL_SHADOW_FUNCS}
        ${GLSL_POINT_LIGHTS}
        ${GLSL_TONEMAP_FUNCS}
        void main() {
            float cloudMorph = clamp(uEmissiveMetal.w, 0.0, 1.0);
            if (cloudMorph >= 0.72) discard;
            float matId = vVertCol.w;
            float vShade = vVertCol.x;
            vec3 n = safeNorm(vWorldN);
            vec3 v = safeNorm(uCamPosTime.xyz - vWorldP);
            if (dot(n, v) < 0.0) n = -n;
            vec3 l = safeNorm(uSunDirInt.xyz);
            vec3 skyAmb = uFogCol.rgb;
            vec3 gBounce = uGroundAmbExp.rgb;
            float ndl = clamp(dot(n, l), 0.0, 1.0);
            float ndv = clamp(dot(n, v), 0.0, 1.0);
            float oneM = max(1.0 - ndv, 1e-5);

            vec3 linAlbedo = pow(max(uAlbedoRough.rgb, vec3(1e-5)), vec3(2.15));
            vec3 linEmissive = pow(max(uEmissiveMetal.rgb, vec3(1e-5)), vec3(2.0));

            if (matId > 0.5 && matId < 2.5) {
                if (cloudMorph >= 0.44) discard;
                float eyeVis = smoothstep(0.44, 0.16, cloudMorph);
                if (matId < 1.5) {
                    float eRim = pow(oneM, 4.0) * 0.025;
                    vec3 eCol = vec3(0.004, 0.005, 0.008) + linAlbedo * eRim;
                    if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(eCol * uExposure)), 1.0);
                    else fragColor = vec4(eCol, -1.0 * eyeVis);
                    return;
                }
                vec3 cCol = vec3(0.96, 0.96, 0.98);
                if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(cCol * uExposure)), 1.0);
                else fragColor = vec4(cCol, 0.08 * eyeVis);
                return;
            }

            bool isAccent = matId > 2.5;
            vec3 tint = isAccent ? mix(linAlbedo, vec3(0.94, 0.96, 0.98), 0.42) : linAlbedo;
            float bellyAO = mix(0.52, 1.0, smoothstep(-0.02, 0.24, vLocalY));
            float grassWrap = (1.0 - smoothstep(0.0, 0.26, vLocalY)) * 0.46;
            float sMap = mix(0.55, 1.0, sampleSunShadow12(vWorldP, n, l, gl_FragCoord.xy));
            float wrapDiff = 0.24 + 0.76 * ndl;
            float fresnel = pow(oneM, 2.2);
            float velvet = pow(oneM, 1.8) * 0.24;
            float sunRim = pow(oneM, 2.8) * smoothstep(-0.15, 0.80, dot(n, l) + 0.30) * sMap;
            float sssEars = pow(max(clamp(dot(-v, l), 0.0, 1.0), 1e-5), 3.0) * smoothstep(0.45, 1.05, vLocalY) * sMap;
            float innerCore = pow(max(ndv, 1e-5), 1.35);
            float spec = pow(max(clamp(dot(n, safeNorm(l + v)), 0.0, 1.0), 1e-5), 24.0) * 0.14 * sMap;
            vec3 skyFill = skyAmb * ((0.45 + 0.55 * clamp(n.y, 0.0, 1.0)) * 0.38);
            vec3 meadowBounce = gBounce * (clamp(-n.y, 0.0, 1.0) * 0.36 + grassWrap);
            vec3 keyL = SUN_DIRECT * (wrapDiff * 0.36 * vShade * sMap);
            vec3 bodyCol = tint * ((keyL + skyFill + vec3(0.24) * innerCore) * bellyAO + meadowBounce)
                + SUN_DIRECT * ((sunRim * 0.32 + spec) * bellyAO)
                + mix(tint, vec3(1.0, 0.90, 0.72), 0.45) * SUN_DIRECT * (sssEars * 0.28)
                + (tint * 0.5 + skyAmb * 0.25) * (velvet * bellyAO);
            vec3 glowCol = (linEmissive * (0.14 + fresnel * 1.15) + (isAccent ? tint * 0.18 : vec3(0.0))) * mix(0.45, 1.0, bellyAO);
            vec3 creatureCol = bodyCol + glowCol + evalPointLightsShadowed(vWorldP, n, 0.35) * tint * 0.04;
            float bw = clamp(0.18 + fresnel * 0.78 + (isAccent ? 0.14 : 0.0), 0.0, 1.0) * mix(0.40, 1.0, bellyAO);

            if (cloudMorph > 0.001) {
                vec3 puffTop = SUN_DIRECT * 0.50 + vec3(0.28, 0.27, 0.25);
                vec3 puffBase = skyAmb * 0.52 + vec3(0.16, 0.20, 0.30);
                vec3 cloudLit = mix(puffBase, puffTop, smoothstep(-0.35, 0.85, dot(n, l) * 0.68 + n.y * 0.44));
                vec3 silver = SUN_DIRECT * (pow(oneM, 2.4) * 0.30);
                float cm = smoothstep(0.08, 0.64, cloudMorph);
                float tintLeak = (1.0 - smoothstep(0.32, 0.68, cloudMorph)) * 0.26;
                vec3 cloudCol = cloudLit + silver + linAlbedo * tintLeak;
                vec3 mixedCol = mix(creatureCol, cloudCol, cm);
                if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(mixedCol * uExposure)), 1.0);
                else fragColor = vec4(mixedCol, mix(bw, 0.10, cm));
                return;
            }

            if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(creatureCol * uExposure)), 1.0);
            else fragColor = vec4(creatureCol, bw);
        }`, 'char');

    const haloProg = compileGLProgram(gl, `#version 300 es
        precision highp float;
        uniform mat4 uVP;
        uniform vec4 uCamPosTime;
        uniform vec4 uPosRad;
        uniform vec4 uColInt;
        out vec2 vUv;
        out vec3 vColor;
        ${GLSL_COMMON}
        void main() {
            int vid = gl_VertexID;
            vec2 q = vid == 0 ? vec2(-1.0, -1.0) : (vid == 1 ? vec2(1.0, -1.0) : (vid == 2 ? vec2(-1.0, 1.0) : (vid == 3 ? vec2(1.0, -1.0) : (vid == 4 ? vec2(1.0, 1.0) : vec2(-1.0, 1.0)))));
            vec3 center = uPosRad.xyz;
            vec3 toCam = uCamPosTime.xyz - center;
            vec3 cRight = safeNorm(cross(vec3(0.0, 1.0, 0.0), safeNorm(vec3(toCam.x, 0.0, toCam.z))));
            vec3 cFwd = safeNorm(toCam);
            vec3 cUp = safeNorm(cross(cRight, cFwd));
            vec3 wp = center - cFwd * 0.36 + (cRight * q.x + cUp * q.y) * (uPosRad.w * 0.60);
            gl_Position = clipZoToGl(uVP * vec4(wp, 1.0));
            vUv = q;
            vColor = pow(max(uColInt.rgb, vec3(1e-5)), vec3(2.15)) * (uColInt.w * 0.11);
        }`,
        `#version 300 es
        precision highp float;
        in vec2 vUv;
        in vec3 vColor;
        out vec4 fragColor;
        void main() {
            float r2 = dot(vUv, vUv);
            if (r2 >= 1.0) discard;
            float fall = exp(-r2 * 4.2) * (1.0 - r2);
            fragColor = vec4(vColor * fall, 0.0);
        }`, 'halo');

    const particleProg = compileGLProgram(gl, `#version 300 es
        precision highp float;
        uniform mat4 uVP;
        uniform vec4 uCamPosTime;
        uniform vec4 uSunDirInt;
        uniform float uWind;
        out vec2 vUv;
        out vec3 vColor;
        ${GLSL_COMMON}
        ${GLSL_POINT_LIGHTS}
        void main() {
            float fi = float(gl_InstanceID);
            float s0 = hash21(vec2(fi * 1.37, 11.3));
            float s1 = hash21(vec2(fi * 2.13, 37.9));
            float s2 = hash21(vec2(fi * 3.71, 71.1));
            float s3 = hash21(vec2(fi * 5.09, 97.7));

            float t = uCamPosTime.w;
            float baseWx = fract(s0 + t * (0.014 + s2 * 0.018) * uWind) * 24.0 - 12.0 + cos(t * (0.45 + s2 * 0.6) + s1 * 27.1) * 0.35;
            float baseWz = fract(s1 + t * (0.006 + s3 * 0.009) * uWind) * 18.0 - 11.0;
            float pGust = evalWindGust(vec2(baseWx, baseWz), t, uWind);
            float wx = baseWx + pGust * (0.28 + 0.35 * s2);
            float wz = baseWz + pGust * 0.14;
            float wy = 0.40 + s2 * 4.6 + sin(t * (0.65 + s3 * 0.9) + s0 * 31.4) * 0.28 + pGust * 0.18;
            vec3 center = vec3(wx, wy, wz);

            vec3 toCam = uCamPosTime.xyz - center;
            float dist = length(toCam);
            vec3 cFwd = safeNorm(toCam);
            vec3 cRight = safeNorm(cross(vec3(0.0, 1.0, 0.0), cFwd));
            vec3 cUp = safeNorm(cross(cFwd, cRight));
            vec3 sunDir = safeNorm(uSunDirInt.xyz);

            int vid = gl_VertexID;
            vec2 q = vid == 0 ? vec2(-1.0, -1.0) : (vid == 1 ? vec2(1.0, -1.0) : (vid == 2 ? vec2(-1.0, 1.0) : (vid == 3 ? vec2(1.0, -1.0) : (vid == 4 ? vec2(1.0, 1.0) : vec2(-1.0, 1.0)))));
            float rad = (0.016 + s3 * 0.026) * (1.0 + smoothstep(5.5, 1.4, dist) * 2.4);
            vec3 wp = center + (cRight * q.x + cUp * q.y) * rad;

            float shimmer = 0.55 + 0.45 * sin(t * (1.8 + s3 * 2.6) + s0 * 41.2);
            float mie = 0.72 + 0.95 * pow(max(clamp(dot(-cFwd, sunDir), 0.0, 1.0), 1e-5), 2.5);
            float alphaEnv = smoothstep(0.9, 2.2, dist) * (1.0 - smoothstep(13.0, 19.0, dist)) * 0.62;
            vec3 peerGlow = evalPointLightsShadowed(center, vec3(0.0, 1.0, 0.0), 0.9);
            vUv = q;
            vColor = (vec3(1.15, 0.96, 0.62) * (shimmer * mie) + peerGlow * 0.14) * alphaEnv;
            gl_Position = clipZoToGl(uVP * vec4(wp, 1.0));
        }`,
        `#version 300 es
        precision highp float;
        in vec2 vUv;
        in vec3 vColor;
        uniform float uDirectOutput;
        uniform float uExposure;
        out vec4 fragColor;
        ${GLSL_TONEMAP_FUNCS}
        void main() {
            float r2 = dot(vUv, vUv);
            if (r2 >= 1.0) discard;
            float fall = exp(-r2 * 4.8) * (1.0 - r2);
            vec3 c = vColor * fall;
            if (uDirectOutput > 0.5) fragColor = vec4(clamp(acesFilmic(c * uExposure) * 0.85, 0.0, 1.0), 0.0);
            else fragColor = vec4(c, 0.0);
        }`, 'particle');

    const postVs = `#version 300 es
        precision highp float;
        out vec2 vUv;
        void main() {
            vec2 p = gl_VertexID == 0 ? vec2(-1.0, -1.0) : (gl_VertexID == 1 ? vec2(3.0, -1.0) : vec2(-1.0, 3.0));
            vUv = p * 0.5 + 0.5;
            gl_Position = vec4(p, 0.0, 1.0);
        }`;

    const taaProg = compileGLProgram(gl, postVs, `#version 300 es
        precision highp float;
        in vec2 vUv;
        uniform sampler2D uCurr;
        uniform sampler2D uHist;
        uniform sampler2D uDepth;
        uniform mat4 uPrevVP;
        uniform mat4 uCurrInvVP;
        uniform float uReset;
        uniform vec2 uTexel;
        uniform vec2 uRes;
        out vec4 fragColor;
        ${GLSL_TONEMAP_FUNCS}
        void main() {
            vec4 curr = texture(uCurr, vUv);
            vec3 currRgb = max(curr.rgb, vec3(0.0));
            float rawZ = texture(uDepth, vUv).r;
            float zReproj = rawZ >= 0.9998 ? 0.9995 : rawZ;
            vec2 ndc = vUv * 2.0 - 1.0;
            vec4 wp4 = uCurrInvVP * vec4(ndc, zReproj, 1.0);
            vec3 wp = wp4.xyz / max(wp4.w, 1e-5);
            vec4 prevCl = uPrevVP * vec4(wp, 1.0);
            vec2 prevNdc = prevCl.xy / max(prevCl.w, 1e-5);
            vec2 prevUv = prevNdc * 0.5 + 0.5;
            bool oob = prevCl.w <= 1e-4 || prevUv.x < 0.0 || prevUv.x > 1.0 || prevUv.y < 0.0 || prevUv.y > 1.0;
            if (oob || uReset > 0.5) {
                fragColor = vec4(currRgb, curr.a);
                return;
            }
            vec3 m1 = vec3(0.0);
            vec3 m2 = vec3(0.0);
            for (int dy = -1; dy <= 1; dy++) {
                for (int dx = -1; dx <= 1; dx++) {
                    vec2 nuv = clamp(vUv + vec2(float(dx), float(dy)) * uTexel, vec2(0.0), vec2(1.0));
                    vec3 yc = rgbToYCoCg(max(texture(uCurr, nuv).rgb, vec3(0.0)));
                    m1 += yc;
                    m2 += yc * yc;
                }
            }
            vec3 mean = m1 / 9.0;
            vec3 varC = max(m2 / 9.0 - mean * mean, vec3(0.0));
            vec3 stddev = sqrt(varC) * 1.15;
            vec3 histRgb = max(texture(uHist, prevUv).rgb, vec3(0.0));
            vec3 histYc = clamp(rgbToYCoCg(histRgb), mean - stddev, mean + stddev);
            vec3 clippedHist = ycocgToRgb(histYc);
            float velPx = length((vUv - prevUv) * uRes);
            float alpha = mix(0.14, 0.40, clamp(velPx * 0.25, 0.0, 1.0));
            fragColor = vec4(mix(clippedHist, currRgb, alpha), curr.a);
        }`, 'taa');

    const extractProg = compileGLProgram(gl, postVs, `#version 300 es
        precision highp float;
        in vec2 vUv;
        uniform sampler2D uSrc;
        uniform vec2 uTexel;
        out vec4 fragColor;
        ${GLSL_TONEMAP_FUNCS}
        void main() {
            vec4 s0 = texture(uSrc, vUv);
            vec4 s1 = texture(uSrc, clamp(vUv + vec2(-uTexel.x, -uTexel.y), vec2(0.0), vec2(1.0)));
            vec4 s2 = texture(uSrc, clamp(vUv + vec2(uTexel.x, -uTexel.y), vec2(0.0), vec2(1.0)));
            vec4 s3 = texture(uSrc, clamp(vUv + vec2(-uTexel.x, uTexel.y), vec2(0.0), vec2(1.0)));
            vec4 s4 = texture(uSrc, clamp(vUv + vec2(uTexel.x, uTexel.y), vec2(0.0), vec2(1.0)));
            vec3 c0 = max(s0.rgb, vec3(0.0)) * clamp(s0.a, 0.0, 1.0);
            vec3 c1 = max(s1.rgb, vec3(0.0)) * clamp(s1.a, 0.0, 1.0);
            vec3 c2 = max(s2.rgb, vec3(0.0)) * clamp(s2.a, 0.0, 1.0);
            vec3 c3 = max(s3.rgb, vec3(0.0)) * clamp(s3.a, 0.0, 1.0);
            vec3 c4 = max(s4.rgb, vec3(0.0)) * clamp(s4.a, 0.0, 1.0);
            float w0 = 1.0 / (1.0 + lumaHdr(c0));
            float w1 = 1.0 / (1.0 + lumaHdr(c1));
            float w2 = 1.0 / (1.0 + lumaHdr(c2));
            float w3 = 1.0 / (1.0 + lumaHdr(c3));
            float w4 = 1.0 / (1.0 + lumaHdr(c4));
            vec3 outC = (c0 * w0 * 2.0 + c1 * w1 + c2 * w2 + c3 * w3 + c4 * w4) / max(w0 * 2.0 + w1 + w2 + w3 + w4, 1e-4);
            fragColor = vec4(outC, 1.0);
        }`, 'extract');

    const kawaseDownProg = compileGLProgram(gl, postVs, `#version 300 es
        precision highp float;
        in vec2 vUv;
        uniform sampler2D uSrc;
        uniform vec2 uHalfPx;
        out vec4 fragColor;
        void main() {
            vec3 sum = texture(uSrc, vUv).rgb * 4.0;
            sum += texture(uSrc, clamp(vUv + vec2(-uHalfPx.x, -uHalfPx.y), vec2(0.0), vec2(1.0))).rgb;
            sum += texture(uSrc, clamp(vUv + vec2(uHalfPx.x, -uHalfPx.y), vec2(0.0), vec2(1.0))).rgb;
            sum += texture(uSrc, clamp(vUv + vec2(-uHalfPx.x, uHalfPx.y), vec2(0.0), vec2(1.0))).rgb;
            sum += texture(uSrc, clamp(vUv + vec2(uHalfPx.x, uHalfPx.y), vec2(0.0), vec2(1.0))).rgb;
            fragColor = vec4(sum * 0.125, 1.0);
        }`, 'kawaseDown');

    const kawaseUpProg = compileGLProgram(gl, postVs, `#version 300 es
        precision highp float;
        in vec2 vUv;
        uniform sampler2D uSrc;
        uniform vec2 uHalfPx;
        uniform float uWeight;
        out vec4 fragColor;
        void main() {
            vec2 h = uHalfPx;
            vec3 sum = texture(uSrc, clamp(vUv + vec2(-h.x * 2.0, 0.0), vec2(0.0), vec2(1.0))).rgb;
            sum += texture(uSrc, clamp(vUv + vec2(-h.x, h.y), vec2(0.0), vec2(1.0))).rgb * 2.0;
            sum += texture(uSrc, clamp(vUv + vec2(0.0, h.y * 2.0), vec2(0.0), vec2(1.0))).rgb;
            sum += texture(uSrc, clamp(vUv + vec2(h.x, h.y), vec2(0.0), vec2(1.0))).rgb * 2.0;
            sum += texture(uSrc, clamp(vUv + vec2(h.x * 2.0, 0.0), vec2(0.0), vec2(1.0))).rgb;
            sum += texture(uSrc, clamp(vUv + vec2(h.x, -h.y), vec2(0.0), vec2(1.0))).rgb * 2.0;
            sum += texture(uSrc, clamp(vUv + vec2(0.0, -h.y * 2.0), vec2(0.0), vec2(1.0))).rgb;
            sum += texture(uSrc, clamp(vUv + vec2(-h.x, -h.y), vec2(0.0), vec2(1.0))).rgb * 2.0;
            fragColor = vec4(sum * (uWeight / 12.0), 1.0);
        }`, 'kawaseUp');

    const blurProg = compileGLProgram(gl, postVs, `#version 300 es
        precision highp float;
        in vec2 vUv;
        uniform sampler2D uSrc;
        uniform vec2 uStep;
        out vec4 fragColor;
        void main() {
            vec3 acc = texture(uSrc, vUv).rgb * 0.227027;
            acc += texture(uSrc, vUv + uStep * 1.384615).rgb * 0.316216;
            acc += texture(uSrc, vUv - uStep * 1.384615).rgb * 0.316216;
            acc += texture(uSrc, vUv + uStep * 3.230769).rgb * 0.070270;
            acc += texture(uSrc, vUv - uStep * 3.230769).rgb * 0.070270;
            fragColor = vec4(acc, 1.0);
        }`, 'blur');

    const tonemapProg = compileGLProgram(gl, postVs, `#version 300 es
        precision highp float;
        in vec2 vUv;
        uniform sampler2D uHdr;
        uniform sampler2D uBloom;
        uniform sampler2D uDepth;
        uniform sampler2D uDof;
        uniform float uHasDepth;
        uniform vec2 uNearFar;
        uniform vec2 uTexel;
        uniform vec3 uCamPos;
        uniform vec4 uSunUvInfo;
        uniform float uBloomStrength;
        uniform vec3 uBloomTint;
        uniform float uExposure;
        out vec4 fragColor;
        ${GLSL_TONEMAP_FUNCS}
        float ignJitter(vec2 px) {
            return fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));
        }
        float linearizeDepth(float z, float zNear, float zFar) {
            return (zNear * zFar) / max(zFar - z * (zFar - zNear), 1e-4);
        }
        void main() {
            vec4 hdr = texture(uHdr, vUv);
            float eyeMask = clamp(-hdr.a, 0.0, 1.0);
            vec3 sceneCol = max(hdr.rgb, vec3(0.0));
            vec3 shafts = vec3(0.0);

            if (uHasDepth > 0.5) {
                float zNear = max(uNearFar.x, 0.05);
                float zFar = max(uNearFar.y, 20.0);
                float rawZ = texture(uDepth, vUv).r;
                float linZ = linearizeDepth(rawZ, zNear, zFar);
                float focusZ = clamp(length(uCamPos - vec3(0.0, 0.98, -0.15)), 3.2, 28.0);
                float deadFg = 0.14 * focusZ;
                float deadBg = 0.28 * focusZ;
                float fgCoC = smoothstep(focusZ - deadFg, max(focusZ - 0.62 * focusZ, 0.2), linZ) * 0.96;
                float bgStart = focusZ + deadBg;
                float bgNorm = clamp((linZ - bgStart) / max(linZ + focusZ * 0.35, 1.0), 0.0, 1.0);
                float distScale = clamp(9.2 / max(focusZ, 3.2), 0.42, 1.10);
                float rawBg = bgNorm * bgNorm * 0.62 * distScale;
                float bgCoC = rawZ >= 0.9998 ? min(0.07 * distScale, 0.08) : rawBg;

                float fgDil = 0.0;
                for (int di = 0; di < 8; di++) {
                    float angD = float(di) * 0.78539816;
                    vec2 dUv = clamp(vUv + vec2(cos(angD), sin(angD)) * uTexel * 6.5, vec2(0.0), vec2(1.0));
                    float sz = linearizeDepth(texture(uDepth, dUv).r, zNear, zFar);
                    if (sz < linZ - 0.15) {
                        float nFg = smoothstep(focusZ - deadFg, max(focusZ - 0.62 * focusZ, 0.2), sz) * 0.96;
                        fgDil = max(fgDil, nFg * 0.78);
                    }
                }
                float fgEff = max(fgCoC, fgDil);
                float coc = max(fgEff, bgCoC) * (1.0 - eyeMask);
                float rot = ignJitter(gl_FragCoord.xy) * 6.2831853;
                if (coc > 0.008) {
                    const float GOLDEN_ANGLE = 2.39996323;
                    float maxRad = coc * 14.5;
                    bool gatherBg = bgCoC > fgEff;
                    float centerW = 1.0 - smoothstep(0.08, 0.45, coc) * 0.68;
                    vec3 discAcc = sceneCol * centerW;
                    float wSum = centerW;
                    for (int i = 0; i < 32; i++) {
                        float fi = float(i) + 0.5;
                        float ang = fi * GOLDEN_ANGLE + rot;
                        float apMod = 1.0 + 0.06 * cos(6.0 * ang);
                        float rTap = sqrt(fi / 32.0) * maxRad * apMod;
                        vec2 sUv = clamp(vUv + vec2(cos(ang), sin(ang)) * uTexel * rTap, vec2(0.0), vec2(1.0));
                        float sZ = linearizeDepth(texture(uDepth, sUv).r, zNear, zFar);
                        float depthOk = gatherBg ? smoothstep(focusZ + deadBg * 0.25, bgStart + 0.6, sZ) : 1.0;
                        vec3 sCol = max(texture(uHdr, sUv).rgb, vec3(0.0));
                        float wLuma = 1.0 + smoothstep(0.65, 2.2, lumaHdr(sCol)) * 1.4;
                        float tapW = mix(0.02, 1.0, depthOk) * wLuma;
                        discAcc += sCol * tapW;
                        wSum += tapW;
                    }
                    discAcc /= max(wSum, 1e-4);
                    vec2 dUv0 = vec2(cos(rot), sin(rot)) * uTexel * 1.35;
                    vec2 dUv1 = vec2(-dUv0.y, dUv0.x);
                    vec3 wideBlur = max((
                        texture(uDof, clamp(vUv + dUv0, vec2(0.0), vec2(1.0))).rgb +
                        texture(uDof, clamp(vUv - dUv0, vec2(0.0), vec2(1.0))).rgb +
                        texture(uDof, clamp(vUv + dUv1, vec2(0.0), vec2(1.0))).rgb +
                        texture(uDof, clamp(vUv - dUv1, vec2(0.0), vec2(1.0))).rgb
                    ) * 0.25, vec3(0.0));
                    float bgClean = clamp(wSum / 33.0, 0.0, 1.0);
                    float wideW = smoothstep(0.54, 0.96, coc) * (gatherBg ? smoothstep(0.68, 0.96, bgClean) : 0.72);
                    sceneCol = mix(discAcc, wideBlur, wideW);
                }

                float sunFace = uSunUvInfo.z;
                if (sunFace > 0.02) {
                    vec2 sunUv = uSunUvInfo.xy;
                    vec2 deltaS = (sunUv - vUv) * (0.78 / 12.0);
                    vec2 sUv = vUv + deltaS * ignJitter(gl_FragCoord.xy + vec2(17.3, 9.1));
                    float decay = 1.0;
                    float sAcc = 0.0;
                    for (int si = 0; si < 12; si++) {
                        sUv = clamp(sUv + deltaS, vec2(0.0), vec2(1.0));
                        float sz = texture(uDepth, sUv).r;
                        float skyHit = sz >= 0.9995 ? 1.0 : 0.0;
                        float sl = lumaHdr(texture(uHdr, sUv).rgb);
                        sAcc += skyHit * clamp(sl - 0.55, 0.0, 2.5) * decay;
                        decay *= 0.88;
                    }
                    shafts = vec3(1.00, 0.90, 0.72) * (sAcc * (sunFace * 0.026));
                }
            }

            vec3 bloom = texture(uBloom, vUv).rgb;
            float bs = uBloomStrength * 0.56 * (1.0 - eyeMask * 0.96);
            vec3 col = sceneCol + bloom * uBloomTint * bs + shafts;
            col = agxPunchy(col * uExposure);
            vec2 vuv = (vUv - vec2(0.5, 0.52)) * vec2(1.05, 1.0);
            col *= 1.0 - smoothstep(0.45, 0.98, dot(vuv, vuv)) * 0.14;
            fragColor = vec4(linearToSrgb(col), 1.0);
        }`, 'tonemap');

    // Uniform location cache helper
    const cacheLocs = (prog, names) => {
        const out = {};
        for (const n of names) out[n] = gl.getUniformLocation(prog, n);
        return out;
    };

    const skyU = cacheLocs(skyProg, ['uInvVP', 'uCamPosTime', 'uSunDirInt', 'uSkyZenith', 'uSkyHorizon', 'uFogCol', 'uCloudPull', 'uCloudCells', 'uCloudBake', 'uDirectOutput', 'uExposure']);
    const lowCloudU = cacheLocs(lowCloudProg, ['uVP', 'uInvVP', 'uCamPosTime', 'uSunDirInt', 'uSkyZenith', 'uSkyHorizon', 'uFogCol', 'uCloudPull', 'uCloudCells', 'uDirectOutput', 'uExposure']);
    const hillsU = cacheLocs(hillsProg, ['uVP', 'uCamPosTime', 'uSunDirInt', 'uSkyZenith', 'uSkyHorizon', 'uFogCol', 'uGroundAmbExp', 'uWind', 'uDirectOutput', 'uExposure']);
    const shadowTerrainU = cacheLocs(shadowTerrainProg, ['uCamPosTime', 'uSunDirInt', 'uWind']);
    const shadowCharU = cacheLocs(shadowCharProg, ['uModel', 'uEmissiveMetal', 'uSunDirInt']);
    const terrainU = cacheLocs(terrainProg, ['uVP', 'uCamPosTime', 'uSunDirInt', 'uSkyZenith', 'uSkyHorizon', 'uGroundAmbExp', 'uFogCol', 'uWind', 'uShadowMap', 'uDirectOutput', 'uLightCount', 'uLightPosRad', 'uLightColInt']);
    const grassU = cacheLocs(grassProg, ['uVP', 'uCamPosTime', 'uSunDirInt', 'uSkyZenith', 'uSkyHorizon', 'uCursorRad', 'uWind', 'uBendTex', 'uShadowMap', 'uFogCol', 'uDirectOutput', 'uExposure', 'uLightCount', 'uLightPosRad', 'uLightColInt']);
    const charU = cacheLocs(charProg, ['uVP', 'uModel', 'uTime', 'uWind', 'uCursorRad', 'uCamPosTime', 'uSunDirInt', 'uFogCol', 'uGroundAmbExp', 'uAlbedoRough', 'uEmissiveMetal', 'uParams', 'uShadowMap', 'uDirectOutput', 'uExposure', 'uLightCount', 'uLightPosRad', 'uLightColInt']);
    const haloU = cacheLocs(haloProg, ['uVP', 'uCamPosTime', 'uPosRad', 'uColInt']);
    const particleU = cacheLocs(particleProg, ['uVP', 'uCamPosTime', 'uSunDirInt', 'uWind', 'uLightCount', 'uLightPosRad', 'uLightColInt', 'uDirectOutput', 'uExposure']);
    const taaU = cacheLocs(taaProg, ['uCurr', 'uHist', 'uDepth', 'uPrevVP', 'uCurrInvVP', 'uReset', 'uTexel', 'uRes']);
    const extractU = cacheLocs(extractProg, ['uSrc', 'uTexel']);
    const kawaseDownU = cacheLocs(kawaseDownProg, ['uSrc', 'uHalfPx']);
    const kawaseUpU = cacheLocs(kawaseUpProg, ['uSrc', 'uHalfPx', 'uWeight']);
    const blurU = cacheLocs(blurProg, ['uSrc', 'uStep']);
    const tonemapU = cacheLocs(tonemapProg, ['uHdr', 'uBloom', 'uDepth', 'uDof', 'uHasDepth', 'uNearFar', 'uTexel', 'uCamPos', 'uSunUvInfo', 'uBloomStrength', 'uBloomTint', 'uExposure']);

    // Fixed directional sun shadow map (2048 desktop, 1024 mobile) with hardware PCF comparison.
    const SHADOW_DIM = isMobileViewport() ? 1024 : 2048;
    const shadowGLTex = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, shadowGLTex);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.DEPTH_COMPONENT24, SHADOW_DIM, SHADOW_DIM, 0, gl.DEPTH_COMPONENT, gl.UNSIGNED_INT, null);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_COMPARE_FUNC, gl.LEQUAL);
    const shadowFbo = gl.createFramebuffer();
    gl.bindFramebuffer(gl.FRAMEBUFFER, shadowFbo);
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.TEXTURE_2D, shadowGLTex, 0);
    gl.drawBuffers([gl.NONE]);
    gl.readBuffer(gl.NONE);
    const shadowReady = gl.checkFramebufferStatus(gl.FRAMEBUFFER) === gl.FRAMEBUFFER_COMPLETE;
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.bindTexture(gl.TEXTURE_2D, null);

    const bendGLTex = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, bendGLTex);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, BEND_GRID_DIM, BEND_GRID_DIM, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);

    const cloudVolsGL = getCloudVolumes();
    const cnGL = cloudVolsGL.cells.size;
    gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);
    const cloudCellsGLTex = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_3D, cloudCellsGLTex);
    gl.texImage3D(gl.TEXTURE_3D, 0, gl.RGBA8, cnGL, cnGL, cnGL, 0, gl.RGBA, gl.UNSIGNED_BYTE, cloudVolsGL.cells.data);
    gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_WRAP_S, gl.REPEAT);
    gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_WRAP_T, gl.REPEAT);
    gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_WRAP_R, gl.REPEAT);

    const cloudBakeGLTex = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_3D, cloudBakeGLTex);
    for (let lv = 0; lv < cloudVolsGL.bakeMips.length; lv++) {
        const m = cloudVolsGL.bakeMips[lv];
        gl.texImage3D(gl.TEXTURE_3D, lv, gl.RGBA8, m.w, m.h, m.d, 0, gl.RGBA, gl.UNSIGNED_BYTE, m.data);
    }
    gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_BASE_LEVEL, 0);
    gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_MAX_LEVEL, cloudVolsGL.bakeMips.length - 1);
    gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
    gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_WRAP_R, gl.CLAMP_TO_EDGE);
    gl.bindTexture(gl.TEXTURE_3D, null);

    // Geometry VAOs
    const meshVao = gl.createVertexArray();
    gl.bindVertexArray(meshVao);
    const vb = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, vb);
    gl.bufferData(gl.ARRAY_BUFFER, geometry.vertices, gl.STATIC_DRAW);
    const ib = gl.createBuffer();
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, ib);
    gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, geometry.indices, gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 4, gl.FLOAT, false, 48, 0);
    gl.enableVertexAttribArray(1);
    gl.vertexAttribPointer(1, 4, gl.FLOAT, false, 48, 16);
    gl.enableVertexAttribArray(2);
    gl.vertexAttribPointer(2, 4, gl.FLOAT, false, 48, 32);

    const grassVao = gl.createVertexArray();
    gl.bindVertexArray(grassVao);
    const grassBuf = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, grassBuf);
    gl.bufferData(gl.ARRAY_BUFFER, 40960 * 32, gl.DYNAMIC_DRAW);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribPointer(0, 4, gl.FLOAT, false, 32, 0);
    gl.vertexAttribDivisor(0, 1);
    gl.enableVertexAttribArray(1);
    gl.vertexAttribPointer(1, 4, gl.FLOAT, false, 32, 16);
    gl.vertexAttribDivisor(1, 1);

    const emptyVao = gl.createVertexArray();
    gl.bindVertexArray(null);

    const createTarget = (w, h, withDepth) => {
        const tex = gl.createTexture();
        gl.bindTexture(gl.TEXTURE_2D, tex);
        gl.texImage2D(gl.TEXTURE_2D, 0, hdrInternal, w, h, 0, gl.RGBA, hdrType, null);
        const filter = hdrLinear ? gl.LINEAR : gl.NEAREST;
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, filter);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, filter);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
        const fbo = gl.createFramebuffer();
        gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
        gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, tex, 0);
        let rbo = null;
        let depthTex = null;
        if (withDepth) {
            depthTex = gl.createTexture();
            gl.bindTexture(gl.TEXTURE_2D, depthTex);
            gl.texImage2D(gl.TEXTURE_2D, 0, gl.DEPTH_COMPONENT24, w, h, 0, gl.DEPTH_COMPONENT, gl.UNSIGNED_INT, null);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
            gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.TEXTURE_2D, depthTex, 0);
            if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) {
                gl.deleteTexture(depthTex);
                depthTex = null;
                rbo = gl.createRenderbuffer();
                gl.bindRenderbuffer(gl.RENDERBUFFER, rbo);
                gl.renderbufferStorage(gl.RENDERBUFFER, gl.DEPTH_COMPONENT24, w, h);
                gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, rbo);
            }
        }
        const ok = gl.checkFramebufferStatus(gl.FRAMEBUFFER) === gl.FRAMEBUFFER_COMPLETE;
        gl.bindFramebuffer(gl.FRAMEBUFFER, null);
        return { tex, depthTex, fbo, rbo, ok };
    };

    const freeTarget = (t) => {
        if (!t) return;
        if (t.tex) gl.deleteTexture(t.tex);
        if (t.depthTex) gl.deleteTexture(t.depthTex);
        if (t.rbo) gl.deleteRenderbuffer(t.rbo);
        if (t.fbo) gl.deleteFramebuffer(t.fbo);
    };

    let hdrT = null;
    let taaA = null;
    let taaB = null;
    let bloomHalf = null;
    let bloomQtr = null;
    let bloomEighth = null;
    let dofA = null;
    let dofB = null;
    let fboReady = false;
    let curW = 0;
    let curH = 0;
    let hw = 1, hh = 1;
    let qw = 1, qh = 1;
    let ew = 1, eh = 1;
    let dw = 1, dh = 1;
    let grassBufCap = 32768;
    let lost = false;
    let frameIdx = 0;
    let taaValid = false;
    const prevVP = new Float32Array(16);
    const uniformsJ = new Float32Array(72);
    const postExtraData = new Float32Array(40);

    canvas.addEventListener('webglcontextlost', (e) => {
        e.preventDefault();
        lost = true;
    });

    const resize = (w, h) => {
        const nw = Math.max(1, Math.floor(w));
        const nh = Math.max(1, Math.floor(h));
        if (nw === curW && nh === curH && (fboReady || !useHdr)) return;
        curW = nw;
        curH = nh;
        canvas.width = nw;
        canvas.height = nh;
        taaValid = false;
        freeTarget(hdrT);
        freeTarget(taaA);
        freeTarget(taaB);
        freeTarget(bloomHalf);
        freeTarget(bloomQtr);
        freeTarget(bloomEighth);
        freeTarget(dofA);
        freeTarget(dofB);
        fboReady = false;
        if (useHdr) {
            hw = Math.max(1, Math.floor(nw * 0.5));
            hh = Math.max(1, Math.floor(nh * 0.5));
            qw = Math.max(1, Math.floor(hw * 0.5));
            qh = Math.max(1, Math.floor(hh * 0.5));
            ew = Math.max(1, Math.floor(qw * 0.5));
            eh = Math.max(1, Math.floor(qh * 0.5));
            dw = hw;
            dh = hh;
            hdrT = createTarget(nw, nh, true);
            taaA = createTarget(nw, nh, false);
            taaB = createTarget(nw, nh, false);
            bloomHalf = createTarget(hw, hh, false);
            bloomQtr = createTarget(qw, qh, false);
            bloomEighth = createTarget(ew, eh, false);
            dofA = createTarget(dw, dh, false);
            dofB = createTarget(dw, dh, false);
            fboReady = hdrT.ok && taaA.ok && taaB.ok && bloomHalf.ok && bloomQtr.ok && bloomEighth.ok && dofA.ok && dofB.ok;
            if (!fboReady) {
                freeTarget(hdrT); freeTarget(taaA); freeTarget(taaB);
                freeTarget(bloomHalf); freeTarget(bloomQtr); freeTarget(bloomEighth);
                freeTarget(dofA); freeTarget(dofB);
                hdrT = taaA = taaB = bloomHalf = bloomQtr = bloomEighth = dofA = dofB = null;
            }
        }
    };

    const lightPosBuf = new Float32Array(MAX_POINT_LIGHTS_GL * 4);
    const lightColBuf = new Float32Array(MAX_POINT_LIGHTS_GL * 4);

    const uploadLights = (locs, count) => {
        if (locs.uLightCount) gl.uniform1i(locs.uLightCount, count);
        if (count > 0 && locs.uLightPosRad) gl.uniform4fv(locs.uLightPosRad, lightPosBuf);
        if (count > 0 && locs.uLightColInt) gl.uniform4fv(locs.uLightColInt, lightColBuf);
    };

    const render = (frame) => {
        if (lost) return;
        const taaReset = !taaValid;
        updatePostExtraAndJitter(frame.uniforms, curW, curH, frameIdx, prevVP, taaReset, uniformsJ, postExtraData, false);
        const u = fboReady ? uniformsJ : frame.uniforms;
        const directOut = fboReady ? 0.0 : 1.0;
        const vp = u.subarray(0, 16);
        const invVp = u.subarray(16, 32);
        const camPosTime = u.subarray(32, 36);
        const sunDirInt = u.subarray(36, 40);
        const skyZenith = u.subarray(40, 44);
        const skyHorizon = u.subarray(44, 48);
        const groundAmbExp = u.subarray(48, 52);
        const wind = u[54];
        const fogCol = u.subarray(56, 60);
        const bloomTint = u.subarray(60, 63);
        const zNear = u[59];
        const zFar = u[63];
        const cursorRad = u.subarray(64, 68);
        const cloudPull = u.subarray(68, 72);
        const exposure = groundAmbExp[3];

        if (frame.bendBytes) {
            gl.activeTexture(gl.TEXTURE4);
            gl.bindTexture(gl.TEXTURE_2D, bendGLTex);
            gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, BEND_GRID_DIM, BEND_GRID_DIM, gl.RGBA, gl.UNSIGNED_BYTE, frame.bendBytes);
            gl.activeTexture(gl.TEXTURE0);
        }

        const lc = Math.min(frame.pointLightCount, MAX_POINT_LIGHTS_GL);
        for (let i = 0; i < lc; i++) {
            const src = i * 8;
            const dst = i * 4;
            lightPosBuf[dst] = frame.pointLights[src];
            lightPosBuf[dst + 1] = frame.pointLights[src + 1];
            lightPosBuf[dst + 2] = frame.pointLights[src + 2];
            lightPosBuf[dst + 3] = frame.pointLights[src + 3];
            lightColBuf[dst] = frame.pointLights[src + 4];
            lightColBuf[dst + 1] = frame.pointLights[src + 5];
            lightColBuf[dst + 2] = frame.pointLights[src + 6];
            lightColBuf[dst + 3] = frame.pointLights[src + 7];
        }

        if (frame.grassInstanceCount > grassBufCap) {
            grassBufCap = Math.ceil(frame.grassInstanceCount * 1.5);
            gl.bindBuffer(gl.ARRAY_BUFFER, grassBuf);
            gl.bufferData(gl.ARRAY_BUFFER, grassBufCap * 32, gl.DYNAMIC_DRAW);
        }
        if (frame.grassInstanceCount > 0) {
            gl.bindBuffer(gl.ARRAY_BUFFER, grassBuf);
            gl.bufferSubData(gl.ARRAY_BUFFER, 0, frame.grassInstances.subarray(0, frame.grassInstanceCount * 8));
        }

        // Pass 0: 2048x2048 Directional Sun Shadow Map (alpha-tested foliage + swaying trees + companions).
        if (shadowReady) {
            gl.activeTexture(gl.TEXTURE7);
            gl.bindTexture(gl.TEXTURE_2D, null);
            gl.activeTexture(gl.TEXTURE0);
            gl.bindFramebuffer(gl.FRAMEBUFFER, shadowFbo);
            gl.viewport(0, 0, SHADOW_DIM, SHADOW_DIM);
            gl.disable(gl.CULL_FACE);
            gl.disable(gl.BLEND);
            gl.enable(gl.DEPTH_TEST);
            gl.depthMask(true);
            gl.depthFunc(gl.LEQUAL);
            gl.clearDepth(1.0);
            gl.clear(gl.DEPTH_BUFFER_BIT);
            gl.colorMask(false, false, false, false);
            gl.bindVertexArray(meshVao);
            for (const dc of frame.drawCommands) {
                if (dc.pipelineKind === PIPE_TERRAIN) {
                    gl.useProgram(shadowTerrainProg);
                    gl.uniform4fv(shadowTerrainU.uCamPosTime, camPosTime);
                    gl.uniform4fv(shadowTerrainU.uSunDirInt, sunDirInt);
                    gl.uniform1f(shadowTerrainU.uWind, wind);
                    gl.drawElements(gl.TRIANGLES, dc.indexCount, gl.UNSIGNED_INT, dc.firstIndex * 4);
                } else if (dc.pipelineKind === PIPE_CHARACTER_OPAQUE) {
                    const mOff = dc.firstInstance * FLOAT_STRIDE_MESH_INST;
                    gl.useProgram(shadowCharProg);
                    gl.uniformMatrix4fv(shadowCharU.uModel, false, frame.meshInstances.subarray(mOff, mOff + 16));
                    gl.uniform4fv(shadowCharU.uEmissiveMetal, frame.meshInstances.subarray(mOff + 20, mOff + 24));
                    gl.uniform4fv(shadowCharU.uSunDirInt, sunDirInt);
                    gl.drawElements(gl.TRIANGLES, dc.indexCount, gl.UNSIGNED_INT, dc.firstIndex * 4);
                }
            }
            gl.colorMask(true, true, true, true);
        }

        // Bind directional shadow map on unit 7 for main scene shading.
        gl.activeTexture(gl.TEXTURE7);
        gl.bindTexture(gl.TEXTURE_2D, shadowGLTex);
        gl.activeTexture(gl.TEXTURE0);

        // Pass 1: HDR Scene Rendering.
        gl.bindFramebuffer(gl.FRAMEBUFFER, fboReady ? hdrT.fbo : null);
        gl.viewport(0, 0, curW, curH);
        gl.disable(gl.CULL_FACE);
        gl.disable(gl.BLEND);
        gl.enable(gl.DEPTH_TEST);
        gl.depthMask(true);
        gl.depthFunc(gl.LEQUAL);
        gl.clearColor(0.14, 0.28, 0.56, 0.0);
        gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);

        let hasSky = false;
        for (const dc of frame.drawCommands) {
            if (dc.pipelineKind === PIPE_SKY) {
                hasSky = true;
            } else if (dc.pipelineKind === PIPE_DISTANT_HILLS) {
                gl.useProgram(hillsProg);
                gl.uniformMatrix4fv(hillsU.uVP, false, vp);
                gl.uniform4fv(hillsU.uCamPosTime, camPosTime);
                gl.uniform4fv(hillsU.uSunDirInt, sunDirInt);
                gl.uniform4fv(hillsU.uSkyZenith, skyZenith);
                gl.uniform4fv(hillsU.uSkyHorizon, skyHorizon);
                gl.uniform4fv(hillsU.uFogCol, fogCol);
                gl.uniform4fv(hillsU.uGroundAmbExp, groundAmbExp);
                gl.uniform1f(hillsU.uWind, wind);
                gl.uniform1f(hillsU.uDirectOutput, directOut);
                gl.uniform1f(hillsU.uExposure, exposure);
                gl.bindVertexArray(meshVao);
                gl.drawElements(gl.TRIANGLES, dc.indexCount, gl.UNSIGNED_INT, dc.firstIndex * 4);
            } else if (dc.pipelineKind === PIPE_TERRAIN) {
                gl.useProgram(terrainProg);
                gl.uniformMatrix4fv(terrainU.uVP, false, vp);
                gl.uniform4fv(terrainU.uCamPosTime, camPosTime);
                gl.uniform4fv(terrainU.uSunDirInt, sunDirInt);
                gl.uniform4fv(terrainU.uSkyZenith, skyZenith);
                gl.uniform4fv(terrainU.uSkyHorizon, skyHorizon);
                gl.uniform4fv(terrainU.uGroundAmbExp, groundAmbExp);
                gl.uniform4fv(terrainU.uFogCol, fogCol);
                gl.uniform1f(terrainU.uWind, wind);
                gl.uniform1i(terrainU.uShadowMap, 7);
                gl.uniform1f(terrainU.uDirectOutput, directOut);
                uploadLights(terrainU, lc);
                gl.bindVertexArray(meshVao);
                gl.drawElements(gl.TRIANGLES, dc.indexCount, gl.UNSIGNED_INT, dc.firstIndex * 4);
            } else if (dc.pipelineKind === PIPE_GRASS_INSTANCED && dc.instanceCount > 0) {
                gl.useProgram(grassProg);
                gl.uniformMatrix4fv(grassU.uVP, false, vp);
                gl.uniform4fv(grassU.uCamPosTime, camPosTime);
                gl.uniform4fv(grassU.uSunDirInt, sunDirInt);
                gl.uniform4fv(grassU.uSkyZenith, skyZenith);
                gl.uniform4fv(grassU.uSkyHorizon, skyHorizon);
                gl.uniform4fv(grassU.uCursorRad, cursorRad);
                gl.uniform1f(grassU.uWind, wind);
                gl.activeTexture(gl.TEXTURE4);
                gl.bindTexture(gl.TEXTURE_2D, bendGLTex);
                gl.uniform1i(grassU.uBendTex, 4);
                gl.uniform1i(grassU.uShadowMap, 7);
                gl.uniform4fv(grassU.uFogCol, fogCol);
                gl.uniform1f(grassU.uDirectOutput, directOut);
                gl.uniform1f(grassU.uExposure, exposure);
                uploadLights(grassU, lc);
                gl.bindVertexArray(grassVao);
                gl.drawArraysInstanced(gl.TRIANGLES, 0, 45, dc.instanceCount);
            } else if (dc.pipelineKind === PIPE_CHARACTER_OPAQUE) {
                const mOff = dc.firstInstance * FLOAT_STRIDE_MESH_INST;
                gl.useProgram(charProg);
                gl.uniformMatrix4fv(charU.uVP, false, vp);
                gl.uniformMatrix4fv(charU.uModel, false, frame.meshInstances.subarray(mOff, mOff + 16));
                gl.uniform1f(charU.uTime, camPosTime[3]);
                gl.uniform1f(charU.uWind, wind);
                gl.uniform4fv(charU.uCursorRad, cursorRad);
                gl.uniform4fv(charU.uAlbedoRough, frame.meshInstances.subarray(mOff + 16, mOff + 20));
                gl.uniform4fv(charU.uEmissiveMetal, frame.meshInstances.subarray(mOff + 20, mOff + 24));
                gl.uniform4fv(charU.uParams, frame.meshInstances.subarray(mOff + 24, mOff + 28));
                gl.uniform4fv(charU.uCamPosTime, camPosTime);
                gl.uniform4fv(charU.uSunDirInt, sunDirInt);
                gl.uniform4fv(charU.uFogCol, fogCol);
                gl.uniform4fv(charU.uGroundAmbExp, groundAmbExp);
                gl.uniform1i(charU.uShadowMap, 7);
                gl.uniform1f(charU.uDirectOutput, directOut);
                gl.uniform1f(charU.uExposure, exposure);
                uploadLights(charU, lc);
                gl.bindVertexArray(meshVao);
                gl.drawElements(gl.TRIANGLES, dc.indexCount, gl.UNSIGNED_INT, dc.firstIndex * 4);
            }
        }

        if (hasSky) {
            gl.depthMask(false);
            gl.depthFunc(gl.LEQUAL);
            gl.useProgram(skyProg);
            gl.uniformMatrix4fv(skyU.uInvVP, false, invVp);
            gl.uniform4fv(skyU.uCamPosTime, camPosTime);
            gl.uniform4fv(skyU.uSunDirInt, sunDirInt);
            gl.uniform4fv(skyU.uSkyZenith, skyZenith);
            gl.uniform4fv(skyU.uSkyHorizon, skyHorizon);
            gl.uniform4fv(skyU.uFogCol, fogCol);
            gl.uniform4fv(skyU.uCloudPull, cloudPull);
            gl.activeTexture(gl.TEXTURE5);
            gl.bindTexture(gl.TEXTURE_3D, cloudCellsGLTex);
            gl.uniform1i(skyU.uCloudCells, 5);
            gl.activeTexture(gl.TEXTURE6);
            gl.bindTexture(gl.TEXTURE_3D, cloudBakeGLTex);
            gl.uniform1i(skyU.uCloudBake, 6);
            gl.uniform1f(skyU.uDirectOutput, directOut);
            gl.uniform1f(skyU.uExposure, exposure);
            gl.bindVertexArray(emptyVao);
            gl.drawArrays(gl.TRIANGLES, 0, 3);
            gl.depthMask(true);
            gl.depthFunc(gl.LEQUAL);
        }

        // Hovering low volumetric clouds + live drag tether (premultiplied RGBA, bloom-safe alpha blend)
        gl.enable(gl.BLEND);
        gl.blendFuncSeparate(gl.ONE, gl.ONE_MINUS_SRC_ALPHA, gl.ZERO, gl.ONE_MINUS_SRC_ALPHA);
        gl.depthMask(false);
        gl.depthFunc(gl.LEQUAL);
        gl.useProgram(lowCloudProg);
        gl.uniformMatrix4fv(lowCloudU.uVP, false, vp);
        gl.uniformMatrix4fv(lowCloudU.uInvVP, false, invVp);
        gl.uniform4fv(lowCloudU.uCamPosTime, camPosTime);
        gl.uniform4fv(lowCloudU.uSunDirInt, sunDirInt);
        gl.uniform4fv(lowCloudU.uSkyZenith, skyZenith);
        gl.uniform4fv(lowCloudU.uSkyHorizon, skyHorizon);
        gl.uniform4fv(lowCloudU.uFogCol, fogCol);
        gl.uniform4fv(lowCloudU.uCloudPull, cloudPull);
        gl.activeTexture(gl.TEXTURE5);
        gl.bindTexture(gl.TEXTURE_3D, cloudCellsGLTex);
        gl.uniform1i(lowCloudU.uCloudCells, 5);
        gl.uniform1f(lowCloudU.uDirectOutput, directOut);
        gl.uniform1f(lowCloudU.uExposure, exposure);
        gl.bindVertexArray(emptyVao);
        gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, 10);
        gl.depthMask(true);
        gl.disable(gl.BLEND);

        // Subtle additive glow halos behind silhouettes & foreground grass
        if (lc > 0) {
            gl.enable(gl.BLEND);
            gl.blendFunc(gl.ONE, gl.ONE);
            gl.depthMask(false);
            gl.useProgram(haloProg);
            gl.uniformMatrix4fv(haloU.uVP, false, vp);
            gl.uniform4fv(haloU.uCamPosTime, camPosTime);
            gl.bindVertexArray(emptyVao);
            for (let i = 0; i < lc; i++) {
                gl.uniform4fv(haloU.uPosRad, lightPosBuf.subarray(i * 4, i * 4 + 4));
                gl.uniform4fv(haloU.uColInt, lightColBuf.subarray(i * 4, i * 4 + 4));
                gl.drawArrays(gl.TRIANGLES, 0, 6);
            }
            gl.depthMask(true);
            gl.disable(gl.BLEND);
        }

        // Sunlit floating air particles (220 procedural motes)
        gl.enable(gl.BLEND);
        gl.blendFuncSeparate(gl.ONE, gl.ONE, gl.ZERO, gl.ONE);
        gl.depthMask(false);
        gl.depthFunc(gl.LEQUAL);
        gl.useProgram(particleProg);
        gl.uniformMatrix4fv(particleU.uVP, false, vp);
        gl.uniform4fv(particleU.uCamPosTime, camPosTime);
        gl.uniform4fv(particleU.uSunDirInt, sunDirInt);
        gl.uniform1f(particleU.uWind, wind);
        gl.uniform1i(particleU.uLightCount, lc);
        if (lc > 0) {
            gl.uniform4fv(particleU.uLightPosRad, lightPosBuf);
            gl.uniform4fv(particleU.uLightColInt, lightColBuf);
        }
        gl.uniform1f(particleU.uDirectOutput, directOut);
        gl.uniform1f(particleU.uExposure, exposure);
        gl.bindVertexArray(emptyVao);
        gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, 220);
        gl.depthMask(true);
        gl.disable(gl.BLEND);

        if (!fboReady) return;

        gl.disable(gl.DEPTH_TEST);
        gl.bindVertexArray(emptyVao);

        // Pass 2: Temporal Anti-Aliasing (YCoCg 3x3 variance clip, sky-safe reprojection).
        const taaRead = (frameIdx & 1) === 0 ? taaA : taaB;
        const taaWrite = (frameIdx & 1) === 0 ? taaB : taaA;
        gl.bindFramebuffer(gl.FRAMEBUFFER, taaWrite.fbo);
        gl.viewport(0, 0, curW, curH);
        gl.useProgram(taaProg);
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D, hdrT.tex);
        gl.uniform1i(taaU.uCurr, 0);
        gl.activeTexture(gl.TEXTURE1);
        gl.bindTexture(gl.TEXTURE_2D, taaRead.tex);
        gl.uniform1i(taaU.uHist, 1);
        gl.activeTexture(gl.TEXTURE2);
        gl.bindTexture(gl.TEXTURE_2D, hdrT.depthTex || hdrT.tex);
        gl.uniform1i(taaU.uDepth, 2);
        gl.uniformMatrix4fv(taaU.uPrevVP, false, postExtraData.subarray(0, 16));
        gl.uniformMatrix4fv(taaU.uCurrInvVP, false, postExtraData.subarray(16, 32));
        gl.uniform1f(taaU.uReset, taaReset ? 1.0 : 0.0);
        gl.uniform2f(taaU.uTexel, 1 / curW, 1 / curH);
        gl.uniform2f(taaU.uRes, curW, curH);
        gl.drawArrays(gl.TRIANGLES, 0, 3);
        taaValid = true;
        frameIdx++;

        // Pass 3: Karis 5-tap extract -> 3-mip Dual-Kawase downsample/upsample bloom.
        gl.bindFramebuffer(gl.FRAMEBUFFER, bloomHalf.fbo);
        gl.viewport(0, 0, hw, hh);
        gl.useProgram(extractProg);
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D, taaWrite.tex);
        gl.uniform1i(extractU.uSrc, 0);
        gl.uniform2f(extractU.uTexel, 1 / curW, 1 / curH);
        gl.drawArrays(gl.TRIANGLES, 0, 3);

        gl.useProgram(kawaseDownProg);
        gl.uniform1i(kawaseDownU.uSrc, 0);
        gl.bindFramebuffer(gl.FRAMEBUFFER, bloomQtr.fbo);
        gl.viewport(0, 0, qw, qh);
        gl.bindTexture(gl.TEXTURE_2D, bloomHalf.tex);
        gl.uniform2f(kawaseDownU.uHalfPx, 1.0 / hw, 1.0 / hh);
        gl.drawArrays(gl.TRIANGLES, 0, 3);

        gl.bindFramebuffer(gl.FRAMEBUFFER, bloomEighth.fbo);
        gl.viewport(0, 0, ew, eh);
        gl.bindTexture(gl.TEXTURE_2D, bloomQtr.tex);
        gl.uniform2f(kawaseDownU.uHalfPx, 1.0 / qw, 1.0 / qh);
        gl.drawArrays(gl.TRIANGLES, 0, 3);

        gl.enable(gl.BLEND);
        gl.blendFunc(gl.ONE, gl.ONE);
        gl.useProgram(kawaseUpProg);
        gl.uniform1i(kawaseUpU.uSrc, 0);
        gl.bindFramebuffer(gl.FRAMEBUFFER, bloomQtr.fbo);
        gl.viewport(0, 0, qw, qh);
        gl.bindTexture(gl.TEXTURE_2D, bloomEighth.tex);
        gl.uniform2f(kawaseUpU.uHalfPx, 0.5 / ew, 0.5 / eh);
        gl.uniform1f(kawaseUpU.uWeight, 0.72);
        gl.drawArrays(gl.TRIANGLES, 0, 3);

        gl.bindFramebuffer(gl.FRAMEBUFFER, bloomHalf.fbo);
        gl.viewport(0, 0, hw, hh);
        gl.bindTexture(gl.TEXTURE_2D, bloomQtr.tex);
        gl.uniform2f(kawaseUpU.uHalfPx, 0.5 / qw, 0.5 / qh);
        gl.uniform1f(kawaseUpU.uWeight, 0.62);
        gl.drawArrays(gl.TRIANGLES, 0, 3);
        gl.disable(gl.BLEND);

        // Pass 4: Smooth 4-pass half-res separable wide DoF blur (zero grid artifacts).
        gl.useProgram(blurProg);
        gl.uniform1i(blurU.uSrc, 0);
        gl.viewport(0, 0, dw, dh);
        const dofPasses = [
            [dofB.fbo, taaWrite.tex, 1.0 / dw, 0],
            [dofA.fbo, dofB.tex, 0, 1.0 / dh],
            [dofB.fbo, dofA.tex, 1.35 / dw, 0],
            [dofA.fbo, dofB.tex, 0, 1.35 / dh],
        ];
        for (const [fbo, srcTex, sx, sy] of dofPasses) {
            gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
            gl.bindTexture(gl.TEXTURE_2D, srcTex);
            gl.uniform2f(blurU.uStep, sx, sy);
            gl.drawArrays(gl.TRIANGLES, 0, 3);
        }

        // Pass 5: 32-tap Golden-Angle Hex Bokeh + 12-tap Crepuscular Shafts + AgX Punchy Tonemap.
        gl.bindFramebuffer(gl.FRAMEBUFFER, null);
        gl.viewport(0, 0, curW, curH);
        gl.useProgram(tonemapProg);
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D, taaWrite.tex);
        gl.uniform1i(tonemapU.uHdr, 0);
        gl.activeTexture(gl.TEXTURE1);
        gl.bindTexture(gl.TEXTURE_2D, bloomHalf.tex);
        gl.uniform1i(tonemapU.uBloom, 1);
        gl.activeTexture(gl.TEXTURE2);
        gl.bindTexture(gl.TEXTURE_2D, hdrT.depthTex || hdrT.tex);
        gl.uniform1i(tonemapU.uDepth, 2);
        gl.activeTexture(gl.TEXTURE3);
        gl.bindTexture(gl.TEXTURE_2D, dofA.tex);
        gl.uniform1i(tonemapU.uDof, 3);
        gl.uniform1f(tonemapU.uHasDepth, hdrT.depthTex ? 1.0 : 0.0);
        gl.uniform2f(tonemapU.uNearFar, zNear, zFar);
        gl.uniform2f(tonemapU.uTexel, 1 / curW, 1 / curH);
        gl.uniform3f(tonemapU.uCamPos, camPosTime[0], camPosTime[1], camPosTime[2]);
        gl.uniform4fv(tonemapU.uSunUvInfo, postExtraData.subarray(36, 40));
        gl.uniform1f(tonemapU.uBloomStrength, skyHorizon[3]);
        gl.uniform3fv(tonemapU.uBloomTint, bloomTint);
        gl.uniform1f(tonemapU.uExposure, exposure);
        gl.drawArrays(gl.TRIANGLES, 0, 3);
    };

    const destroy = () => {
        freeTarget(hdrT);
        freeTarget(taaA);
        freeTarget(taaB);
        freeTarget(bloomHalf);
        freeTarget(bloomQtr);
        freeTarget(bloomEighth);
        freeTarget(dofA);
        freeTarget(dofB);
        gl.deleteFramebuffer(shadowFbo);
        gl.deleteTexture(shadowGLTex);
        gl.deleteTexture(bendGLTex);
        gl.deleteTexture(cloudCellsGLTex);
        gl.deleteTexture(cloudBakeGLTex);
        gl.deleteBuffer(vb);
        gl.deleteBuffer(ib);
        gl.deleteBuffer(grassBuf);
        gl.deleteVertexArray(meshVao);
        gl.deleteVertexArray(grassVao);
        gl.deleteVertexArray(emptyVao);
        [skyProg, lowCloudProg, hillsProg, shadowTerrainProg, shadowCharProg, terrainProg, grassProg, charProg, haloProg, particleProg, taaProg, extractProg, kawaseDownProg, kawaseUpProg, blurProg, tonemapProg].forEach((p) => gl.deleteProgram(p));
    };

    const flush = () => gl.finish();

    return { backend: 'webgl2', label: 'WebGL2', resize, render, flush, destroy };
}

// ============================================================================
// Fallback Renderer: Canvas 2D (for WebGL-disabled WebViews / restricted devices)
// ============================================================================

const C2D_CLOUD_SPECS = [
    [-46.0, 17.5, -70.0, 12.8, 5.9, 8.2, 0.4],
    [ 48.0, 16.8, -68.0, 12.2, 5.6, 7.8, 1.3],
    [-24.5, 16.0, -62.0, 12.6, 6.0, 8.4, 2.2],
    [ 27.5, 15.6, -60.0, 12.2, 5.8, 8.2, 3.4],
    [  0.8, 11.6, -46.0,  9.2, 4.5, 6.0, 4.6],
    [  4.0, 17.2,  60.0, 13.5, 6.2, 8.8, 5.5],
    [-22.0, 24.5, -26.0, 10.0, 4.2, 7.0, 6.3],
    [ 24.0, 25.5, -20.0,  9.8, 4.0, 6.8, 7.2],
    [ -1.5, 28.0,   8.0, 12.0, 4.6, 8.2, 8.1],
];

const C2D_TREE_SPECS = [
    [-15.5, -13.0, 5.2, 0, 0.4, 0.25], [-18.4, -16.2, 6.4, 1, 1.1, 0.62], [-14.8, -19.5, 4.4, 1, 1.9, 0.40],
    [-22.0, -11.5, 5.8, 0, 2.4, 0.80], [-25.5, -18.5, 7.2, 1, 3.0, 0.30], [-29.0, -23.0, 6.0, 0, 3.7, 0.55],
    [-20.2, -27.5, 6.8, 1, 4.2, 0.72], [-16.8, -31.0, 5.6, 0, 4.9, 0.18], [-24.5, -35.5, 7.6, 1, 5.4, 0.48],
    [-32.5, -31.5, 8.2, 1, 6.0, 0.85], [-35.5, -14.0, 6.6, 0, 0.8, 0.38], [-38.0, -25.0, 8.4, 1, 1.5, 0.66],
    [-21.0,   2.5, 5.4, 0, 2.2, 0.44], [-27.0,   7.0, 6.2, 1, 2.9, 0.76],
    [ 15.8, -12.5, 5.5, 0, 0.7, 0.58], [ 19.2, -15.8, 6.8, 1, 1.4, 0.28], [ 14.5, -21.0, 4.8, 0, 2.1, 0.74],
    [ 23.0, -10.0, 6.1, 1, 2.8, 0.42], [ 26.8, -19.5, 7.0, 0, 3.3, 0.68], [ 30.2, -24.5, 7.8, 1, 4.0, 0.22],
    [ 19.5, -29.0, 6.4, 1, 4.6, 0.52], [ 17.0, -34.0, 5.8, 0, 5.1, 0.84], [ 25.5, -37.0, 7.4, 1, 5.7, 0.34],
    [ 34.0, -33.0, 8.6, 1, 6.2, 0.60], [ 36.5, -13.5, 6.9, 0, 1.0, 0.78], [ 40.0, -26.0, 8.0, 1, 1.8, 0.46],
    [ 22.0,   4.0, 5.6, 0, 2.5, 0.36], [ 28.5,   8.5, 6.6, 1, 3.2, 0.64],
    [-42.0, -41.0, 9.2, 1, 0.9, 0.20], [-30.0, -46.0, 8.4, 0, 1.7, 0.50], [-48.5, -28.0, 9.6, 1, 2.6, 0.72],
    [ 43.0, -42.5, 9.0, 1, 3.5, 0.30], [ 31.5, -47.0, 8.6, 0, 4.3, 0.80], [ 49.0, -29.5, 9.8, 1, 5.2, 0.44],
    [-22.0,  24.0, 6.4, 0, 0.6, 0.38], [-16.5,  32.0, 7.2, 1, 1.6, 0.68], [ -2.5,  36.0, 6.8, 0, 2.7, 0.24],
    [ 15.0,  29.5, 7.4, 1, 3.8, 0.56], [ 24.5,  22.5, 6.2, 0, 4.8, 0.82], [  8.5,  41.0, 7.8, 1, 5.9, 0.48],
];

const C2D_PUFF_OFFSETS = [
    [-0.58, -0.08, 0.46], [ 0.56, -0.10, 0.44], [-0.30,  0.14, 0.50], [ 0.28,  0.12, 0.48],
    [ 0.00,  0.24, 0.54], [-0.14, -0.14, 0.42], [ 0.16, -0.14, 0.42], [ 0.02,  0.04, 0.52],
];

function createCanvas2DRenderer(canvas, geometry) {
    let ctx = null;
    try {
        ctx = canvas.getContext('2d', { alpha: false });
    } catch {
        ctx = null;
    }
    if (!ctx) {
        try {
            ctx = canvas.getContext('2d');
        } catch {
            ctx = null;
        }
    }
    if (!ctx) return null;

    const verts = geometry && geometry.vertices ? geometry.vertices : new Float32Array(0);
    const vCount = (verts.length / 12) | 0;

    // Pre-extract 3 radial mountain ridge bands (foothills, mid-range, far peaks).
    const AZ_BINS = 96;
    const BANDS = 3;
    const bandRanges = [
        [44.0, 95.0],
        [95.0, 165.0],
        [165.0, 290.0],
    ];
    const ridgeBands = [];
    for (let b = 0; b < BANDS; b++) {
        ridgeBands.push({
            x: new Float32Array(AZ_BINS),
            y: new Float32Array(AZ_BINS).fill(-1e9),
            z: new Float32Array(AZ_BINS),
            sx: new Float32Array(AZ_BINS),
            sy: new Float32Array(AZ_BINS),
            vis: new Uint8Array(AZ_BINS),
            count: new Uint16Array(AZ_BINS),
            sumX: new Float32Array(AZ_BINS),
            sumZ: new Float32Array(AZ_BINS),
        });
    }

    // Pre-extract compact 32x32 ground elevation grid over [-58, 58] from terrain vertices.
    const GRID_N = 32;
    const GRID_HALF = 58.0;
    const GRID_SPAN = 116.0;
    const gridSum = new Float32Array(GRID_N * GRID_N);
    const gridCnt = new Uint16Array(GRID_N * GRID_N);

    for (let i = 0; i < vCount; i++) {
        const o = i * 12;
        const px = verts[o];
        const py = verts[o + 1];
        const pz = verts[o + 2];
        const u = verts[o + 3];
        const v = verts[o + 7];
        const matId = verts[o + 11];
        const r = Math.hypot(px, pz);
        if (r >= 44.0 && r <= 290.0) {
            let bi = -1;
            if (r < bandRanges[0][1]) bi = 0;
            else if (r < bandRanges[1][1]) bi = 1;
            else bi = 2;
            const ang = Math.atan2(pz, px);
            const bin = Math.max(0, Math.min(AZ_BINS - 1, Math.floor(((ang + Math.PI) / (Math.PI * 2)) * AZ_BINS)));
            const band = ridgeBands[bi];
            band.sumX[bin] += px;
            band.sumZ[bin] += pz;
            band.count[bin] += 1;
            if (py > band.y[bin]) band.y[bin] = py;
        } else if (
            matId === 0.0 &&
            u >= 0.0 && u <= 1.0 && v >= 0.0 && v <= 1.0 &&
            Math.abs(px - (-GRID_HALF + u * GRID_SPAN)) < 0.08 &&
            Math.abs(pz - (-GRID_HALF + v * GRID_SPAN)) < 0.08
        ) {
            const gx = Math.max(0, Math.min(GRID_N - 1, Math.floor(u * (GRID_N - 1) + 0.5)));
            const gz = Math.max(0, Math.min(GRID_N - 1, Math.floor(v * (GRID_N - 1) + 0.5)));
            const gi = gz * GRID_N + gx;
            gridSum[gi] += py;
            gridCnt[gi] += 1;
        }
    }

    const groundGrid = new Float32Array(GRID_N * GRID_N);
    for (let i = 0; i < GRID_N * GRID_N; i++) {
        groundGrid[i] = gridCnt[i] > 0 ? gridSum[i] / gridCnt[i] : 0.0;
    }

    const sampleGroundY = (x, z) => {
        const fx = Math.max(0, Math.min(GRID_N - 1.001, ((x + GRID_HALF) / GRID_SPAN) * (GRID_N - 1)));
        const fz = Math.max(0, Math.min(GRID_N - 1.001, ((z + GRID_HALF) / GRID_SPAN) * (GRID_N - 1)));
        const ix = fx | 0;
        const iz = fz | 0;
        const tx = fx - ix;
        const tz = fz - iz;
        const i00 = iz * GRID_N + ix;
        const a = groundGrid[i00] + (groundGrid[i00 + 1] - groundGrid[i00]) * tx;
        const b = groundGrid[i00 + GRID_N] + (groundGrid[i00 + GRID_N + 1] - groundGrid[i00 + GRID_N]) * tx;
        return a + (b - a) * tz;
    };

    const defaultBandRadii = [70.0, 128.0, 215.0];
    const defaultBandHeights = [4.5, 11.5, 18.0];
    for (let b = 0; b < BANDS; b++) {
        const band = ridgeBands[b];
        for (let k = 0; k < AZ_BINS; k++) {
            if (band.count[k] > 0) {
                band.x[k] = band.sumX[k] / band.count[k];
                band.z[k] = band.sumZ[k] / band.count[k];
            } else {
                const ang = ((k + 0.5) / AZ_BINS) * Math.PI * 2 - Math.PI;
                band.x[k] = Math.cos(ang) * defaultBandRadii[b];
                band.z[k] = Math.sin(ang) * defaultBandRadii[b];
                band.y[k] = defaultBandHeights[b];
            }
        }
        // Smooth empty bins from neighbors.
        for (let k = 0; k < AZ_BINS; k++) {
            if (band.count[k] === 0) {
                const l = (k - 1 + AZ_BINS) % AZ_BINS;
                const r = (k + 1) % AZ_BINS;
                band.y[k] = 0.5 * (band.y[l] + band.y[r]);
            }
        }
    }

    // Match valley tree placement from the Blood scene core.
    const trees = [];
    for (let i = 0; i < C2D_TREE_SPECS.length; i++) {
        const spec = C2D_TREE_SPECS[i];
        const tx = spec[0];
        const tz = spec[1];
        if (Math.hypot(tx, tz) < 14.5) continue;
        if (Math.abs(tx) < 10.5 && tz < 4.0 && tz > -46.0) continue;
        trees.push({
            x: tx,
            y: sampleGroundY(tx, tz),
            z: tz,
            h: spec[2],
            species: spec[3],
            phase: spec[4],
            hue: spec[5],
        });
    }

    // Reusable buffers to avoid per-frame allocations.
    const BUCKETS = 64;
    const buckets = Array.from({ length: BUCKETS }, () => []);
    const projTmp = { sx: 0, sy: 0, z: 0, cw: 0, ok: false };
    const projTmp2 = { sx: 0, sy: 0, z: 0, cw: 0, ok: false };
    const cloudOrder = [];
    const treeOrder = [];
    const ridgePts = [];
    const anchorById = new Map();

    let viewW = Math.max(1, canvas.width || 1);
    let viewH = Math.max(1, canvas.height || 1);

    const project = (vp, x, y, z, w, h, out) => {
        const cx = vp[0] * x + vp[4] * y + vp[8] * z + vp[12];
        const cy = vp[1] * x + vp[5] * y + vp[9] * z + vp[13];
        const cz = vp[2] * x + vp[6] * y + vp[10] * z + vp[14];
        const cw = vp[3] * x + vp[7] * y + vp[11] * z + vp[15];
        if (cw <= 0.08) {
            out.ok = false;
            out.cw = cw;
            return false;
        }
        const invW = 1.0 / cw;
        out.sx = (cx * invW * 0.5 + 0.5) * w;
        out.sy = (0.5 - cy * invW * 0.5) * h;
        out.z = cz * invW;
        out.cw = cw;
        out.ok = true;
        return true;
    };

    const depthToBucket = (cw) => {
        // Log-mapped depth from 2m (bucket 63, nearest) to 48m (bucket 0, farthest).
        const t = Math.log(Math.max(2.0, Math.min(48.0, cw)) * 0.5) / 3.17805383;
        return Math.max(0, Math.min(BUCKETS - 1, (BUCKETS - 1) - ((t * (BUCKETS - 1)) | 0)));
    };

    const clampByte = (v) => (v <= 0 ? 0 : v >= 255 ? 255 : v | 0);
    const toRgb = (r, g, b) => `rgb(${clampByte(r)},${clampByte(g)},${clampByte(b)})`;
    const toRgba = (r, g, b, a) => `rgba(${clampByte(r)},${clampByte(g)},${clampByte(b)},${a.toFixed(3)})`;

    const drawCloudPuff = (x, y, rx, ry, topR, topG, topB, botR, botG, botB, alpha) => {
        if (rx < 1 || ry < 1) return;
        ctx.save();
        ctx.translate(x, y);
        ctx.scale(1.0, ry / Math.max(rx, 0.5));
        const g = ctx.createRadialGradient(-rx * 0.10, -rx * 0.22, rx * 0.05, 0, 0, rx);
        g.addColorStop(0.0, toRgba(topR, topG, topB, alpha));
        g.addColorStop(0.45, toRgba(topR * 0.85 + botR * 0.15, topG * 0.85 + botG * 0.15, topB * 0.85 + botB * 0.15, alpha * 0.82));
        g.addColorStop(0.75, toRgba(botR, botG, botB, alpha * 0.34));
        g.addColorStop(1.0, toRgba(botR, botG, botB, 0.0));
        ctx.fillStyle = g;
        ctx.beginPath();
        ctx.arc(0, 0, rx, 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();
    };

    const drawCompanion = (item, timeSec) => {
        const { sx, sy, rx, ry, arch, r, g, b, er, eg, eb, cloudMorph, talk, entityId, gSx, gSy, gRx, gRy } = item;
        const bodyH = ry * 0.92;
        const bodyW = rx * 0.56;
        const cx = sx;
        const cy = sy - bodyH * 0.52;
        const visAlpha = Math.max(0.18, 1.0 - Math.max(0, cloudMorph - 0.32) * 0.95);

        // Ground contact shadow + additive bioluminescent glow pool
        const shadowRx = Math.max(6, gRx * 0.62);
        const shadowRy = Math.max(2.5, gRy * 0.24);
        ctx.save();
        ctx.globalCompositeOperation = 'lighter';
        const poolR = Math.max(shadowRx * 3.1, 20);
        const poolG = ctx.createRadialGradient(gSx, gSy, 0, gSx, gSy, poolR);
        const glowBoost = 0.26 + talk * 0.14;
        poolG.addColorStop(0.0, toRgba(er * 255, eg * 255, eb * 255, glowBoost));
        poolG.addColorStop(0.45, toRgba(r * 255, g * 255, b * 255, glowBoost * 0.36));
        poolG.addColorStop(1.0, toRgba(r * 255, g * 255, b * 255, 0.0));
        ctx.fillStyle = poolG;
        ctx.beginPath();
        ctx.ellipse(gSx, gSy, poolR, Math.max(8, poolR * 0.34), 0, 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();

        const shG = ctx.createRadialGradient(gSx, gSy + 1, 0, gSx, gSy + 1, shadowRx);
        shG.addColorStop(0.0, 'rgba(14, 30, 12, 0.44)');
        shG.addColorStop(0.65, 'rgba(18, 38, 14, 0.18)');
        shG.addColorStop(1.0, 'rgba(18, 38, 14, 0.0)');
        ctx.fillStyle = shG;
        ctx.beginPath();
        ctx.ellipse(gSx, gSy + 1, shadowRx, shadowRy, 0, 0, Math.PI * 2);
        ctx.fill();

        // Outer soft aura halo behind companion
        ctx.save();
        ctx.globalCompositeOperation = 'lighter';
        const auraR = Math.max(bodyW, bodyH * 0.65) * (1.85 + talk * 0.22);
        const auraG = ctx.createRadialGradient(cx, cy, auraR * 0.12, cx, cy, auraR);
        auraG.addColorStop(0.0, toRgba(er * 255, eg * 255, eb * 255, 0.32 * visAlpha));
        auraG.addColorStop(0.55, toRgba(r * 255, g * 255, b * 255, 0.12 * visAlpha));
        auraG.addColorStop(1.0, toRgba(r * 255, g * 255, b * 255, 0.0));
        ctx.fillStyle = auraG;
        ctx.beginPath();
        ctx.arc(cx, cy, auraR, 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();

        // Rich velvety subsurface body gradient
        const baseR = r * 255;
        const baseG = g * 255;
        const baseB = b * 255;
        const hiR = Math.min(255, baseR * 0.7 + 128);
        const hiG = Math.min(255, baseG * 0.7 + 128);
        const hiB = Math.min(255, baseB * 0.7 + 128);
        const loR = Math.max(12, baseR * 0.56);
        const loG = Math.max(12, baseG * 0.56);
        const loB = Math.max(12, baseB * 0.60);

        const bodyGrad = ctx.createRadialGradient(
            cx + bodyW * 0.22, cy - bodyH * 0.26, bodyW * 0.08,
            cx, cy + bodyH * 0.04, Math.max(bodyW, bodyH * 0.65) * 1.15
        );
        bodyGrad.addColorStop(0.0, toRgb(hiR, hiG, hiB));
        bodyGrad.addColorStop(0.36, toRgb(Math.min(255, baseR * 1.08), Math.min(255, baseG * 1.08), Math.min(255, baseB * 1.08)));
        bodyGrad.addColorStop(0.78, toRgb(baseR, baseG, baseB));
        bodyGrad.addColorStop(1.0, toRgb(loR, loG, loB));

        ctx.save();
        ctx.globalAlpha = visAlpha;
        ctx.fillStyle = bodyGrad;

        // Archetype silhouette: 0=Bear, 1=Sprout, 2=Droplet, 3=Bunny, 4=Puff
        const traceRoundRect = (x0, y0, rw, rh, rad) => {
            const rr = Math.min(rad, rw * 0.5, rh * 0.5);
            ctx.beginPath();
            ctx.moveTo(x0 + rr, y0);
            ctx.lineTo(x0 + rw - rr, y0);
            ctx.quadraticCurveTo(x0 + rw, y0, x0 + rw, y0 + rr);
            ctx.lineTo(x0 + rw, y0 + rh - rr);
            ctx.quadraticCurveTo(x0 + rw, y0 + rh, x0 + rw - rr, y0 + rh);
            ctx.lineTo(x0 + rr, y0 + rh);
            ctx.quadraticCurveTo(x0, y0 + rh, x0, y0 + rh - rr);
            ctx.lineTo(x0, y0 + rr);
            ctx.quadraticCurveTo(x0, y0, x0 + rr, y0);
            ctx.closePath();
        };

        if (arch === 0) {
            // Bear: rounded top ears + squircle torso
            ctx.beginPath();
            ctx.arc(cx - bodyW * 0.56, cy - bodyH * 0.36, bodyW * 0.28, 0, Math.PI * 2);
            ctx.arc(cx + bodyW * 0.56, cy - bodyH * 0.36, bodyW * 0.28, 0, Math.PI * 2);
            ctx.fill();
            traceRoundRect(cx - bodyW, cy - bodyH * 0.44, bodyW * 2, bodyH * 0.96, bodyW * 0.78);
            ctx.fill();
        } else if (arch === 1) {
            // Sprout: teardrop body + curved stem + twin leaves
            ctx.beginPath();
            ctx.moveTo(cx, cy - bodyH * 0.52);
            ctx.bezierCurveTo(cx + bodyW * 0.95, cy - bodyH * 0.28, cx + bodyW * 1.15, cy + bodyH * 0.26, cx + bodyW * 0.65, cy + bodyH * 0.46);
            ctx.quadraticCurveTo(cx, cy + bodyH * 0.58, cx - bodyW * 0.65, cy + bodyH * 0.46);
            ctx.bezierCurveTo(cx - bodyW * 1.15, cy + bodyH * 0.26, cx - bodyW * 0.95, cy - bodyH * 0.28, cx, cy - bodyH * 0.52);
            ctx.closePath();
            ctx.fill();
            ctx.strokeStyle = '#2ec955';
            ctx.lineWidth = Math.max(1.5, bodyW * 0.11);
            ctx.lineCap = 'round';
            ctx.beginPath();
            ctx.moveTo(cx, cy - bodyH * 0.46);
            ctx.quadraticCurveTo(cx - bodyW * 0.06, cy - bodyH * 0.74, cx - bodyW * 0.24, cy - bodyH * 0.78);
            ctx.stroke();
            ctx.fillStyle = '#4ee86e';
            ctx.save();
            ctx.translate(cx - bodyW * 0.34, cy - bodyH * 0.76);
            ctx.rotate(-0.42);
            ctx.beginPath();
            ctx.ellipse(0, 0, bodyW * 0.30, bodyW * 0.14, 0, 0, Math.PI * 2);
            ctx.fill();
            ctx.restore();
            ctx.save();
            ctx.translate(cx + bodyW * 0.28, cy - bodyH * 0.68);
            ctx.rotate(0.46);
            ctx.beginPath();
            ctx.ellipse(0, 0, bodyW * 0.28, bodyW * 0.13, 0, 0, Math.PI * 2);
            ctx.fill();
            ctx.restore();
            ctx.fillStyle = bodyGrad;
        } else if (arch === 2) {
            // Droplet: tall swept peak
            ctx.beginPath();
            ctx.moveTo(cx + bodyW * 0.12, cy - bodyH * 0.68);
            ctx.bezierCurveTo(cx + bodyW * 0.88, cy - bodyH * 0.22, cx + bodyW * 1.12, cy + bodyH * 0.26, cx + bodyW * 0.68, cy + bodyH * 0.48);
            ctx.quadraticCurveTo(cx, cy + bodyH * 0.58, cx - bodyW * 0.68, cy + bodyH * 0.48);
            ctx.bezierCurveTo(cx - bodyW * 1.12, cy + bodyH * 0.24, cx - bodyW * 0.78, cy - bodyH * 0.22, cx + bodyW * 0.12, cy - bodyH * 0.68);
            ctx.closePath();
            ctx.fill();
        } else if (arch === 3) {
            // Bunny: tall tilted twin ears + plump body
            ctx.beginPath();
            ctx.ellipse(cx - bodyW * 0.36, cy - bodyH * 0.64, bodyW * 0.20, bodyH * 0.34, -0.20, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.ellipse(cx + bodyW * 0.36, cy - bodyH * 0.64, bodyW * 0.20, bodyH * 0.34, 0.20, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.ellipse(cx, cy + bodyH * 0.04, bodyW, bodyH * 0.46, 0, 0, Math.PI * 2);
            ctx.fill();
        } else {
            // Puff: scalloped ears/lobes + fluffy white chest tuft
            ctx.beginPath();
            ctx.arc(cx - bodyW * 0.58, cy + bodyH * 0.04, bodyW * 0.54, 0, Math.PI * 2);
            ctx.arc(cx + bodyW * 0.58, cy + bodyH * 0.04, bodyW * 0.54, 0, Math.PI * 2);
            ctx.arc(cx - bodyW * 0.44, cy - bodyH * 0.36, bodyW * 0.30, 0, Math.PI * 2);
            ctx.arc(cx + bodyW * 0.44, cy - bodyH * 0.36, bodyW * 0.30, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.ellipse(cx, cy + bodyH * 0.02, bodyW * 0.90, bodyH * 0.44, 0, 0, Math.PI * 2);
            ctx.fill();
            ctx.fillStyle = 'rgba(255,255,255,0.90)';
            ctx.beginPath();
            ctx.arc(cx, cy + bodyH * 0.08, bodyW * 0.48, 0, Math.PI * 2);
            ctx.arc(cx - bodyW * 0.34, cy + bodyH * 0.16, bodyW * 0.28, 0, Math.PI * 2);
            ctx.arc(cx + bodyW * 0.34, cy + bodyH * 0.16, bodyW * 0.28, 0, Math.PI * 2);
            ctx.fill();
        }

        // Subtle sunlit rim crescent
        ctx.strokeStyle = 'rgba(255, 255, 255, 0.34)';
        ctx.lineWidth = Math.max(1, bodyW * 0.06);
        ctx.beginPath();
        ctx.ellipse(cx, cy + bodyH * 0.02, bodyW * 0.84, bodyH * 0.38, -0.15, -Math.PI * 0.85, -Math.PI * 0.18);
        ctx.stroke();

        // Blinking obsidian eyes + specular catchlights
        const blinkCycle = Math.sin(timeSec * 0.85 + entityId * 1.97);
        const blinkScale = blinkCycle > 0.985 ? 0.18 : 1.0;
        const eyeY = cy + (arch === 2 ? bodyH * 0.08 : -bodyH * 0.02);
        const eyeSep = bodyW * 0.30;
        const eyeRx = Math.max(1.2, bodyW * 0.115);
        const eyeRy = Math.max(1.0, bodyW * 0.19 * blinkScale);
        ctx.fillStyle = '#0c0f15';
        ctx.beginPath();
        ctx.ellipse(cx - eyeSep, eyeY, eyeRx, eyeRy, 0, 0, Math.PI * 2);
        ctx.ellipse(cx + eyeSep, eyeY, eyeRx, eyeRy, 0, 0, Math.PI * 2);
        ctx.fill();
        if (blinkScale > 0.5 && eyeRx >= 1.5) {
            ctx.fillStyle = '#ffffff';
            const cr = Math.max(0.8, eyeRx * 0.36);
            ctx.beginPath();
            ctx.arc(cx - eyeSep + eyeRx * 0.24, eyeY - eyeRy * 0.30, cr, 0, Math.PI * 2);
            ctx.arc(cx + eyeSep + eyeRx * 0.24, eyeY - eyeRy * 0.30, cr, 0, Math.PI * 2);
            ctx.fill();
        }
        ctx.restore();

        // Cloud-to-companion morph wool overlay during cloud pulls
        if (cloudMorph > 0.04) {
            const mA = Math.min(0.95, cloudMorph * 0.98);
            const pr = Math.max(bodyW, bodyH * 0.55) * (0.8 + cloudMorph * 0.55);
            for (let k = 0; k < 5; k++) {
                const ang = k * 1.256 + timeSec * 0.4 + entityId;
                const ox = Math.cos(ang) * pr * 0.34 * cloudMorph;
                const oy = Math.sin(ang) * pr * 0.24 * cloudMorph;
                drawCloudPuff(cx + ox, cy + oy, pr * (0.68 + (k & 1) * 0.18), pr * 0.56, 255, 253, 248, 178, 196, 222, mA * 0.65);
            }
        }
    };

    const resize = (w, h) => {
        const nw = Math.max(1, Math.floor(w));
        const nh = Math.max(1, Math.floor(h));
        if (canvas.width !== nw) canvas.width = nw;
        if (canvas.height !== nh) canvas.height = nh;
        viewW = nw;
        viewH = nh;
    };

    const render = (frame) => {
        const w = viewW;
        const h = viewH;
        const u = frame.uniforms;
        const vp = u;
        const invVp = u.subarray(16, 32);
        const camX = u[32], camY = u[33], camZ = u[34], timeSec = u[35];
        const sunX = u[36], sunY = u[37], sunZ = u[38];
        const wind = u[54];
        const cloudPullX = u[68], cloudPullY = u[69], cloudPullZ = u[70], cloudPullW = u[71];
        const focalPx = h * 0.5 * Math.max(Math.abs(vp[5]), 0.5);

        // Compute horizon screen Y from camera forward ray at far distance.
        const fwX = invVp[8] + invVp[12];
        const fwY = invVp[9] + invVp[13];
        const fwZ = invVp[10] + invVp[14];
        const fwW = Math.abs(invVp[11] + invVp[15]) > 1e-5 ? (invVp[11] + invVp[15]) : 1.0;
        let dirX = fwX / fwW - camX;
        let dirZ = fwZ / fwW - camZ;
        const dirHL = Math.hypot(dirX, dirZ) || 1.0;
        dirX /= dirHL;
        dirZ /= dirHL;
        const horOk = project(vp, camX + dirX * 200.0, 2.5, camZ + dirZ * 200.0, w, h, projTmp);
        let horizonY = horOk ? projTmp.sy : h * 0.44 + (fwY / fwW - camY) * h * 0.1;
        horizonY = Math.max(h * 0.12, Math.min(h * 0.78, horizonY));

        // 1. Sky Dome + Sun Halo
        const skyGrad = ctx.createLinearGradient(0, 0, 0, Math.max(horizonY + 48, h * 0.56));
        skyGrad.addColorStop(0.0, '#1e4d91');
        skyGrad.addColorStop(0.36, '#4c86c8');
        skyGrad.addColorStop(0.74, '#9cc3ea');
        skyGrad.addColorStop(1.0, '#dce8f2');
        ctx.fillStyle = skyGrad;
        ctx.fillRect(0, 0, w, h);

        if (project(vp, camX + sunX * 260, camY + sunY * 260, camZ + sunZ * 260, w, h, projTmp)) {
            const sunR = Math.max(w, h) * 0.34;
            const sunG = ctx.createRadialGradient(projTmp.sx, projTmp.sy, 2, projTmp.sx, projTmp.sy, sunR);
            sunG.addColorStop(0.0, 'rgba(255, 252, 236, 0.96)');
            sunG.addColorStop(0.07, 'rgba(255, 239, 198, 0.65)');
            sunG.addColorStop(0.28, 'rgba(255, 224, 170, 0.18)');
            sunG.addColorStop(1.0, 'rgba(255, 220, 165, 0.0)');
            ctx.fillStyle = sunG;
            ctx.fillRect(0, 0, w, h);
        }

        // 2. Sculpted Layered Cumulus Clouds + Active Elastic Drag Wool Filament
        cloudOrder.length = 0;
        for (let i = 0; i < C2D_CLOUD_SPECS.length; i++) {
            const s = C2D_CLOUD_SPECS[i];
            const cx = s[0] + Math.sin(timeSec * 0.14 + s[6] * 1.7) * 0.85;
            const cy = s[1] + Math.sin(timeSec * 0.32 + s[6]) * 0.30;
            const cz = s[2];
            if (project(vp, cx, cy, cz, w, h, projTmp)) {
                const radX = s[3] * focalPx / projTmp.cw;
                const radY = s[4] * focalPx / projTmp.cw;
                if (projTmp.sx + radX * 1.4 >= 0 && projTmp.sx - radX * 1.4 <= w && projTmp.sy + radY * 1.6 >= 0 && projTmp.sy - radY * 1.6 <= h) {
                    cloudOrder.push({ idx: i, wx: cx, wy: cy, wz: cz, sx: projTmp.sx, sy: projTmp.sy, cw: projTmp.cw, rx: radX, ry: radY });
                }
            }
        }
        cloudOrder.sort((a, b) => b.cw - a.cw);

        for (let i = 0; i < cloudOrder.length; i++) {
            const c = cloudOrder[i];
            // Pass 1: cool slate-blue shadowed lower mass (broad, soft, seamless)
            for (let p = 0; p < C2D_PUFF_OFFSETS.length; p++) {
                const po = C2D_PUFF_OFFSETS[p];
                const px = c.sx + po[0] * c.rx * 0.96;
                const py = c.sy - po[1] * c.ry * 0.72 + c.ry * 0.20;
                const prx = c.rx * po[2] * 1.18;
                const pry = c.ry * po[2] * 0.92;
                drawCloudPuff(px, py, prx, pry, 178, 198, 224, 146, 172, 206, 0.56);
            }
            // Pass 2: soft sunlit cream-white upper billows
            for (let p = 0; p < C2D_PUFF_OFFSETS.length; p++) {
                const po = C2D_PUFF_OFFSETS[p];
                if (po[1] < -0.11) continue;
                const px = c.sx + po[0] * c.rx * 0.92;
                const py = c.sy - po[1] * c.ry * 1.04 - c.ry * 0.04;
                const prx = c.rx * po[2] * 1.24;
                const pry = c.ry * po[2] * 1.18;
                drawCloudPuff(px, py, prx, pry, 255, 254, 250, 232, 240, 248, 0.86);
            }
        }

        // Elastic cloud drag wool tether when user drags down from a cloud
        if (cloudPullW >= 1.0 && cloudPullW < 20.0) {
            const pullIdx = Math.floor((cloudPullW - 1.0) / 2.0) % C2D_CLOUD_SPECS.length;
            const morph = Math.max(0.0, Math.min(1.0, (cloudPullW - 1.0) - Math.floor((cloudPullW - 1.0) / 2.0) * 2.0));
            const s = C2D_CLOUD_SPECS[pullIdx];
            const ax = s[0] + Math.sin(timeSec * 0.14 + s[6] * 1.7) * 0.85;
            const ay = s[1] + Math.sin(timeSec * 0.32 + s[6]) * 0.30 - s[4] * 0.14;
            const az = s[2] + s[5] * 0.18;
            if (project(vp, ax, ay, az, w, h, projTmp) && project(vp, cloudPullX, cloudPullY, cloudPullZ, w, h, projTmp2)) {
                const steps = 11;
                const x0 = projTmp.sx, y0 = projTmp.sy;
                const x1 = projTmp2.sx, y1 = projTmp2.sy;
                const sag = Math.min(48, Math.hypot(x1 - x0, y1 - y0) * 0.14);
                for (let k = 0; k <= steps; k++) {
                    const t = k / steps;
                    const px = x0 + (x1 - x0) * t;
                    const py = y0 + (y1 - y0) * t + Math.sin(t * Math.PI) * sag * 0.28;
                    const pinch = 1.0 - 0.62 * Math.sin(t * Math.PI);
                    const rad = (10 + 18 * t * (0.4 + morph * 0.6)) * pinch + (k === 0 ? 18 : 0);
                    drawCloudPuff(px, py, rad * 1.15, rad * 0.92, 255, 254, 250, 198, 214, 234, 0.78);
                }
            }
        }

        // 3. 3-Band Alpine Mountain Amphitheater (far -> mid -> foothills)
        const bandStyles = [
            { top: '#94b2d0', bot: '#b2c7da', ridge: 'rgba(240, 247, 255, 0.45)' },
            { top: '#7899b2', bot: '#8dab9d', ridge: 'rgba(218, 234, 242, 0.28)' },
            { top: '#638f5e', bot: '#5f9440', ridge: 'rgba(155, 194, 134, 0.22)' },
        ];
        for (let b = BANDS - 1; b >= 0; b--) {
            const band = ridgeBands[b];
            ridgePts.length = 0;
            let minY = h;
            for (let k = 0; k < AZ_BINS; k++) {
                if (project(vp, band.x[k], band.y[k], band.z[k], w, h, projTmp)) {
                    if (projTmp.sx > -w * 0.35 && projTmp.sx < w * 1.35) {
                        ridgePts.push({ sx: projTmp.sx, sy: projTmp.sy });
                        if (projTmp.sy < minY) minY = projTmp.sy;
                    }
                }
            }
            if (ridgePts.length >= 2) {
                ridgePts.sort((a, c) => a.sx - c.sx);
                const st = bandStyles[BANDS - 1 - b];
                const mg = ctx.createLinearGradient(0, Math.min(minY, horizonY - 20), 0, Math.max(horizonY + 86, minY + 120));
                mg.addColorStop(0.0, st.top);
                mg.addColorStop(1.0, st.bot);
                ctx.fillStyle = mg;
                ctx.beginPath();
                ctx.moveTo(0, h);
                ctx.lineTo(0, ridgePts[0].sy);
                for (let k = 0; k < ridgePts.length; k++) {
                    ctx.lineTo(ridgePts[k].sx, ridgePts[k].sy);
                }
                ctx.lineTo(w, ridgePts[ridgePts.length - 1].sy);
                ctx.lineTo(w, h);
                ctx.closePath();
                ctx.fill();

                ctx.strokeStyle = st.ridge;
                ctx.lineWidth = b === 2 ? 1.4 : 1.0;
                ctx.beginPath();
                ctx.moveTo(0, ridgePts[0].sy);
                for (let k = 0; k < ridgePts.length; k++) {
                    ctx.lineTo(ridgePts[k].sx, ridgePts[k].sy);
                }
                ctx.lineTo(w, ridgePts[ridgePts.length - 1].sy);
                ctx.stroke();
            }
        }

        // Soft valley horizon mist layer blending foothills into the sunlit meadow
        const mistG = ctx.createLinearGradient(0, horizonY - 34, 0, horizonY + 46);
        mistG.addColorStop(0.0, 'rgba(220, 234, 245, 0.0)');
        mistG.addColorStop(0.42, 'rgba(218, 234, 238, 0.34)');
        mistG.addColorStop(1.0, 'rgba(130, 174, 108, 0.0)');
        ctx.fillStyle = mistG;
        ctx.fillRect(0, horizonY - 34, w, 80);

        // 4. Rolling Meadow Base + Sun-Dappled Hill Gradient (gentle curved crest, no hard horizontal seam)
        const meadowTop = Math.max(horizonY - 4, 0);
        const grd = ctx.createLinearGradient(0, meadowTop, 0, h);
        grd.addColorStop(0.0, '#629546');
        grd.addColorStop(0.18, '#548b35');
        grd.addColorStop(0.55, '#376a24');
        grd.addColorStop(1.0, '#1e3e15');
        ctx.fillStyle = grd;
        ctx.beginPath();
        ctx.moveTo(0, h);
        ctx.lineTo(0, meadowTop + 10);
        ctx.quadraticCurveTo(w * 0.28, meadowTop - 10, w * 0.56, meadowTop + 4);
        ctx.quadraticCurveTo(w * 0.84, meadowTop + 16, w, meadowTop - 2);
        ctx.lineTo(w, h);
        ctx.closePath();
        ctx.fill();

        // Gentle sunlit meadow contour wash
        const dapple = ctx.createRadialGradient(w * 0.54, meadowTop + (h - meadowTop) * 0.26, 8, w * 0.54, meadowTop + (h - meadowTop) * 0.26, w * 0.72);
        dapple.addColorStop(0.0, 'rgba(176, 222, 92, 0.24)');
        dapple.addColorStop(0.48, 'rgba(116, 170, 58, 0.09)');
        dapple.addColorStop(1.0, 'rgba(38, 76, 24, 0.0)');
        ctx.fillStyle = dapple;
        ctx.fillRect(0, meadowTop, w, h - meadowTop);

        // Flanking Valley Trees (depth-sorted far -> near)
        treeOrder.length = 0;
        for (let i = 0; i < trees.length; i++) {
            const tr = trees[i];
            if (project(vp, tr.x, tr.y, tr.z, w, h, projTmp)) {
                const pxH = tr.h * focalPx / projTmp.cw;
                if (projTmp.sx + pxH > -20 && projTmp.sx - pxH < w + 20 && projTmp.sy > -pxH && projTmp.sy < h + pxH) {
                    treeOrder.push({ tr, sx: projTmp.sx, sy: projTmp.sy, cw: projTmp.cw, pxH });
                }
            }
        }
        treeOrder.sort((a, b) => b.cw - a.cw);
        for (let i = 0; i < treeOrder.length; i++) {
            const { tr, sx, sy, cw, pxH } = treeOrder[i];
            const haze = Math.max(0.0, Math.min(0.45, (cw - 24.0) / 72.0));
            const sway = Math.sin(timeSec * 1.45 + tr.phase) * wind * pxH * 0.025;
            const trunkW = Math.max(1.5, pxH * 0.07);
            ctx.fillStyle = toRgb(88 + haze * 45, 68 + haze * 52, 52 + haze * 65);
            ctx.fillRect(sx - trunkW * 0.5 + sway * 0.15, sy - pxH * 0.44, trunkW, pxH * 0.46);
            if (tr.species === 0) {
                // Broadleaf oak crown
                const rTop = 58 + tr.hue * 32;
                const gTop = 122 + tr.hue * 26;
                const bTop = 44 + tr.hue * 14;
                const cr = pxH * 0.30;
                ctx.fillStyle = toRgb(rTop * 0.66 + 115 * haze, gTop * 0.66 + 145 * haze, bTop * 0.66 + 165 * haze);
                ctx.beginPath();
                ctx.arc(sx + sway * 0.55 - cr * 0.45, sy - pxH * 0.56, cr * 0.82, 0, Math.PI * 2);
                ctx.arc(sx + sway * 0.55 + cr * 0.48, sy - pxH * 0.58, cr * 0.78, 0, Math.PI * 2);
                ctx.fill();
                ctx.fillStyle = toRgb(rTop * (1 - haze) + 125 * haze, gTop * (1 - haze) + 158 * haze, bTop * (1 - haze) + 172 * haze);
                ctx.beginPath();
                ctx.arc(sx + sway * 0.85, sy - pxH * 0.72, cr * 0.94, 0, Math.PI * 2);
                ctx.arc(sx + sway * 0.78 + cr * 0.36, sy - pxH * 0.66, cr * 0.66, 0, Math.PI * 2);
                ctx.fill();
            } else {
                // Alpine conifer tiered boughs
                const baseColR = 38 + tr.hue * 20;
                const baseColG = 86 + tr.hue * 26;
                const baseColB = 48 + tr.hue * 14;
                for (let t = 0; t < 4; t++) {
                    const f = t / 3;
                    const yBot = sy - pxH * (0.18 + f * 0.52);
                    const yTop = yBot - pxH * (0.34 - f * 0.04);
                    const hw = pxH * (0.28 - f * 0.065);
                    const sw = sway * (0.3 + f * 0.7);
                    ctx.fillStyle = toRgb(
                        (baseColR + f * 18) * (1 - haze) + 115 * haze,
                        (baseColG + f * 20) * (1 - haze) + 148 * haze,
                        (baseColB + f * 10) * (1 - haze) + 168 * haze
                    );
                    ctx.beginPath();
                    ctx.moveTo(sx + sw, yTop);
                    ctx.lineTo(sx - hw + sw * 0.35, yBot);
                    ctx.lineTo(sx + hw + sw * 0.35, yBot);
                    ctx.closePath();
                    ctx.fill();
                }
            }
        }

        // 5. True Depth-Interleaved Grass, Wildflowers & Glowing Companions (64 Buckets)
        for (let b = 0; b < BUCKETS; b++) buckets[b].length = 0;

        const grassArr = frame.grassInstances;
        const gCount = frame.grassInstanceCount || 0;
        const bend = frame.bendBytes;
        const lights = frame.pointLights;
        const lCount = Math.min(16, frame.pointLightCount || 0);
        const targetGrass = 2600;
        const gStride = gCount > targetGrass ? Math.max(1, Math.floor(gCount / targetGrass)) : 1;

        for (let i = 0; i < gCount; i += gStride) {
            const off = i * 8;
            const gx = grassArr[off];
            const gy = grassArr[off + 1];
            const gz = grassArr[off + 2];
            const sc = grassArr[off + 3];
            const leanX = grassArr[off + 4];
            const phase = grassArr[off + 6];
            const kind = grassArr[off + 7];
            if (!project(vp, gx, gy, gz, w, h, projTmp)) continue;
            if (projTmp.sx < -24 || projTmp.sx > w + 24 || projTmp.sy < -24 || projTmp.sy > h + 40) continue;
            if (projTmp.cw > 46.0) continue;

            // Sample persistent 64x64 bend field (cursor + companion trails).
            let bendX = 0.0, crush = 0.0;
            if (bend && gx >= -10.5 && gx <= 10.5 && gz >= -9.5 && gz <= 8.5) {
                const bxI = Math.max(0, Math.min(63, (((gx + 10.5) / 21.0) * 63) | 0));
                const bzI = Math.max(0, Math.min(63, (((gz + 9.5) / 18.0) * 63) | 0));
                const bo = (bzI * 64 + bxI) * 4;
                bendX = (bend[bo] / 255.0) * 2.0 - 1.0;
                crush = bend[bo + 2] / 255.0;
            }
            const bladeH = (kind >= 0.5 ? 0.44 : 0.48) * sc * (1.0 - crush * 0.42) * focalPx / projTmp.cw;
            if (bladeH < 2.0) continue;
            const sway = Math.sin(timeSec * 2.1 + gx * 0.42 + gz * 0.34 + phase) * wind * 0.24 + leanX * 0.55 + bendX * 0.85;
            const cappedH = Math.min(bladeH, h * 0.13);
            buckets[depthToBucket(projTmp.cw)].push({
                t: kind >= 0.5 ? (kind > 1.5 ? 2 : 1) : 0,
                sx: projTmp.sx,
                sy: projTmp.sy,
                bh: cappedH,
                tipDx: sway * cappedH * 0.52,
                tone: Math.sin(phase * 3.1) * 0.5 + 0.5,
                wx: gx,
                wy: gy,
                wz: gz,
            });
        }

        // Insert companions into their exact depth buckets.
        anchorById.clear();
        const anchors = frame.anchors || [];
        for (let i = 0; i < anchors.length; i++) {
            anchorById.set(anchors[i].entityId, anchors[i]);
        }
        const mBuf = frame.meshInstances;
        const avTotal = Math.max(0, (frame.meshInstanceCount || 0) - 2);
        for (let i = 0; i < avTotal; i++) {
            const mo = (2 + i) * 28;
            const ax = mBuf[mo + 12];
            const ay = mBuf[mo + 13];
            const az = mBuf[mo + 14];
            if (!project(vp, ax, ay, az, w, h, projTmp)) continue;
            const sxScale = Math.hypot(mBuf[mo], mBuf[mo + 1], mBuf[mo + 2]);
            const syScale = Math.hypot(mBuf[mo + 4], mBuf[mo + 5], mBuf[mo + 6]);
            const gy = Math.min(ay, sampleGroundY(ax, az));
            let gSx = projTmp.sx;
            let gSy = projTmp.sy;
            let gCw = projTmp.cw;
            if (project(vp, ax, gy, az, w, h, projTmp2)) {
                gSx = projTmp2.sx;
                gSy = projTmp2.sy;
                gCw = projTmp2.cw;
            }
            const entityId = Math.round(mBuf[mo + 27]);
            const anc = anchorById.get(entityId);
            const rPx = sxScale * focalPx / projTmp.cw;
            const hPx = syScale * focalPx / projTmp.cw;
            const gPx = sxScale * focalPx / Math.max(gCw, 0.2);
            buckets[depthToBucket(projTmp.cw)].push({
                t: 3,
                sx: projTmp.sx,
                sy: projTmp.sy,
                rx: rPx,
                ry: hPx,
                gSx,
                gSy,
                gRx: gPx,
                gRy: gPx * 0.55,
                arch: anc ? anc.archetype : (i % 5),
                talk: anc ? anc.talkingWeight : 0.0,
                entityId,
                r: mBuf[mo + 16],
                g: mBuf[mo + 17],
                b: mBuf[mo + 18],
                er: mBuf[mo + 20],
                eg: mBuf[mo + 21],
                eb: mBuf[mo + 22],
                cloudMorph: mBuf[mo + 23],
            });
        }

        // Draw all buckets back-to-front using slender pointed triangular blades.
        const drawBlade = (bx, by, tx, ty, hw) => {
            const mx = (bx + tx) * 0.5 - (ty - by) * 0.04;
            const my = (by + ty) * 0.5;
            ctx.beginPath();
            ctx.moveTo(bx - hw, by);
            ctx.quadraticCurveTo(mx - hw * 0.45, my, tx, ty);
            ctx.quadraticCurveTo(mx + hw * 0.45, my, bx + hw, by);
            ctx.closePath();
            ctx.fill();
        };
        for (let b = 0; b < BUCKETS; b++) {
            const list = buckets[b];
            for (let k = 0; k < list.length; k++) {
                const it = list[k];
                if (it.t === 3) {
                    drawCompanion(it, timeSec);
                } else {
                    // Subtle dynamic companion glow tinting on nearby blades.
                    let glR = 0, glG = 0, glB = 0;
                    for (let l = 0; l < lCount; l++) {
                        const lo = l * 8;
                        const dx = it.wx - lights[lo];
                        const dz = it.wz - lights[lo + 2];
                        const rad = lights[lo + 3];
                        const d2 = dx * dx + dz * dz;
                        if (d2 < rad * rad) {
                            const fall = (1.0 - Math.sqrt(d2) / Math.max(rad, 0.1));
                            const wgt = fall * fall * 0.48;
                            glR += lights[lo + 4] * wgt;
                            glG += lights[lo + 5] * wgt;
                            glB += lights[lo + 6] * wgt;
                        }
                    }
                    const tipX = it.sx + it.tipDx;
                    const tipY = it.sy - it.bh;
                    const hw = Math.max(0.85, Math.min(3.4, it.bh * 0.048));
                    const tone = it.tone;
                    ctx.fillStyle = toRgb(
                        52 + tone * 38 + glR * 165,
                        108 + tone * 46 + glG * 135,
                        32 + tone * 22 + glB * 155
                    );
                    if (it.t === 0) {
                        drawBlade(it.sx - hw * 1.4, it.sy, tipX - hw * 2.2, tipY + it.bh * 0.16, hw * 0.85);
                        drawBlade(it.sx + hw * 1.4, it.sy, tipX + hw * 2.3, tipY + it.bh * 0.10, hw * 0.85);
                        ctx.fillStyle = toRgb(
                            68 + tone * 42 + glR * 165,
                            130 + tone * 48 + glG * 135,
                            40 + tone * 22 + glB * 155
                        );
                        drawBlade(it.sx, it.sy, tipX, tipY, hw);
                    } else {
                        drawBlade(it.sx, it.sy, tipX, tipY, hw * 0.72);
                        const fr = Math.max(1.5, Math.min(4.6, it.bh * 0.145));
                        ctx.fillStyle = it.t === 2 ? '#ffd23b' : '#fbfcf8';
                        ctx.beginPath();
                        ctx.arc(tipX, tipY, fr, 0, Math.PI * 2);
                        ctx.fill();
                        if (fr >= 2.1) {
                            ctx.fillStyle = it.t === 2 ? '#e08b0b' : '#f2c134';
                            ctx.beginPath();
                            ctx.arc(tipX, tipY, fr * 0.42, 0, Math.PI * 2);
                            ctx.fill();
                        }
                    }
                }
            }
        }

        // 6. Sunlit drifting pollen motes
        ctx.fillStyle = 'rgba(255, 250, 224, 0.52)';
        for (let i = 0; i < 20; i++) {
            const seed = i * 1.73 + 0.4;
            const px = ((i * 0.053 + timeSec * (0.012 + (i % 5) * 0.003) + Math.sin(timeSec * 0.45 + seed) * 0.02) % 1.0 + 1.0) % 1.0 * w;
            const py = (0.28 + ((i * 0.137 + Math.cos(timeSec * 0.35 + seed) * 0.04) % 0.62 + 0.62) % 0.62) * h;
            const pr = 1.0 + (i % 3) * 0.65;
            ctx.beginPath();
            ctx.arc(px, py, pr, 0, Math.PI * 2);
            ctx.fill();
        }
    };

    return {
        backend: 'canvas2d',
        label: 'Canvas 2D',
        resize,
        render,
        flush: () => {},
        destroy: () => {},
    };
}

// ============================================================================
// Public Entry Point
// ============================================================================

export async function mountHemoglobinDemo(canvas, callbacks = {}) {
    const {
        onReady = () => {},
        onFrame = () => {},
        onStats = () => {},
        onStepChange = () => {},
        onAvatarTalk = () => {},
        onAvatarSpawn = () => {},
        onRandomize = () => {},
        onError = () => {},
        wasmUrl = './hemoglobin.wasm',
        shaderUrl = './shaders.wgsl',
    } = callbacks;

    let wasm = null;
    let renderer = null;
    let rafId = 0;
    let disposed = false;
    let currentStep = 0;

    try {
        wasm = await HemoglobinWasm.load(wasmUrl);
    } catch (err) {
        onError(err.message);
        throw err;
    }

    let activeCanvas = canvas;
    const swapFreshCanvas = () => {
        if (!activeCanvas || !activeCanvas.parentNode) return activeCanvas;
        const fresh = activeCanvas.cloneNode(false);
        activeCanvas.replaceWith(fresh);
        activeCanvas = fresh;
        return activeCanvas;
    };

    const getCssSize = () => ({
        w: Math.max(1, Math.round(activeCanvas.clientWidth || window.innerWidth)),
        h: Math.max(1, Math.round(activeCanvas.clientHeight || window.innerHeight)),
    });

    const mobileInit = isMobileViewport();
    let currentSeed = 42n;
    let currentGrass = mobileInit ? 12000 : 30000;
    let currentFlowers = mobileInit ? 2000 : 4200;

    const cssInit = getCssSize();
    if (mobileInit) {
        wasm.createEx(cssInit.w, cssInit.h, currentSeed, currentGrass, currentFlowers);
    } else {
        wasm.create(cssInit.w, cssInit.h, currentSeed);
    }

    const applyPortraitFraming = (settle = false) => {
        const { w, h } = getCssSize();
        if (w < h) {
            const aspect = Math.max(w / Math.max(h, 1), 0.38);
            const zoomOut = Math.min(88, Math.round((1.0 / aspect - 1.0) * 64));
            if (zoomOut > 4) {
                wasm.orbitCamera(0, 0, zoomOut);
                if (settle) {
                    for (let i = 0; i < 36; i++) wasm.step(0.05);
                }
            }
        }
    };
    applyPortraitFraming(true);

    const geometry = wasm.readGeometry();

    // Try WebGPU first, then WebGL2, then zero-WebGL Canvas 2D (swapping canvas before each fallback so a prior context cannot lock the element).
    let webgpuErr = '';
    try {
        renderer = await createWebGPURenderer(activeCanvas, geometry, shaderUrl);
    } catch (err) {
        webgpuErr = err?.message || String(err);
        console.warn('WebGPU initialization failed, falling back to WebGL2:', webgpuErr);
        renderer = null;
    }

    if (!renderer) {
        swapFreshCanvas();
        try {
            renderer = createWebGL2Renderer(activeCanvas, geometry);
        } catch (err) {
            const webgl2Err = err?.message || String(err);
            console.warn('WebGL2 initialization failed, falling back to Canvas 2D:', webgl2Err);
            renderer = null;
        }
    }

    if (!renderer) {
        swapFreshCanvas();
        try {
            renderer = createCanvas2DRenderer(activeCanvas, geometry);
        } catch (err) {
            console.warn('Canvas 2D initialization failed:', err?.message || String(err));
            renderer = null;
        }
    }

    if (!renderer) {
        const msg = webgpuErr
            ? `No supported graphics backend available in this browser (WebGPU: ${webgpuErr}).`
            : 'No supported graphics backend available in this browser.';
        onError(msg);
        wasm.destroy();
        throw new Error(msg);
    }

    const syncSize = () => {
        const dpr = Math.min(window.devicePixelRatio || 1, isMobileViewport() ? 1.5 : 2);
        const { w, h } = getCssSize();
        wasm.resize(w, h);
        renderer.resize(Math.round(w * dpr), Math.round(h * dpr));
    };

    const resizeObserver = typeof ResizeObserver === 'function' ? new ResizeObserver(syncSize) : null;
    if (resizeObserver) resizeObserver.observe(activeCanvas);
    window.addEventListener('resize', syncSize);
    syncSize();

    // Latest frame snapshot for debug & hit testing
    let latestFrame = null;
    let fpsSmooth = 60;
    let lastTime = performance.now();
    let lastStatsEmit = 0;

    // Interaction: parallax, drag-to-orbit, pinch-zoom, wheel-zoom, tap-to-talk, procedural sound
    const audio = new MeadowAudioSynth();
    const activePointers = new Map();
    let dragStart = null;
    let lastPinchDist = null;
    let pointerMoved = false;
    let draggingCloud = false;
    let lastNx = 0;
    let lastNy = 0;
    let cursorSpeed = 0;

    const hitTestAvatar = (clientX, clientY) => {
        if (!latestFrame || !latestFrame.anchors.length) return -1;
        const rect = activeCanvas.getBoundingClientRect();
        const x = clientX - rect.left;
        const y = clientY - rect.top;
        let bestId = -1;
        let bestDist = 72; // generous touch/click target around avatar body
        for (const a of latestFrame.anchors) {
            if (!a.visible) continue;
            // Anchor sits near head top; avatar torso sits ~42px below.
            const dx = x - a.screenX;
            const dy = y - (a.screenY + 42);
            const d = Math.hypot(dx, dy);
            if (d < bestDist) {
                bestDist = d;
                bestId = a.entityId;
            }
        }
        return bestId;
    };

    const onPointerDown = (e) => {
        try {
            activeCanvas.setPointerCapture(e.pointerId);
        } catch {
            // Synthetic or non-capturable pointer event
        }
        const rect = activeCanvas.getBoundingClientRect();
        const nx = ((e.clientX - rect.left) / Math.max(rect.width, 1)) * 2 - 1;
        const ny = -(((e.clientY - rect.top) / Math.max(rect.height, 1)) * 2 - 1);
        lastNx = nx;
        lastNy = ny;
        activePointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (activePointers.size === 1) {
            dragStart = { x: e.clientX, y: e.clientY, lastX: e.clientX, lastY: e.clientY };
            pointerMoved = false;
            lastPinchDist = null;
            if (hitTestAvatar(e.clientX, e.clientY) < 0 && wasm.cloudDragBegin(nx, ny)) {
                draggingCloud = true;
                activeCanvas.style.cursor = 'grabbing';
                onAvatarSpawn(wasm.avatarCount);
            } else {
                draggingCloud = false;
                wasm.setPointer(nx, ny, 1);
            }
        } else if (activePointers.size === 2) {
            if (draggingCloud) {
                draggingCloud = false;
                audio.playPop();
                onAvatarSpawn(wasm.cloudDragEnd());
            }
            const pts = Array.from(activePointers.values());
            lastPinchDist = Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y);
            pointerMoved = true;
        }
    };

    const onPointerMove = (e) => {
        const rect = activeCanvas.getBoundingClientRect();
        const nx = ((e.clientX - rect.left) / Math.max(rect.width, 1)) * 2 - 1;
        const ny = -(((e.clientY - rect.top) / Math.max(rect.height, 1)) * 2 - 1);
        cursorSpeed = Math.min(3.5, Math.hypot(nx - lastNx, ny - lastNy) * 16.0 + cursorSpeed * 0.5);
        lastNx = nx;
        lastNy = ny;

        if (activePointers.has(e.pointerId)) {
            activePointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
            if (draggingCloud) {
                wasm.cloudDragMove(nx, ny);
                return;
            }
            if (activePointers.size === 2) {
                const pts = Array.from(activePointers.values());
                const dist = Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y);
                if (lastPinchDist !== null) {
                    const zoomDelta = (lastPinchDist - dist) * 0.65;
                    wasm.orbitCamera(0, 0, zoomDelta);
                }
                lastPinchDist = dist;
                return;
            }
            if (dragStart) {
                const dx = e.clientX - dragStart.lastX;
                const dy = e.clientY - dragStart.lastY;
                dragStart.lastX = e.clientX;
                dragStart.lastY = e.clientY;
                if (Math.hypot(e.clientX - dragStart.x, e.clientY - dragStart.y) > 5) {
                    pointerMoved = true;
                }
                wasm.orbitCamera(-dx * 1.15, dy * 0.9, 0);
                wasm.setPointer(nx, ny, 1);
            }
        } else {
            wasm.setPointer(nx, ny, 0);
            const hovered = hitTestAvatar(e.clientX, e.clientY);
            activeCanvas.style.cursor = hovered >= 0 ? 'pointer' : (ny > -0.04 ? 'grab' : 'default');
        }
    };

    const onPointerUp = (e) => {
        const wasSingle = activePointers.size === 1;
        activePointers.delete(e.pointerId);
        if (draggingCloud) {
            draggingCloud = false;
            activeCanvas.style.cursor = 'grab';
            audio.playPop();
            onAvatarSpawn(wasm.cloudDragEnd());
        } else if (wasSingle && !pointerMoved) {
            const hit = hitTestAvatar(e.clientX, e.clientY);
            if (hit >= 0) {
                wasm.triggerTalk(hit);
                audio.playChime(0.95 + (hit % 5) * 0.08);
                onAvatarTalk(hit);
            }
        }
        if (activePointers.size < 2) lastPinchDist = null;
        if (activePointers.size === 0) dragStart = null;
    };

    const onPointerLeave = () => {
        if (activePointers.size === 0) wasm.setPointer(0, 0, 2);
    };

    const onWheel = (e) => {
        e.preventDefault();
        wasm.orbitCamera(0, 0, e.deltaY * 0.14);
    };

    activeCanvas.addEventListener('pointerdown', onPointerDown);
    activeCanvas.addEventListener('pointermove', onPointerMove);
    activeCanvas.addEventListener('pointerup', onPointerUp);
    activeCanvas.addEventListener('pointercancel', onPointerUp);
    activeCanvas.addEventListener('pointerleave', onPointerLeave);
    activeCanvas.addEventListener('wheel', onWheel, { passive: false });

    const setStep = (step) => {
        currentStep = ((step % 4) + 4) % 4;
        wasm.setOnboardingStep(currentStep);
        applyPortraitFraming(false);
        onStepChange(currentStep);
    };

    const triggerTalk = (idx) => {
        wasm.triggerTalk(idx);
        audio.playChime(0.95 + (Math.max(0, idx) % 5) * 0.08);
        onAvatarTalk(idx);
    };

    const randomize = (seed) => {
        const chosen = seed !== undefined
            ? BigInt(seed)
            : BigInt((Date.now() & 0xffffffff) ^ Math.floor(Math.random() * 0xffffffff));
        wasm.randomizeAvatars(chosen);
        onRandomize(chosen);
        return chosen;
    };

    const setAvatar = (idx, archetype, paletteIdx) => {
        wasm.setAvatar(idx, archetype, paletteIdx);
        wasm.triggerTalk(idx);
    };

    const spawnFromCloud = () => {
        const count = wasm.spawnFromCloud();
        audio.playPop();
        onAvatarSpawn(count);
        return count;
    };

    const setAudioEnabled = (flag) => audio.setEnabled(flag);

    const setDensity = (grassCount, flowerCount) => {
        const { w, h } = getCssSize();
        currentGrass = grassCount >>> 0;
        currentFlowers = flowerCount >>> 0;
        wasm.createEx(w, h, currentSeed, currentGrass, currentFlowers);
        wasm.setOnboardingStep(currentStep);
        for (let i = 0; i < 4; i++) wasm.step(0.016);
        latestFrame = wasm.readFrame();
        renderer.render(latestFrame);
        onFrame({
            anchors: latestFrame.anchors,
            step: currentStep,
            timeSec: latestFrame.uniforms[35],
        });
        onStats({
            ...latestFrame.stats,
            avatarCount: wasm.avatarCount,
            fps: fpsSmooth,
            backend: renderer.backend,
            backendLabel: renderer.label,
            wasmRawBytes: wasm.rawBytes,
            wasmGzipBytes: wasm.gzipBytes,
        });
    };

    let paused = false;

    const tick = (now) => {
        if (disposed || paused) return;
        const dtRaw = (now - lastTime) * 0.001;
        lastTime = now;
        const dt = Math.min(Math.max(dtRaw, 0.001), 0.05);
        const instFps = dtRaw > 0.0005 ? 1 / dtRaw : 60;
        fpsSmooth = fpsSmooth * 0.9 + Math.min(instFps, 240) * 0.1;

        wasm.step(dt);
        latestFrame = wasm.readFrame();
        renderer.render(latestFrame);
        const pullW = latestFrame.uniforms[71];
        const dragAmt = draggingCloud && pullW >= 1.0 && pullW < 20.0
            ? Math.max(0.12, Math.min(1.0, 1.0 - ((pullW - 1.0) % 2.0)))
            : 0.0;
        audio.update(latestFrame.uniforms[54], cursorSpeed, dragAmt);
        cursorSpeed *= Math.max(0, 1 - dt * 8.0);

        onFrame({
            anchors: latestFrame.anchors,
            step: currentStep,
            timeSec: latestFrame.uniforms[35],
        });

        if (now - lastStatsEmit > 160) {
            lastStatsEmit = now;
            onStats({
                ...latestFrame.stats,
                avatarCount: wasm.avatarCount,
                fps: fpsSmooth,
                backend: renderer.backend,
                backendLabel: renderer.label,
                wasmRawBytes: wasm.rawBytes,
                wasmGzipBytes: wasm.gzipBytes,
            });
        }

        rafId = requestAnimationFrame(tick);
    };

    const debugHandle = {
        get backend() { return renderer.backend; },
        get ready() { return !disposed; },
        get paused() { return paused; },
        get wasmBytes() { return wasm.rawBytes; },
        get wasmGzipBytes() { return wasm.gzipBytes; },
        get step() { return currentStep; },
        get grassCount() { return currentGrass; },
        get flowerCount() { return currentFlowers; },
        get avatarCount() { return wasm.avatarCount; },
        get audioEnabled() { return audio.enabled; },
        get stats() {
            return latestFrame
                ? { ...latestFrame.stats, avatarCount: wasm.avatarCount, fps: Math.round(fpsSmooth * 10) / 10, backend: renderer.backend }
                : null;
        },
        get anchors() {
            return latestFrame ? latestFrame.anchors.map((a) => ({ ...a })) : [];
        },
        setStep,
        randomize,
        setAvatar,
        spawnFromCloud,
        setDensity,
        setAudioEnabled,
        triggerTalk,
        pause: () => {
            paused = true;
            cancelAnimationFrame(rafId);
        },
        resume: () => {
            if (disposed || !paused) return;
            paused = false;
            lastTime = performance.now();
            rafId = requestAnimationFrame(tick);
        },
        stepSim: (n = 1, dt = 1 / 60) => {
            for (let i = 0; i < n; i++) wasm.step(dt);
        },
        renderNow: () => {
            latestFrame = wasm.readFrame();
            renderer.render(latestFrame);
            if (typeof renderer.flush === 'function') renderer.flush();
            onFrame({
                anchors: latestFrame.anchors,
                step: currentStep,
                timeSec: latestFrame.uniforms[35],
            });
            onStats({
                ...latestFrame.stats,
                avatarCount: wasm.avatarCount,
                fps: fpsSmooth,
                backend: renderer.backend,
                backendLabel: renderer.label,
                wasmRawBytes: wasm.rawBytes,
                wasmGzipBytes: wasm.gzipBytes,
            });
        },
        setPointer: (nx, ny, down = 0) => wasm.setPointer(nx, ny, down),
        cloudDragBegin: (nx, ny) => wasm.cloudDragBegin(nx, ny),
        cloudDragMove: (nx, ny) => wasm.cloudDragMove(nx, ny),
        cloudDragEnd: () => wasm.cloudDragEnd(),
        stepFrames: (n = 1, dt = 1 / 60) => {
            for (let i = 0; i < n; i++) wasm.step(dt);
            latestFrame = wasm.readFrame();
            renderer.render(latestFrame);
        },
        orbit: (dx, dy, zoom = 0) => wasm.orbitCamera(dx, dy, zoom),
        getCanvasSize: () => ({ css: getCssSize(), backing: { w: activeCanvas.width, h: activeCanvas.height } }),
    };
    window.__hemoDebug = debugHandle;

    // Render one immediate frame before signaling ready
    wasm.step(0.016);
    latestFrame = wasm.readFrame();
    renderer.render(latestFrame);
    onReady({
        backend: renderer.backend,
        backendLabel: renderer.label,
        wasmRawBytes: wasm.rawBytes,
        wasmGzipBytes: wasm.gzipBytes,
        avatarCount: wasm.avatarCount,
        initialGrass: currentGrass,
        initialFlowers: currentFlowers,
        canvas: activeCanvas,
        anchors: latestFrame.anchors,
        stats: latestFrame.stats,
    });
    onFrame({ anchors: latestFrame.anchors, step: currentStep, timeSec: latestFrame.uniforms[35] });
    onStats({
        ...latestFrame.stats,
        avatarCount: wasm.avatarCount,
        fps: 60,
        backend: renderer.backend,
        backendLabel: renderer.label,
        wasmRawBytes: wasm.rawBytes,
        wasmGzipBytes: wasm.gzipBytes,
    });

    lastTime = performance.now();
    rafId = requestAnimationFrame(tick);

    const destroy = () => {
        disposed = true;
        cancelAnimationFrame(rafId);
        if (resizeObserver) resizeObserver.disconnect();
        window.removeEventListener('resize', syncSize);
        activeCanvas.removeEventListener('pointerdown', onPointerDown);
        activeCanvas.removeEventListener('pointermove', onPointerMove);
        activeCanvas.removeEventListener('pointerup', onPointerUp);
        activeCanvas.removeEventListener('pointercancel', onPointerUp);
        activeCanvas.removeEventListener('pointerleave', onPointerLeave);
        activeCanvas.removeEventListener('wheel', onWheel);
        audio.destroy();
        renderer.destroy();
        wasm.destroy();
        if (window.__hemoDebug === debugHandle) {
            delete window.__hemoDebug;
        }
    };

    return {
        backend: renderer.backend,
        backendLabel: renderer.label,
        setStep,
        randomize,
        setAvatar,
        spawnFromCloud,
        setAudioEnabled,
        get audioEnabled() { return audio.enabled; },
        get avatarCount() { return wasm.avatarCount; },
        setDensity,
        triggerTalk,
        orbit: debugHandle.orbit,
        destroy,
    };
}
