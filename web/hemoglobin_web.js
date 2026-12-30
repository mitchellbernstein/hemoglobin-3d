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
    return 66554; // Verified gzipped size of web/hemoglobin.wasm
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

    // Explicit bind group layouts (distinct binding numbers 0..7 in @group(0))
    const sceneBGL = device.createBindGroupLayout({
        label: 'scene_bgl',
        entries: [
            { binding: 0, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, buffer: { type: 'uniform' } },
            { binding: 1, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, buffer: { type: 'read-only-storage' } },
            { binding: 2, visibility: GPUShaderStage.VERTEX, buffer: { type: 'read-only-storage' } },
            { binding: 3, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT, buffer: { type: 'read-only-storage' } },
            { binding: 10, visibility: GPUShaderStage.VERTEX, texture: { sampleType: 'float' } },
            { binding: 11, visibility: GPUShaderStage.VERTEX, sampler: { type: 'filtering' } },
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
        ],
    });

    const sceneLayout = device.createPipelineLayout({ bindGroupLayouts: [sceneBGL] });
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

    const extractPipe = device.createRenderPipeline({
        label: 'bloom_extract_pipe',
        layout: extractLayout,
        vertex: { module: shaderModule, entryPoint: 'tonemap_vs' },
        fragment: { module: shaderModule, entryPoint: 'bloom_extract_fs', targets: [{ format: hdrFormat }] },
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

    let meshInstCap = 16;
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

    const linearSampler = device.createSampler({
        magFilter: 'linear',
        minFilter: 'linear',
        addressModeU: 'clamp-to-edge',
        addressModeV: 'clamp-to-edge',
    });

    // Separate blur uniform buffers so queued passes never overwrite each other pre-submit
    const blurBufs = [0, 1, 2, 3].map((idx) =>
        device.createBuffer({
            label: `blur_p_${idx}`,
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

    let sceneBG = null;
    const rebuildSceneBG = () => {
        sceneBG = device.createBindGroup({
            layout: sceneBGL,
            entries: [
                { binding: 0, resource: { buffer: uniformBuffer } },
                { binding: 1, resource: { buffer: meshInstBuf } },
                { binding: 2, resource: { buffer: grassInstBuf } },
                { binding: 3, resource: { buffer: lightBuf } },
                { binding: 10, resource: bendView },
                { binding: 11, resource: linearSampler },
            ],
        });
    };
    rebuildSceneBG();

    let hdrTex = null;
    let hdrView = null;
    let depthTex = null;
    let depthView = null;
    let bloomTexA = null;
    let bloomViewA = null;
    let bloomTexB = null;
    let bloomViewB = null;
    let dofTexA = null;
    let dofViewA = null;
    let dofTexB = null;
    let dofViewB = null;
    let extractBG = null;
    let blurBGs = [];
    let dofBGs = [];
    let tonemapBG = null;
    let curW = 0;
    let curH = 0;
    let lost = false;

    device.lost.then((info) => {
        if (info.reason !== 'destroyed') {
            lost = true;
            console.warn('WebGPU device lost:', info.message);
        }
    });

    const destroyTargets = () => {
        if (hdrTex) hdrTex.destroy();
        if (depthTex) depthTex.destroy();
        if (bloomTexA) bloomTexA.destroy();
        if (bloomTexB) bloomTexB.destroy();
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

        hdrTex = device.createTexture({
            label: 'hdr_color',
            size: [nw, nh],
            format: hdrFormat,
            usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
        });
        hdrView = hdrTex.createView();

        depthTex = device.createTexture({
            label: 'hdr_depth',
            size: [nw, nh],
            format: depthFormat,
            usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
        });
        depthView = depthTex.createView();

        const bw = Math.max(1, Math.floor(nw * 0.25));
        const bh = Math.max(1, Math.floor(nh * 0.25));
        bloomTexA = device.createTexture({
            label: 'bloom_a',
            size: [bw, bh],
            format: hdrFormat,
            usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
        });
        bloomViewA = bloomTexA.createView();

        bloomTexB = device.createTexture({
            label: 'bloom_b',
            size: [bw, bh],
            format: hdrFormat,
            usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
        });
        bloomViewB = bloomTexB.createView();

        const dw = Math.max(1, Math.floor(nw * 0.5));
        const dh = Math.max(1, Math.floor(nh * 0.5));
        dofTexA = device.createTexture({
            label: 'dof_a',
            size: [dw, dh],
            format: hdrFormat,
            usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
        });
        dofViewA = dofTexA.createView();

        dofTexB = device.createTexture({
            label: 'dof_b',
            size: [dw, dh],
            format: hdrFormat,
            usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING,
        });
        dofViewB = dofTexB.createView();

        const invBw = 1 / bw;
        const invBh = 1 / bh;
        device.queue.writeBuffer(blurBufs[0], 0, new Float32Array([invBw * 1.15, 0, 0, 0]));
        device.queue.writeBuffer(blurBufs[1], 0, new Float32Array([0, invBh * 1.15, 0, 0]));
        device.queue.writeBuffer(blurBufs[2], 0, new Float32Array([invBw * 2.35, 0, 0, 0]));
        device.queue.writeBuffer(blurBufs[3], 0, new Float32Array([0, invBh * 2.35, 0, 0]));
        device.queue.writeBuffer(dofBufs[0], 0, new Float32Array([(1 / dw) * 1.0, 0, 0, 0]));
        device.queue.writeBuffer(dofBufs[1], 0, new Float32Array([0, (1 / dh) * 1.0, 0, 0]));
        device.queue.writeBuffer(dofBufs[2], 0, new Float32Array([(1 / dw) * 1.8, 0, 0, 0]));
        device.queue.writeBuffer(dofBufs[3], 0, new Float32Array([0, (1 / dh) * 1.8, 0, 0]));

        extractBG = device.createBindGroup({
            layout: extractBGL,
            entries: [
                { binding: 4, resource: hdrView },
                { binding: 5, resource: linearSampler },
            ],
        });

        blurBGs = [
            device.createBindGroup({
                layout: blurBGL,
                entries: [
                    { binding: 4, resource: bloomViewA },
                    { binding: 5, resource: linearSampler },
                    { binding: 6, resource: { buffer: blurBufs[0] } },
                ],
            }),
            device.createBindGroup({
                layout: blurBGL,
                entries: [
                    { binding: 4, resource: bloomViewB },
                    { binding: 5, resource: linearSampler },
                    { binding: 6, resource: { buffer: blurBufs[1] } },
                ],
            }),
            device.createBindGroup({
                layout: blurBGL,
                entries: [
                    { binding: 4, resource: bloomViewA },
                    { binding: 5, resource: linearSampler },
                    { binding: 6, resource: { buffer: blurBufs[2] } },
                ],
            }),
            device.createBindGroup({
                layout: blurBGL,
                entries: [
                    { binding: 4, resource: bloomViewB },
                    { binding: 5, resource: linearSampler },
                    { binding: 6, resource: { buffer: blurBufs[3] } },
                ],
            }),
        ];

        dofBGs = [
            device.createBindGroup({
                layout: blurBGL,
                entries: [
                    { binding: 4, resource: hdrView },
                    { binding: 5, resource: linearSampler },
                    { binding: 6, resource: { buffer: dofBufs[0] } },
                ],
            }),
            device.createBindGroup({
                layout: blurBGL,
                entries: [
                    { binding: 4, resource: dofViewB },
                    { binding: 5, resource: linearSampler },
                    { binding: 6, resource: { buffer: dofBufs[1] } },
                ],
            }),
            device.createBindGroup({
                layout: blurBGL,
                entries: [
                    { binding: 4, resource: dofViewA },
                    { binding: 5, resource: linearSampler },
                    { binding: 6, resource: { buffer: dofBufs[2] } },
                ],
            }),
            device.createBindGroup({
                layout: blurBGL,
                entries: [
                    { binding: 4, resource: dofViewB },
                    { binding: 5, resource: linearSampler },
                    { binding: 6, resource: { buffer: dofBufs[3] } },
                ],
            }),
        ];

        tonemapBG = device.createBindGroup({
            layout: tonemapBGL,
            entries: [
                { binding: 0, resource: { buffer: uniformBuffer } },
                { binding: 4, resource: hdrView },
                { binding: 5, resource: linearSampler },
                { binding: 7, resource: bloomViewA },
                { binding: 8, resource: depthView },
                { binding: 9, resource: dofViewA },
            ],
        });
    };

    const render = (frame) => {
        if (lost || !hdrView) return;

        // Grow storage buffers if Blood emits more instances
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

        // Upload per-frame buffers
        device.queue.writeBuffer(uniformBuffer, 0, frame.uniforms, 0, FLOAT_STRIDE_UNIFORMS);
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

        // Pass 1: Main HDR 3D Scene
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

        if (frame.pointLightCount > 0) {
            scenePass.setPipeline(haloPipe);
            scenePass.draw(6, frame.pointLightCount, 0, 0);
        }
        scenePass.end();

        // Pass 2: Quarter-res bloom extract
        const exPass = encoder.beginRenderPass({
            colorAttachments: [{ view: bloomViewA, clearValue: { r: 0, g: 0, b: 0, a: 1 }, loadOp: 'clear', storeOp: 'store' }],
        });
        exPass.setPipeline(extractPipe);
        exPass.setBindGroup(0, extractBG);
        exPass.draw(3, 1, 0, 0);
        exPass.end();

        // Pass 3..6: Dual-radius separable Gaussian bloom (H1 -> V1 -> H2 -> V2)
        const blurTargets = [bloomViewB, bloomViewA, bloomViewB, bloomViewA];
        for (let i = 0; i < 4; i++) {
            const bp = encoder.beginRenderPass({
                colorAttachments: [{ view: blurTargets[i], clearValue: { r: 0, g: 0, b: 0, a: 1 }, loadOp: 'clear', storeOp: 'store' }],
            });
            bp.setPipeline(blurPipe);
            bp.setBindGroup(0, blurBGs[i]);
            bp.draw(3, 1, 0, 0);
            bp.end();
        }

        // Pass 7..10: Smooth 4-pass half-res separable DoF bokeh blur
        const dofTargets = [dofViewB, dofViewA, dofViewB, dofViewA];
        for (let i = 0; i < 4; i++) {
            const dp = encoder.beginRenderPass({
                colorAttachments: [{ view: dofTargets[i], clearValue: { r: 0, g: 0, b: 0, a: 1 }, loadOp: 'clear', storeOp: 'store' }],
            });
            dp.setPipeline(blurPipe);
            dp.setBindGroup(0, dofBGs[i]);
            dp.draw(3, 1, 0, 0);
            dp.end();
        }

        // Pass 9: Depth-of-field bokeh + bloom + ACES Filmic tonemap + vignette + sRGB
        const swapView = context.getCurrentTexture().createView();
        const tmPass = encoder.beginRenderPass({
            colorAttachments: [{ view: swapView, clearValue: { r: 0, g: 0, b: 0, a: 1 }, loadOp: 'clear', storeOp: 'store' }],
        });
        tmPass.setPipeline(tonemapPipe);
        tmPass.setBindGroup(0, tonemapBG);
        tmPass.draw(3, 1, 0, 0);
        tmPass.end();

        device.queue.submit([encoder.finish()]);
    };

    const destroy = () => {
        destroyTargets();
        vertexBuffer.destroy();
        indexBuffer.destroy();
        uniformBuffer.destroy();
        meshInstBuf.destroy();
        grassInstBuf.destroy();
        lightBuf.destroy();
        bendTex.destroy();
        blurBufs.forEach((b) => b.destroy());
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
float billow3D(vec3 p) {
    float sum = 0.0;
    float amp = 0.56;
    float freq = 1.0;
    for (int i = 0; i < 3; i++) {
        float n = valueNoise3D(p * freq) * 2.0 - 1.0;
        float puff = 1.0 - pow(max(abs(n), 1e-5), 0.72);
        sum += amp * puff;
        p += vec3(5.3, 2.9, 9.1);
        freq *= 2.08;
        amp *= 0.47;
    }
    return sum;
}
float ignJitter(vec2 px) {
    return fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));
}
float cloudShadow(vec2 xz, float time) {
    vec2 uv = xz * 0.085 + vec2(time * 0.035, time * 0.012);
    float n = valueNoise(uv) * 0.62 + valueNoise(uv * 2.1 + vec2(4.3, -2.1)) * 0.38;
    return mix(0.68, 1.0, smoothstep(0.32, 0.72, n));
}
vec3 safeNorm(vec3 v) {
    float l2 = dot(v, v);
    return l2 > 1e-8 ? v * inversesqrt(l2) : vec3(0.0, 1.0, 0.0);
}
vec4 clipZoToGl(vec4 c) {
    return vec4(c.x, c.y, c.z * 2.0 - c.w, c.w);
}
const float BEND_X_MIN = -9.5;
const float BEND_X_SPAN = 19.0;
const float BEND_Z_MIN = -7.5;
const float BEND_Z_SPAN = 14.0;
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
            minSh = min(minSh, smoothstep(0.24, 0.58, d));
        }
    }
    return mix(0.38, 1.0, minSh);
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
                    occ = min(occ, smoothstep(0.20, 0.50, dPerp));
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
        ao *= mix(0.42, 1.0, smoothstep(0.05, 0.72, dot(d, d)));
    }
    return ao;
}
`;

const GLSL_TONEMAP_FUNCS = /* glsl */ `
vec3 acesFilmic(vec3 x) {
    vec3 v = clamp(x, 0.0, 100.0);
    return clamp((v * (2.51 * v + 0.03)) / (v * (2.43 * v + 0.59) + 0.14), 0.0, 1.0);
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
        in vec2 vNdc;
        out vec4 fragColor;
        uniform mat4 uInvVP;
        uniform vec4 uCamPosTime;
        uniform vec4 uSunDirInt;
        uniform vec4 uSkyZenith;
        uniform vec4 uSkyHorizon;
        uniform vec4 uCloudPull;
        uniform float uDirectOutput;
        uniform float uExposure;
        ${GLSL_COMMON}
        ${GLSL_TONEMAP_FUNCS}
        float hgPhase(float mu, float g) {
            float g2 = g * g;
            float denom = max(1.0 + g2 - 2.0 * g * mu, 0.02);
            return (1.0 - g2) / (4.0 * 3.14159265 * denom * sqrt(denom));
        }
        float cumulusLobe(vec3 p, vec3 c, vec3 rad) {
            return max(0.0, 1.0 - length((p - c) / rad));
        }
        float sampleCloudDensity(vec3 p, float time, vec4 cloudPull) {
            vec3 drift = vec3(sin(time * 0.045) * 1.4, 0.0, 0.0);
            vec3 q = p - drift;
            if (cloudPull.w <= 0.01 && (abs(q.x) > 52.0 || q.y < -0.5 || q.y > 17.5)) return 0.0;
            float hero = cumulusLobe(q, vec3(0.0, 4.2, -52.0), vec3(10.8, 6.8, 8.6));
            hero = max(hero, cumulusLobe(q, vec3(-8.8, 2.5, -50.8), vec3(8.6, 5.2, 7.2)));
            hero = max(hero, cumulusLobe(q, vec3(9.2, 2.8, -51.2), vec3(8.8, 5.4, 7.4)));
            hero = max(hero, cumulusLobe(q, vec3(-15.5, 1.8, -49.5), vec3(6.4, 3.8, 5.6)));
            hero = max(hero, cumulusLobe(q, vec3(15.8, 2.0, -49.8), vec3(6.2, 3.9, 5.5)));
            hero = max(hero, cumulusLobe(q, vec3(2.0, 8.8, -52.6), vec3(6.6, 5.6, 6.2)));
            hero = max(hero, cumulusLobe(q, vec3(-4.6, 7.4, -52.2), vec3(5.8, 4.8, 5.6)));
            hero = max(hero, cumulusLobe(q, vec3(6.8, 6.8, -52.4), vec3(4.6, 3.8, 4.6)));
            float leftC = max(
                cumulusLobe(q, vec3(-40.0, 3.2, -54.0), vec3(9.4, 5.6, 7.4)),
                cumulusLobe(q, vec3(-33.0, 1.8, -52.5), vec3(6.6, 4.0, 5.6))
            );
            float rightC = max(
                cumulusLobe(q, vec3(38.5, 4.0, -53.0), vec3(9.6, 6.0, 7.6)),
                cumulusLobe(q, vec3(31.4, 2.2, -51.8), vec3(6.8, 4.2, 5.8))
            );
            float shape = max(hero, max(leftC, rightC));
            if (cloudPull.w > 0.01) {
                vec3 anchor = vec3(0.0, 6.0, -48.0);
                vec3 seg = cloudPull.xyz - anchor;
                float segLenSq = max(dot(seg, seg), 1.0);
                float h = clamp(dot(p - anchor, seg) / segLenSq, 0.0, 1.0);
                vec3 closest = anchor + seg * h;
                float tubeR = mix(5.2, 1.85, h) * (0.65 + 0.35 * cloudPull.w);
                shape = max(shape, max(0.0, 1.0 - length(p - closest) / tubeR) * cloudPull.w);
            }
            if (shape <= 0.02) return 0.0;
            float baseCut = smoothstep(0.35, 2.25, q.y + (cloudPull.w > 0.01 ? 5.5 : 0.0));
            vec3 warp = vec3(
                valueNoise3D(q * 0.13 + vec3(1.7, 0.0, 3.1)) - 0.5,
                valueNoise3D(q * 0.13 + vec3(5.3, 2.1, 0.4)) - 0.5,
                valueNoise3D(q * 0.13 + vec3(2.9, 4.7, 6.2)) - 0.5
            ) * 2.1;
            float billow = billow3D((q + warp) * 0.17 + vec3(time * 0.012, 0.0, 0.0));
            float cleft = valueNoise(q.xz * 0.19 + vec2(3.1, -1.7));
            float erosion = (1.0 - billow) * 0.50 + (1.0 - cleft) * 0.14 * smoothstep(1.8, 7.5, q.y);
            return smoothstep(0.08, 0.42, shape * baseCut - erosion);
        }
        float sampleCloudDensityCheap(vec3 p, float time, vec4 cloudPull) {
            vec3 drift = vec3(sin(time * 0.045) * 1.4, 0.0, 0.0);
            vec3 q = p - drift;
            if (cloudPull.w <= 0.01 && (abs(q.x) > 52.0 || q.y < -0.5 || q.y > 17.5)) return 0.0;
            float hero = cumulusLobe(q, vec3(0.0, 4.2, -52.0), vec3(10.8, 6.8, 8.6));
            hero = max(hero, cumulusLobe(q, vec3(-8.8, 2.5, -50.8), vec3(8.6, 5.2, 7.2)));
            hero = max(hero, cumulusLobe(q, vec3(9.2, 2.8, -51.2), vec3(8.8, 5.4, 7.4)));
            hero = max(hero, cumulusLobe(q, vec3(-15.5, 1.8, -49.5), vec3(6.4, 3.8, 5.6)));
            hero = max(hero, cumulusLobe(q, vec3(15.8, 2.0, -49.8), vec3(6.2, 3.9, 5.5)));
            hero = max(hero, cumulusLobe(q, vec3(2.0, 8.8, -52.6), vec3(6.6, 5.6, 6.2)));
            hero = max(hero, cumulusLobe(q, vec3(-4.6, 7.4, -52.2), vec3(5.8, 4.8, 5.6)));
            hero = max(hero, cumulusLobe(q, vec3(6.8, 6.8, -52.4), vec3(4.6, 3.8, 4.6)));
            float leftC = max(
                cumulusLobe(q, vec3(-40.0, 3.2, -54.0), vec3(9.4, 5.6, 7.4)),
                cumulusLobe(q, vec3(-33.0, 1.8, -52.5), vec3(6.6, 4.0, 5.6))
            );
            float rightC = max(
                cumulusLobe(q, vec3(38.5, 4.0, -53.0), vec3(9.6, 6.0, 7.6)),
                cumulusLobe(q, vec3(31.4, 2.2, -51.8), vec3(6.8, 4.2, 5.8))
            );
            float shape = max(hero, max(leftC, rightC));
            if (cloudPull.w > 0.01) {
                vec3 anchor = vec3(0.0, 6.0, -48.0);
                vec3 seg = cloudPull.xyz - anchor;
                float segLenSq = max(dot(seg, seg), 1.0);
                float h = clamp(dot(p - anchor, seg) / segLenSq, 0.0, 1.0);
                vec3 closest = anchor + seg * h;
                float tubeR = mix(5.2, 1.85, h) * (0.65 + 0.35 * cloudPull.w);
                shape = max(shape, max(0.0, 1.0 - length(p - closest) / tubeR) * cloudPull.w);
            }
            if (shape <= 0.02) return 0.0;
            float baseCut = smoothstep(0.35, 2.25, q.y + (cloudPull.w > 0.01 ? 5.5 : 0.0));
            float coarse = valueNoise3D(q * 0.16 + vec3(time * 0.012, 0.0, 0.0));
            return smoothstep(0.08, 0.44, shape * baseCut - (1.0 - coarse) * 0.42);
        }
        float mountainHeight(vec2 xz) {
            vec2 q = xz * 0.055 + vec2(1.4, -0.9);
            vec2 w = vec2(
                valueNoise(q * 1.15 + vec2(2.3, 7.1)) - 0.5,
                valueNoise(q * 1.15 + vec2(6.4, 1.9)) - 0.5
            ) * 0.65;
            vec2 p = q + w;
            float h = 0.0;
            float amp = 1.0;
            float weight = 1.0;
            float normSum = 0.0;
            for (int i = 0; i < 4; i++) {
                float n = valueNoise(p) * 2.0 - 1.0;
                float ridge = 1.0 - abs(n);
                ridge = ridge * ridge * weight;
                weight = clamp(ridge * 1.65, 0.35, 1.0);
                h += ridge * amp;
                normSum += amp;
                p = vec2(p.x * 1.62 - p.y * 1.24, p.x * 1.24 + p.y * 1.62) + vec2(4.7, 2.3);
                amp *= 0.48;
            }
            h /= max(normSum, 0.001);
            float depthRise = smoothstep(-22.0, -52.0, xz.y);
            float valley = 1.0 - 0.52 * exp(-(xz.x * xz.x) * 0.0032);
            float sidePeaks = 1.0 + 0.38 * smoothstep(10.0, 34.0, abs(xz.x));
            return -1.4 + (h * 11.8 * valley * sidePeaks + 2.8 * valley) * (0.28 + 0.72 * depthRise);
        }
        vec3 mountainNormal(vec2 xz) {
            float eps = 0.20;
            return safeNorm(vec3(
                mountainHeight(xz - vec2(eps, 0.0)) - mountainHeight(xz + vec2(eps, 0.0)),
                2.0 * eps,
                mountainHeight(xz - vec2(0.0, eps)) - mountainHeight(xz + vec2(0.0, eps))
            ));
        }
        void main() {
            vec4 wf = uInvVP * vec4(vNdc, 1.0, 1.0);
            vec3 ro = uCamPosTime.xyz;
            vec3 rd = safeNorm(wf.xyz / max(wf.w, 1e-5) - ro);
            float time = uCamPosTime.w;
            vec3 sunDir = safeNorm(uSunDirInt.xyz);
            float mu = dot(rd, sunDir);
            float elev = clamp(rd.y, -0.25, 1.0);
            float grad = pow(max(clamp(1.0 - clamp(elev, 0.0, 1.0) * 1.48, 0.0, 1.0), 1e-5), 1.32);
            vec3 sky = mix(vec3(0.028, 0.125, 0.50), vec3(0.17, 0.35, 0.66), grad);
            float bandDiff = rd.y - 0.015;
            sky += vec3(0.36, 0.50, 0.72) * (exp(-(bandDiff * bandDiff) * 34.0) * 0.18);
            float sunCos = max(mu, 1e-5);
            sky += vec3(0.92, 0.84, 0.66) * (pow(sunCos, 12.0) * 0.10 + pow(sunCos, 160.0) * 0.22);

            if (rd.z < -0.12 && rd.y > -0.12) {
                float tNear = max(0.0, (-36.0 - ro.z) / rd.z);
                float tFar = (-68.0 - ro.z) / rd.z;
                if (uCloudPull.w > 0.01) tNear = max(0.0, (-2.0 - ro.z) / rd.z);
                if (tFar > tNear) {
                    const int STEPS = 32;
                    float dt = (tFar - tNear) / float(STEPS);
                    float jitter = ignJitter(gl_FragCoord.xy) * dt;
                    float trans = 1.0;
                    vec3 lightAcc = vec3(0.0);
                    float phase = 0.22 + 0.335 * hgPhase(mu, 0.64) + 0.043 * hgPhase(mu, 0.89) + 0.130 * hgPhase(mu, -0.28);
                    float frontRel = smoothstep(0.0, 0.85, -mu);
                    vec3 sunCol = vec3(1.38, 1.26, 1.06);
                    vec3 skyAmb = vec3(0.18, 0.26, 0.44);
                    vec3 groundBounce = vec3(0.14, 0.20, 0.30);
                    for (int i = 0; i < STEPS; i++) {
                        float t = tNear + jitter + float(i) * dt;
                        vec3 p = ro + rd * t;
                        float d = sampleCloudDensity(p, time, uCloudPull);
                        if (d > 0.008) {
                            float ds = sampleCloudDensityCheap(p + sunDir * 1.5, time, uCloudPull) * 0.65
                                     + sampleCloudDensityCheap(p + sunDir * 3.6, time, uCloudPull) * 0.95
                                     + sampleCloudDensityCheap(p + sunDir * 7.2, time, uCloudPull) * 1.25
                                     + sampleCloudDensityCheap(p + sunDir * 13.0, time, uCloudPull) * 1.45;
                            float tau = ds * 1.45;
                            float beam = phase * exp(-tau);
                            float multi = (0.406 + 0.103 * mu) * exp(-0.32 * tau)
                                        + (0.221 + 0.020 * mu) * exp(-0.094 * tau)
                                        + 0.068 * exp(-0.034 * tau);
                            float powder = 1.0 - exp(-d * 3.8);
                            float dUp = sampleCloudDensityCheap(p + vec3(0.0, 3.6, 0.0), time, uCloudPull);
                            float openSky = exp(-dUp * 1.65);
                            float relief = mix(1.0, mix(0.32, 1.0, openSky), frontRel);
                            float hNorm = clamp((p.y - 0.5) / 9.5, 0.0, 1.0);
                            vec3 directL = sunCol * ((beam * 0.92 + multi * 0.78) * (0.58 + 0.52 * powder) * relief);
                            vec3 ambL = mix(groundBounce, skyAmb, clamp(0.22 + openSky * 0.54 + hNorm * 0.28, 0.0, 1.0));
                            vec3 cCol = directL + ambL * 0.62;
                            float alpha = 1.0 - exp(-d * dt * 0.64);
                            lightAcc += trans * cCol * alpha;
                            trans *= (1.0 - alpha);
                            if (trans < 0.02) break;
                        }
                    }
                    sky = sky * trans + lightAcc;
                }
            }

            if (rd.y < 0.30 && rd.z < 0.12) {
                float t = 14.0;
                float prevT = t;
                bool hitM = false;
                for (int i = 0; i < 28; i++) {
                    vec3 p = ro + rd * t;
                    if (p.y <= mountainHeight(p.xz)) { hitM = true; break; }
                    prevT = t;
                    t += max(0.55, (t - 10.0) * 0.075);
                    if (t > 54.0) break;
                }
                if (hitM) {
                    float lo = prevT;
                    float hi = t;
                    for (int r = 0; r < 4; r++) {
                        float mid = (lo + hi) * 0.5;
                        vec3 mp = ro + rd * mid;
                        if (mp.y <= mountainHeight(mp.xz)) hi = mid; else lo = mid;
                    }
                    float ht = (lo + hi) * 0.5;
                    vec3 mp = ro + rd * ht;
                    vec3 mn = mountainNormal(mp.xz);
                    float slope = clamp(mn.y, 0.0, 1.0);
                    float hNorm = clamp((mp.y + 0.5) / 11.0, 0.0, 1.0);
                    vec3 forest = vec3(0.018, 0.048, 0.024);
                    vec3 moss = vec3(0.056, 0.112, 0.040);
                    vec3 rock = vec3(0.105, 0.125, 0.165);
                    float rockMask = 1.0 - smoothstep(0.62, 0.84, slope);
                    vec3 mAlbedo = mix(mix(forest, moss, hNorm * 0.7), rock, rockMask * 0.78);
                    float ndl = clamp(dot(mn, sunDir), 0.0, 1.0);
                    vec3 shadowAmb = vec3(0.030, 0.068, 0.165);
                    vec3 sunTint = vec3(1.18, 1.06, 0.88);
                    float rim = pow(max(1.0 - clamp(dot(mn, -rd), 0.0, 1.0), 1e-5), 3.0) * smoothstep(0.1, 0.8, ndl + 0.25) * 0.14;
                    vec3 mLit = mAlbedo * (shadowAmb * 1.6 + sunTint * ndl * 2.15) + vec3(0.28, 0.38, 0.52) * rim;
                    float valleyMist = exp(-max(mp.y + 0.6, 0.0) * 0.55) * 0.26;
                    float aerial = 1.0 - exp(-max(ht - 18.0, 0.0) * 0.026);
                    sky = mix(mLit, vec3(0.18, 0.33, 0.56), clamp(aerial * 0.56 + valleyMist, 0.0, 0.68));
                }
            }

            sky = max(sky, vec3(0.0));
            if (uDirectOutput > 0.5) {
                fragColor = vec4(linearToSrgb(acesFilmic(sky * uExposure)), 1.0);
            } else {
                fragColor = vec4(sky, 0.0);
            }
        }`, 'sky');

    const hillsProg = compileGLProgram(gl, `#version 300 es
        precision highp float;
        layout(location = 0) in vec4 aPosU;
        layout(location = 1) in vec4 aNormV;
        layout(location = 2) in vec4 aColor;
        uniform mat4 uVP;
        ${GLSL_COMMON}
        void main() {
            gl_Position = clipZoToGl(uVP * vec4(aPosU.xyz, 1.0));
        }`,
        `#version 300 es
        precision highp float;
        out vec4 fragColor;
        void main() { fragColor = vec4(0.12, 0.22, 0.38, 0.0); }`, 'hills');

    const terrainProg = compileGLProgram(gl, `#version 300 es
        precision highp float;
        layout(location = 0) in vec4 aPosU;
        layout(location = 1) in vec4 aNormV;
        layout(location = 2) in vec4 aColor;
        uniform mat4 uVP;
        out vec3 vWorldP;
        out vec3 vWorldN;
        out vec3 vColor;
        ${GLSL_COMMON}
        void main() {
            gl_Position = clipZoToGl(uVP * vec4(aPosU.xyz, 1.0));
            vWorldP = aPosU.xyz;
            vWorldN = safeNorm(aNormV.xyz);
            vColor = aColor.rgb;
        }`,
        `#version 300 es
        precision highp float;
        in vec3 vWorldP;
        in vec3 vWorldN;
        in vec3 vColor;
        out vec4 fragColor;
        uniform vec4 uCamPosTime;
        uniform vec4 uSunDirInt;
        uniform vec4 uGroundAmbExp;
        uniform vec4 uFogCol;
        uniform float uDirectOutput;
        ${GLSL_COMMON}
        ${GLSL_POINT_LIGHTS}
        ${GLSL_TONEMAP_FUNCS}
        void main() {
            vec2 xz = vWorldP.xz;
            float n1 = valueNoise(xz * 3.2);
            float n2 = valueNoise(xz * 12.0 + vec2(4.1, -2.7));
            float n3 = valueNoise(xz * 28.0 - vec2(1.9, 5.4));
            float turf = n1 * 0.45 + n2 * 0.35 + n3 * 0.20;
            float nxDet = (valueNoise((xz + vec2(0.08, 0.0)) * 12.0) - n2) * 0.65;
            float nzDet = (valueNoise((xz + vec2(0.0, 0.08)) * 12.0) - n2) * 0.65;
            vec3 n = safeNorm(vWorldN + vec3(-nxDet, 0.0, -nzDet));
            vec3 sunDir = safeNorm(uSunDirInt.xyz);
            float ndl = 0.28 + 0.72 * clamp(dot(n, sunDir), 0.0, 1.0);
            float cShadow = cloudShadow(xz, uCamPosTime.w);
            float sShadow = evalSunShadow(vWorldP, sunDir);
            float ao = evalContactAO(xz);
            vec3 albedo = mix(vec3(0.010, 0.046, 0.006), vec3(0.052, 0.145, 0.018), smoothstep(0.18, 0.86, turf));
            vec3 pt = evalPointLightsShadowed(vWorldP, n, 0.42);
            vec3 col = albedo * ndl * cShadow * sShadow * ao + pt * (0.06 + albedo * 0.42);
            float dist = length(uCamPosTime.xyz - vWorldP);
            float fog = smoothstep(10.5, 24.5, dist) * 0.50;
            col = mix(col, vec3(0.15, 0.27, 0.46), fog);
            float bloomW = clamp((pt.r + pt.g + pt.b) * 0.02, 0.0, 0.15) * (1.0 - fog);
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
        uniform vec4 uCursorRad;
        uniform float uWind;
        uniform sampler2D uBendTex;
        out vec3 vColor;
        out vec2 vUv;
        out vec2 vKindFog;
        out vec2 vPhaseBloom;
        out vec3 vPtGlow;
        ${GLSL_COMMON}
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
            if (dist > 25.0) {
                gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
                vColor = vec3(0.0); vUv = vec2(0.0); vKindFog = vec2(-1.0, 1.0); vPhaseBloom = vec2(0.0); vPtGlow = vec3(0.0);
                return;
            }
            float t = uCamPosTime.w;
            vec3 sunDir = safeNorm(uSunDirInt.xyz);
            vec3 camFwd = safeNorm(toCam);
            vec3 camRight = safeNorm(cross(vec3(0.0, 1.0, 0.0), safeNorm(vec3(toCam.x, 0.0, toCam.z))));
            vec3 camUp = safeNorm(cross(camRight, camFwd));
            float fog = smoothstep(10.5, 24.5, dist) * 0.46;

            vec2 bUv = clamp(vec2((tuftBase.x - BEND_X_MIN) / BEND_X_SPAN, (tuftBase.z - BEND_Z_MIN) / BEND_Z_SPAN), 0.0, 1.0);
            vec4 bSample = textureLod(uBendTex, bUv, 0.0);
            vec2 fieldBend = (bSample.rg * 2.0 - 1.0) * 1.45;
            float crush = bSample.b;

            if (uCursorRad.w > 0.01) {
                vec2 cd = tuftBase.xz - uCursorRad.xz;
                float cdLen = length(cd);
                float cp = 1.0 - smoothstep(0.0, uCursorRad.w, cdLen);
                if (cp > 0.01 && cdLen > 1e-4) {
                    fieldBend += (cd / cdLen) * (cp * cp * 1.15);
                    crush = max(crush, cp * 0.85);
                }
            }

            for (int i = 0; i < ${MAX_POINT_LIGHTS_GL}; i++) {
                if (i >= uLightCount) break;
                vec2 ld = tuftBase.xz - uLightPosRad[i].xz;
                float lLen = length(ld);
                float lp = 1.0 - smoothstep(0.10, 0.94, lLen);
                if (lp > 0.01 && lLen > 1e-4) {
                    fieldBend += (ld / lLen) * (lp * 1.25);
                    crush = max(crush, lp * 0.88);
                }
            }

            float cShadow = cloudShadow(tuftBase.xz, t);
            float sShadow = evalSunShadow(tuftBase + vec3(0.0, 0.08, 0.0), sunDir);
            float ao = evalContactAO(tuftBase.xz);
            float gustPhase = dot(tuftBase.xz, vec2(0.46, 0.32)) - t * 2.15;
            float gustWave = pow(max(sin(gustPhase) * 0.5 + 0.5, 1e-5), 2.0);

            if (kind < 0.5) {
                int bladeIdx = vid / 15;
                int lt = vid - bladeIdx * 15;
                int lv = lt == 0 ? 0 : (lt == 1 ? 1 : (lt == 2 ? 2 : (lt == 3 ? 1 : (lt == 4 ? 3 : (lt == 5 ? 2 : (lt == 6 ? 2 : (lt == 7 ? 3 : (lt == 8 ? 4 : (lt == 9 ? 3 : (lt == 10 ? 5 : (lt == 11 ? 4 : (lt == 12 ? 4 : (lt == 13 ? 5 : 6)))))))))))));
                vec2 rootOff = vec2(0.0);
                float yaw = 0.0, hMult = 1.05, baseHw = 0.036, phaseOff = 0.0;
                if (bladeIdx == 1) { rootOff = vec2(-0.048, -0.026); yaw = 2.08; hMult = 0.88; baseHw = 0.032; phaseOff = 2.1; }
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
                float bladeLen = 0.28 * sc * hMult;
                float flutter = sin(t * 2.5 + phase + baseP.x * 0.8) * 0.06 * uWind;
                vec2 windXZ = vec2((0.055 + gustWave * 0.28) * uWind + flutter, (0.030 + gustWave * 0.16) * uWind + flutter * 0.55);
                vec2 totalBend = lean * 0.55 + windXZ + fieldBend;
                float bendMag = length(totalBend);
                vec2 bendDir = bendMag > 1e-4 ? (totalBend / bendMag) : vec2(1.0, 0.0);

                float rootAng = clamp(crush * 0.78 + max(length(fieldBend) - 0.28, 0.0) * 0.44, 0.0, 1.18);
                float curveTheta = clamp(bendMag * 0.95 + crush * 0.55, 0.0, 1.48);
                float segAng = rootAng + curveTheta * (s * s);
                float midAng = rootAng + curveTheta * (s * s * 0.42);
                float horiz = bladeLen * s * sin(midAng);
                float vert = max(0.018, bladeLen * s * cos(midAng));
                float distW = mix(1.0, 1.24, smoothstep(5.0, 18.0, dist));
                vec3 sideDir = safeNorm(mix(vec3(cos(yaw), 0.0, sin(yaw)), camRight, 0.45));
                vec3 wp = baseP + sideDir * (sideSign * baseHw * wFac * sc * distW) + vec3(bendDir.x * horiz, vert, bendDir.y * horiz);

                vec3 bentN = safeNorm(mix(vec3(bendDir.x * sin(segAng), max(0.22, cos(segAng)), bendDir.y * sin(segAng)), vec3(0.0, 1.0, 0.0), 0.48));
                float sv = 0.72 + 0.42 * sin(phase * 3.0);
                vec3 bCol = mix(vec3(0.010, 0.044, 0.005), vec3(0.118, 0.278, 0.032) * sv, pow(max(s, 1e-5), 0.82));
                bCol += vec3(0.15, 0.24, 0.03) * (gustWave * s * 0.50);
                bCol += vec3(0.06, 0.11, 0.02) * (crush * (0.35 + 0.65 * s));
                float sLit = 0.40 + 0.60 * clamp(dot(bentN, sunDir), 0.0, 1.0);
                float backSun = pow(max(clamp(dot(-camFwd, sunDir), 0.0, 1.0), 1e-5), 3.0) * s * 0.24;
                vec3 pt = evalPointLightsShadowed(wp, bentN, 0.66);
                vColor = bCol * sLit * cShadow * sShadow * mix(ao, 1.0, s * 0.42)
                    + vec3(0.36, 0.54, 0.08) * backSun * cShadow * sShadow
                    + pt * (0.14 + 0.22 * s);
                vUv = vec2(0.0, s);
                vKindFog = vec2(0.0, fog);
                vPhaseBloom = vec2(phase, clamp((pt.r + pt.g + pt.b) * 0.030 * s, 0.0, 0.18));
                vPtGlow = pt;
                gl_Position = clipZoToGl(uVP * vec4(wp, 1.0));
                return;
            }

            if (vid >= 12) {
                gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
                vColor = vec3(0.0); vUv = vec2(0.0); vKindFog = vec2(-1.0, 1.0); vPhaseBloom = vec2(0.0); vPtGlow = vec3(0.0);
                return;
            }
            float sway = ((0.035 + gustWave * 0.22) + sin(t * 2.2 + basePhase) * 0.045) * uWind;
            vec2 totalBend = lean + vec2(sway, sway * 0.55) + fieldBend;
            float bMag = length(totalBend);
            vec2 bDir = bMag > 1e-4 ? (totalBend / bMag) : vec2(1.0, 0.0);
            float ang = clamp(bMag * 0.85 + crush * 1.05, 0.0, 1.38);
            float headLen = 0.30 * sc;
            vec3 headP = tuftBase + vec3(bDir.x * headLen * sin(ang), max(0.025, headLen * cos(ang)), bDir.y * headLen * sin(ang));
            vec3 pt = evalPointLightsShadowed(headP, vec3(0.0, 1.0, 0.0), 0.78);
            if (vid >= 6) {
                int svIdx = vid - 6;
                float cx = (svIdx == 0 || svIdx == 2 || svIdx == 5) ? -1.0 : 1.0;
                float cy = (svIdx == 2 || svIdx == 4 || svIdx == 5) ? 1.0 : 0.0;
                vec3 wp = mix(tuftBase, headP, cy) + camRight * (cx * 0.008 * sc);
                vColor = mix(vec3(0.018, 0.068, 0.010), vec3(0.075, 0.195, 0.025), cy) * cShadow * sShadow * ao + pt * 0.10;
                vUv = vec2(0.0, cy);
                vKindFog = vec2(3.0, fog);
                vPhaseBloom = vec2(basePhase, 0.0);
                vPtGlow = pt;
                gl_Position = clipZoToGl(uVP * vec4(wp, 1.0));
                return;
            }
            vec2 quv = vid == 0 ? vec2(-1.0, -1.0) : (vid == 1 ? vec2(1.0, -1.0) : (vid == 2 ? vec2(-1.0, 1.0) : (vid == 3 ? vec2(1.0, -1.0) : (vid == 4 ? vec2(1.0, 1.0) : vec2(-1.0, 1.0)))));
            float fR = 0.048 * sc * mix(1.0, 1.18, smoothstep(5.0, 18.0, dist));
            vec3 headUp = safeNorm(mix(camUp, vec3(0.0, 1.0, 0.0), 0.24));
            vec3 wp = headP + (camRight * quv.x + headUp * (quv.y * 0.86)) * fR;
            vec4 clip = uVP * vec4(wp, 1.0);
            clip.z -= 0.00025 * clip.w;
            gl_Position = clipZoToGl(clip);
            vColor = vec3(cShadow * sShadow);
            vUv = quv;
            vKindFog = vec2(kind, fog);
            vPhaseBloom = vec2(basePhase, clamp((pt.r + pt.g + pt.b) * 0.015, 0.0, 0.06));
            vPtGlow = pt;
        }`,
        `#version 300 es
        precision highp float;
        in vec3 vColor;
        in vec2 vUv;
        in vec2 vKindFog;
        in vec2 vPhaseBloom;
        in vec3 vPtGlow;
        uniform vec4 uFogCol;
        uniform float uDirectOutput;
        uniform float uExposure;
        out vec4 fragColor;
        ${GLSL_TONEMAP_FUNCS}
        void main() {
            float kind = vKindFog.x;
            if (kind < -0.5) discard;
            float fog = vKindFog.y;
            vec3 fogCol = vec3(0.15, 0.27, 0.46);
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
            float cShadow = vColor.x;
            vec3 pBase = kind > 1.5 ? vec3(0.90, 0.82, 0.58) : vec3(0.86, 0.89, 0.94);
            vec3 pCol = pBase * mix(0.82, 1.02, smoothstep(0.26, 0.80, r)) * cShadow + vPtGlow * 0.14;
            float discM = 1.0 - smoothstep(0.24, 0.34, r);
            vec3 discCol = vec3(0.88, 0.48, 0.02) * cShadow;
            vec3 col = mix(mix(pCol, discCol, discM), fogCol, fog * 0.42);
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
        uniform float uTime;
        out vec3 vWorldP;
        out vec3 vWorldN;
        out vec4 vVertCol;
        ${GLSL_COMMON}
        void main() {
            float cloudMorph = clamp(uEmissiveMetal.w, 0.0, 1.0);
            vec3 localP = aPosU.xyz;
            vec3 localN = aNormV.xyz;
            float matId = aColor.w;
            if (cloudMorph > 0.001) {
                if (matId > 0.5 && matId < 2.5) {
                    float hideSc = 1.0 - smoothstep(0.28, 0.55, cloudMorph);
                    localP = mix(vec3(0.0, 0.44, 0.0), localP, hideSc);
                } else {
                    float puff = fbm3(localP * 3.0 + vec3(uTime * 1.4, uTime * 0.7, 0.0));
                    localP += localN * ((puff - 0.30) * 0.46 * cloudMorph);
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
            gl_Position = clipZoToGl(uVP * wp);
        }`,
        `#version 300 es
        precision highp float;
        in vec3 vWorldP;
        in vec3 vWorldN;
        in vec4 vVertCol;
        uniform vec4 uCamPosTime;
        uniform vec4 uSunDirInt;
        uniform vec4 uAlbedoRough;
        uniform vec4 uEmissiveMetal;
        uniform vec4 uParams;
        uniform float uDirectOutput;
        uniform float uExposure;
        out vec4 fragColor;
        ${GLSL_COMMON}
        ${GLSL_POINT_LIGHTS}
        ${GLSL_TONEMAP_FUNCS}
        void main() {
            float cloudMorph = clamp(uEmissiveMetal.w, 0.0, 1.0);
            float matId = vVertCol.w;
            float vShade = vVertCol.x;
            vec3 n = safeNorm(vWorldN);
            vec3 v = safeNorm(uCamPosTime.xyz - vWorldP);
            if (dot(n, v) < 0.0) n = -n;
            vec3 l = safeNorm(uSunDirInt.xyz);
            float ndl = clamp(dot(n, l), 0.0, 1.0);
            float ndv = clamp(dot(n, v), 0.0, 1.0);
            float oneM = max(1.0 - ndv, 1e-5);

            vec3 linAlbedo = pow(max(uAlbedoRough.rgb, vec3(1e-5)), vec3(2.15));
            vec3 linEmissive = pow(max(uEmissiveMetal.rgb, vec3(1e-5)), vec3(2.0));

            if (matId > 0.5 && matId < 1.5) {
                float eRim = pow(oneM, 4.0) * 0.025;
                vec3 eCol = vec3(0.004, 0.005, 0.008) + linAlbedo * eRim;
                if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(eCol * uExposure)), 1.0);
                else fragColor = vec4(eCol, -1.0);
                return;
            }
            if (matId > 1.5 && matId < 2.5) {
                vec3 cCol = vec3(0.95, 0.97, 1.0);
                if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(cCol * uExposure)), 1.0);
                else fragColor = vec4(cCol, 0.08);
                return;
            }

            bool isAccent = matId > 2.5;
            vec3 tint = isAccent ? mix(linAlbedo, vec3(0.94, 0.96, 0.98), 0.42) : linAlbedo;
            float wrapDiff = 0.36 + 0.64 * ndl;
            float fresnel = pow(oneM, 2.2);
            float innerCore = pow(max(ndv, 1e-5), 1.35);
            float meadowBounce = clamp(-n.y, 0.0, 1.0) * 0.06;
            vec3 bodyCol = tint * (0.58 * wrapDiff * vShade + 0.34 * innerCore) + vec3(0.06, 0.16, 0.03) * meadowBounce;
            vec3 glowCol = linEmissive * (0.14 + fresnel * 1.15) + (isAccent ? tint * 0.18 : vec3(0.0));
            vec3 creatureCol = bodyCol + glowCol + evalPointLightsShadowed(vWorldP, n, 0.35) * tint * 0.04;
            float bw = clamp(0.18 + fresnel * 0.78 + (isAccent ? 0.14 : 0.0), 0.0, 1.0);

            if (cloudMorph > 0.001) {
                vec3 puffTop = vec3(1.15, 1.11, 1.04);
                vec3 puffBase = vec3(0.32, 0.42, 0.62);
                vec3 cloudCol = mix(puffBase, puffTop, smoothstep(-0.35, 0.85, dot(n, l) * 0.65 + n.y * 0.45));
                cloudCol += linAlbedo * (0.35 * (1.0 - cloudMorph * 0.55) + fresnel * 0.40);
                float cm = smoothstep(0.0, 1.0, cloudMorph);
                vec3 mixedCol = mix(creatureCol, cloudCol, cm);
                if (uDirectOutput > 0.5) fragColor = vec4(linearToSrgb(acesFilmic(mixedCol * uExposure)), 1.0);
                else fragColor = vec4(mixedCol, mix(bw, 0.24, cm));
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

    const postVs = `#version 300 es
        precision highp float;
        out vec2 vUv;
        void main() {
            vec2 p = gl_VertexID == 0 ? vec2(-1.0, -1.0) : (gl_VertexID == 1 ? vec2(3.0, -1.0) : vec2(-1.0, 3.0));
            vUv = p * 0.5 + 0.5;
            gl_Position = vec4(p, 0.0, 1.0);
        }`;

    const extractProg = compileGLProgram(gl, postVs, `#version 300 es
        precision highp float;
        in vec2 vUv;
        uniform sampler2D uSrc;
        out vec4 fragColor;
        void main() {
            vec4 s = texture(uSrc, vUv);
            fragColor = vec4(max(s.rgb, vec3(0.0)) * clamp(s.a, 0.0, 1.0), 1.0);
        }`, 'extract');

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
        uniform float uBloomStrength;
        uniform vec3 uBloomTint;
        uniform float uExposure;
        out vec4 fragColor;
        ${GLSL_TONEMAP_FUNCS}
        float linearizeDepth(float z, float zNear, float zFar) {
            return (zNear * zFar) / max(zFar - z * (zFar - zNear), 1e-4);
        }
        void main() {
            vec4 hdr = texture(uHdr, vUv);
            float eyeMask = clamp(-hdr.a, 0.0, 1.0);
            vec3 sceneCol = max(hdr.rgb, vec3(0.0));

            if (uHasDepth > 0.5) {
                float rawZ = texture(uDepth, vUv).r;
                float linZ = linearizeDepth(rawZ, max(uNearFar.x, 0.05), max(uNearFar.y, 20.0));
                float focusZ = clamp(length(uCamPos - vec3(0.0, 0.65, -0.15)), 3.2, 10.0);
                float fgCoC = smoothstep(focusZ - 0.35, focusZ - 3.1, linZ);
                float bgCoC = smoothstep(focusZ + 8.0, focusZ + 44.0, linZ) * 0.07;
                float coc = max(fgCoC, bgCoC) * (1.0 - eyeMask);
                if (coc > 0.02) {
                    float rad = coc * 2.2;
                    vec3 discAcc = sceneCol;
                    discAcc += max(texture(uHdr, vUv + vec2( 1.0,  0.0) * uTexel * rad).rgb, vec3(0.0));
                    discAcc += max(texture(uHdr, vUv + vec2(-1.0,  0.0) * uTexel * rad).rgb, vec3(0.0));
                    discAcc += max(texture(uHdr, vUv + vec2( 0.0,  1.0) * uTexel * rad).rgb, vec3(0.0));
                    discAcc += max(texture(uHdr, vUv + vec2( 0.0, -1.0) * uTexel * rad).rgb, vec3(0.0));
                    discAcc += max(texture(uHdr, vUv + vec2( 0.7,  0.7) * uTexel * rad).rgb, vec3(0.0));
                    discAcc += max(texture(uHdr, vUv + vec2(-0.7,  0.7) * uTexel * rad).rgb, vec3(0.0));
                    discAcc += max(texture(uHdr, vUv + vec2( 0.7, -0.7) * uTexel * rad).rgb, vec3(0.0));
                    discAcc += max(texture(uHdr, vUv + vec2(-0.7, -0.7) * uTexel * rad).rgb, vec3(0.0));
                    discAcc *= (1.0 / 9.0);
                    vec3 wideBlur = max(texture(uDof, vUv).rgb, vec3(0.0));
                    vec3 bokehCol = mix(discAcc, wideBlur, smoothstep(0.12, 0.72, coc));
                    sceneCol = mix(sceneCol, bokehCol, clamp(coc * 1.15, 0.0, 1.0));
                }
            }

            vec3 bloom = texture(uBloom, vUv).rgb;
            float bs = uBloomStrength * 0.65 * (1.0 - eyeMask * 0.96);
            vec3 col = sceneCol + bloom * uBloomTint * bs;
            col = acesFilmic(col * uExposure);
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

    const skyU = cacheLocs(skyProg, ['uInvVP', 'uCamPosTime', 'uSunDirInt', 'uSkyZenith', 'uSkyHorizon', 'uCloudPull', 'uDirectOutput', 'uExposure']);
    const hillsU = cacheLocs(hillsProg, ['uVP', 'uFogCol', 'uDirectOutput', 'uExposure']);
    const terrainU = cacheLocs(terrainProg, ['uVP', 'uCamPosTime', 'uSunDirInt', 'uGroundAmbExp', 'uFogCol', 'uDirectOutput', 'uLightCount', 'uLightPosRad', 'uLightColInt']);
    const grassU = cacheLocs(grassProg, ['uVP', 'uCamPosTime', 'uSunDirInt', 'uCursorRad', 'uWind', 'uBendTex', 'uFogCol', 'uDirectOutput', 'uExposure', 'uLightCount', 'uLightPosRad', 'uLightColInt']);
    const charU = cacheLocs(charProg, ['uVP', 'uModel', 'uTime', 'uCamPosTime', 'uSunDirInt', 'uAlbedoRough', 'uEmissiveMetal', 'uParams', 'uDirectOutput', 'uExposure', 'uLightCount', 'uLightPosRad', 'uLightColInt']);
    const haloU = cacheLocs(haloProg, ['uVP', 'uCamPosTime', 'uPosRad', 'uColInt']);
    const extractU = cacheLocs(extractProg, ['uSrc']);
    const blurU = cacheLocs(blurProg, ['uSrc', 'uStep']);
    const tonemapU = cacheLocs(tonemapProg, ['uHdr', 'uBloom', 'uDepth', 'uDof', 'uHasDepth', 'uNearFar', 'uTexel', 'uCamPos', 'uBloomStrength', 'uBloomTint', 'uExposure']);

    const bendGLTex = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, bendGLTex);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, BEND_GRID_DIM, BEND_GRID_DIM, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);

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
    let bloomA = null;
    let bloomB = null;
    let dofA = null;
    let dofB = null;
    let fboReady = false;
    let curW = 0;
    let curH = 0;
    let bw = 1;
    let bh = 1;
    let dw = 1;
    let dh = 1;
    let grassBufCap = 32768;
    let lost = false;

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
        freeTarget(hdrT);
        freeTarget(bloomA);
        freeTarget(bloomB);
        freeTarget(dofA);
        freeTarget(dofB);
        fboReady = false;
        if (useHdr) {
            bw = Math.max(1, Math.floor(nw * 0.25));
            bh = Math.max(1, Math.floor(nh * 0.25));
            dw = Math.max(1, Math.floor(nw * 0.5));
            dh = Math.max(1, Math.floor(nh * 0.5));
            hdrT = createTarget(nw, nh, true);
            bloomA = createTarget(bw, bh, false);
            bloomB = createTarget(bw, bh, false);
            dofA = createTarget(dw, dh, false);
            dofB = createTarget(dw, dh, false);
            fboReady = hdrT.ok && bloomA.ok && bloomB.ok && dofA.ok && dofB.ok;
            if (!fboReady) {
                freeTarget(hdrT);
                freeTarget(bloomA);
                freeTarget(bloomB);
                freeTarget(dofA);
                freeTarget(dofB);
                hdrT = bloomA = bloomB = dofA = dofB = null;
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
        const u = frame.uniforms;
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
                gl.uniform4fv(hillsU.uFogCol, fogCol);
                gl.uniform1f(hillsU.uDirectOutput, directOut);
                gl.uniform1f(hillsU.uExposure, exposure);
                gl.bindVertexArray(meshVao);
                gl.drawElements(gl.TRIANGLES, dc.indexCount, gl.UNSIGNED_INT, dc.firstIndex * 4);
            } else if (dc.pipelineKind === PIPE_TERRAIN) {
                gl.useProgram(terrainProg);
                gl.uniformMatrix4fv(terrainU.uVP, false, vp);
                gl.uniform4fv(terrainU.uCamPosTime, camPosTime);
                gl.uniform4fv(terrainU.uSunDirInt, sunDirInt);
                gl.uniform4fv(terrainU.uGroundAmbExp, groundAmbExp);
                gl.uniform4fv(terrainU.uFogCol, fogCol);
                gl.uniform1f(terrainU.uDirectOutput, directOut);
                uploadLights(terrainU, lc);
                gl.bindVertexArray(meshVao);
                gl.drawElements(gl.TRIANGLES, dc.indexCount, gl.UNSIGNED_INT, dc.firstIndex * 4);
            } else if (dc.pipelineKind === PIPE_GRASS_INSTANCED && dc.instanceCount > 0) {
                gl.useProgram(grassProg);
                gl.uniformMatrix4fv(grassU.uVP, false, vp);
                gl.uniform4fv(grassU.uCamPosTime, camPosTime);
                gl.uniform4fv(grassU.uSunDirInt, sunDirInt);
                gl.uniform4fv(grassU.uCursorRad, cursorRad);
                gl.uniform1f(grassU.uWind, wind);
                gl.activeTexture(gl.TEXTURE4);
                gl.bindTexture(gl.TEXTURE_2D, bendGLTex);
                gl.uniform1i(grassU.uBendTex, 4);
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
                gl.uniform4fv(charU.uAlbedoRough, frame.meshInstances.subarray(mOff + 16, mOff + 20));
                gl.uniform4fv(charU.uEmissiveMetal, frame.meshInstances.subarray(mOff + 20, mOff + 24));
                gl.uniform4fv(charU.uParams, frame.meshInstances.subarray(mOff + 24, mOff + 28));
                gl.uniform4fv(charU.uCamPosTime, camPosTime);
                gl.uniform4fv(charU.uSunDirInt, sunDirInt);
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
            gl.uniform4fv(skyU.uCloudPull, cloudPull);
            gl.uniform1f(skyU.uDirectOutput, directOut);
            gl.uniform1f(skyU.uExposure, exposure);
            gl.bindVertexArray(emptyVao);
            gl.drawArrays(gl.TRIANGLES, 0, 3);
            gl.depthMask(true);
            gl.depthFunc(gl.LEQUAL);
        }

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

        if (!fboReady) return;

        // Post-processing: quarter-res bloom + half-res DoF bokeh + ACES Filmic tonemap
        gl.disable(gl.DEPTH_TEST);
        gl.bindVertexArray(emptyVao);

        gl.bindFramebuffer(gl.FRAMEBUFFER, bloomA.fbo);
        gl.viewport(0, 0, bw, bh);
        gl.useProgram(extractProg);
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D, hdrT.tex);
        gl.uniform1i(extractU.uSrc, 0);
        gl.drawArrays(gl.TRIANGLES, 0, 3);

        const passes = [
            [bloomB.fbo, bloomA.tex, 1.15 / bw, 0],
            [bloomA.fbo, bloomB.tex, 0, 1.15 / bh],
            [bloomB.fbo, bloomA.tex, 2.35 / bw, 0],
            [bloomA.fbo, bloomB.tex, 0, 2.35 / bh],
        ];
        gl.useProgram(blurProg);
        gl.uniform1i(blurU.uSrc, 0);
        for (const [fbo, srcTex, sx, sy] of passes) {
            gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
            gl.bindTexture(gl.TEXTURE_2D, srcTex);
            gl.uniform2f(blurU.uStep, sx, sy);
            gl.drawArrays(gl.TRIANGLES, 0, 3);
        }

        // Smooth 4-pass half-res separable DoF bokeh blur (zero grid artifacts)
        gl.viewport(0, 0, dw, dh);
        const dofPasses = [
            [dofB.fbo, hdrT.tex, 1.0 / dw, 0],
            [dofA.fbo, dofB.tex, 0, 1.0 / dh],
            [dofB.fbo, dofA.tex, 1.8 / dw, 0],
            [dofA.fbo, dofB.tex, 0, 1.8 / dh],
        ];
        for (const [fbo, srcTex, sx, sy] of dofPasses) {
            gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
            gl.bindTexture(gl.TEXTURE_2D, srcTex);
            gl.uniform2f(blurU.uStep, sx, sy);
            gl.drawArrays(gl.TRIANGLES, 0, 3);
        }

        gl.bindFramebuffer(gl.FRAMEBUFFER, null);
        gl.viewport(0, 0, curW, curH);
        gl.useProgram(tonemapProg);
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D, hdrT.tex);
        gl.uniform1i(tonemapU.uHdr, 0);
        gl.activeTexture(gl.TEXTURE1);
        gl.bindTexture(gl.TEXTURE_2D, bloomA.tex);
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
        gl.uniform1f(tonemapU.uBloomStrength, skyHorizon[3]);
        gl.uniform3fv(tonemapU.uBloomTint, bloomTint);
        gl.uniform1f(tonemapU.uExposure, exposure);
        gl.drawArrays(gl.TRIANGLES, 0, 3);
    };

    const destroy = () => {
        freeTarget(hdrT);
        freeTarget(bloomA);
        freeTarget(bloomB);
        freeTarget(dofA);
        freeTarget(dofB);
        gl.deleteTexture(bendGLTex);
        gl.deleteBuffer(vb);
        gl.deleteBuffer(ib);
        gl.deleteBuffer(grassBuf);
        gl.deleteVertexArray(meshVao);
        gl.deleteVertexArray(grassVao);
        gl.deleteVertexArray(emptyVao);
        [skyProg, hillsProg, terrainProg, grassProg, charProg, haloProg, extractProg, blurProg, tonemapProg].forEach((p) => gl.deleteProgram(p));
    };

    const flush = () => gl.finish();

    return { backend: 'webgl2', label: 'WebGL2', resize, render, flush, destroy };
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

    const getCssSize = () => ({
        w: Math.max(1, Math.round(canvas.clientWidth || window.innerWidth)),
        h: Math.max(1, Math.round(canvas.clientHeight || window.innerHeight)),
    });

    const cssInit = getCssSize();
    wasm.create(cssInit.w, cssInit.h, 42n);
    const geometry = wasm.readGeometry();

    // Try WebGPU first, then fall back cleanly to WebGL2.
    let webgpuErr = '';
    try {
        renderer = await createWebGPURenderer(canvas, geometry, shaderUrl);
    } catch (err) {
        webgpuErr = err?.message || String(err);
        console.warn('WebGPU initialization failed, falling back to WebGL2:', webgpuErr);
        renderer = null;
    }

    if (!renderer) {
        try {
            renderer = createWebGL2Renderer(canvas, geometry);
        } catch (err) {
            const msg = `Graphics initialization failed: ${err.message}`;
            onError(msg);
            wasm.destroy();
            throw new Error(msg);
        }
    }

    if (!renderer) {
        const msg = webgpuErr
            ? `Neither WebGPU nor WebGL2 is available in this browser (WebGPU: ${webgpuErr}).`
            : 'Neither WebGPU nor WebGL2 is available in this browser.';
        onError(msg);
        wasm.destroy();
        throw new Error(msg);
    }

    const syncSize = () => {
        const dpr = Math.min(window.devicePixelRatio || 1, 2);
        const { w, h } = getCssSize();
        wasm.resize(w, h);
        renderer.resize(Math.round(w * dpr), Math.round(h * dpr));
    };

    const resizeObserver = typeof ResizeObserver === 'function' ? new ResizeObserver(syncSize) : null;
    if (resizeObserver) resizeObserver.observe(canvas);
    window.addEventListener('resize', syncSize);
    syncSize();

    // Latest frame snapshot for debug & hit testing
    let latestFrame = null;
    let fpsSmooth = 60;
    let lastTime = performance.now();
    let lastStatsEmit = 0;

    // Interaction: parallax, drag-to-orbit, pinch-zoom, wheel-zoom, tap-to-talk
    const activePointers = new Map();
    let dragStart = null;
    let lastPinchDist = null;
    let pointerMoved = false;
    let draggingCloud = false;

    const hitTestAvatar = (clientX, clientY) => {
        if (!latestFrame || !latestFrame.anchors.length) return -1;
        const rect = canvas.getBoundingClientRect();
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
            canvas.setPointerCapture(e.pointerId);
        } catch {
            // Synthetic or non-capturable pointer event
        }
        const rect = canvas.getBoundingClientRect();
        const nx = ((e.clientX - rect.left) / Math.max(rect.width, 1)) * 2 - 1;
        const ny = -(((e.clientY - rect.top) / Math.max(rect.height, 1)) * 2 - 1);
        activePointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (activePointers.size === 1) {
            dragStart = { x: e.clientX, y: e.clientY, lastX: e.clientX, lastY: e.clientY };
            pointerMoved = false;
            lastPinchDist = null;
            if (hitTestAvatar(e.clientX, e.clientY) < 0 && wasm.cloudDragBegin(nx, ny)) {
                draggingCloud = true;
                canvas.style.cursor = 'grabbing';
                onAvatarSpawn(wasm.avatarCount);
            } else {
                draggingCloud = false;
                wasm.setPointer(nx, ny, 1);
            }
        } else if (activePointers.size === 2) {
            if (draggingCloud) {
                draggingCloud = false;
                onAvatarSpawn(wasm.cloudDragEnd());
            }
            const pts = Array.from(activePointers.values());
            lastPinchDist = Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y);
            pointerMoved = true;
        }
    };

    const onPointerMove = (e) => {
        const rect = canvas.getBoundingClientRect();
        const nx = ((e.clientX - rect.left) / Math.max(rect.width, 1)) * 2 - 1;
        const ny = -(((e.clientY - rect.top) / Math.max(rect.height, 1)) * 2 - 1);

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
            canvas.style.cursor = hovered >= 0 ? 'pointer' : (ny > 0.14 ? 'grab' : 'default');
        }
    };

    const onPointerUp = (e) => {
        const wasSingle = activePointers.size === 1;
        activePointers.delete(e.pointerId);
        if (draggingCloud) {
            draggingCloud = false;
            canvas.style.cursor = 'grab';
            onAvatarSpawn(wasm.cloudDragEnd());
        } else if (wasSingle && !pointerMoved) {
            const hit = hitTestAvatar(e.clientX, e.clientY);
            if (hit >= 0) {
                wasm.triggerTalk(hit);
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

    canvas.addEventListener('pointerdown', onPointerDown);
    canvas.addEventListener('pointermove', onPointerMove);
    canvas.addEventListener('pointerup', onPointerUp);
    canvas.addEventListener('pointercancel', onPointerUp);
    canvas.addEventListener('pointerleave', onPointerLeave);
    canvas.addEventListener('wheel', onWheel, { passive: false });

    const setStep = (step) => {
        currentStep = ((step % 4) + 4) % 4;
        wasm.setOnboardingStep(currentStep);
        onStepChange(currentStep);
    };

    const triggerTalk = (idx) => {
        wasm.triggerTalk(idx);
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

    let currentSeed = 42n;
    let currentGrass = 30000;
    let currentFlowers = 4200;

    const setAvatar = (idx, archetype, paletteIdx) => {
        wasm.setAvatar(idx, archetype, paletteIdx);
        wasm.triggerTalk(idx);
    };

    const spawnFromCloud = () => {
        const count = wasm.spawnFromCloud();
        onAvatarSpawn(count);
        return count;
    };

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
        getCanvasSize: () => ({ css: getCssSize(), backing: { w: canvas.width, h: canvas.height } }),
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
        canvas.removeEventListener('pointerdown', onPointerDown);
        canvas.removeEventListener('pointermove', onPointerMove);
        canvas.removeEventListener('pointerup', onPointerUp);
        canvas.removeEventListener('pointercancel', onPointerUp);
        canvas.removeEventListener('pointerleave', onPointerLeave);
        canvas.removeEventListener('wheel', onWheel);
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
        get avatarCount() { return wasm.avatarCount; },
        setDensity,
        triggerTalk,
        orbit: debugHandle.orbit,
        destroy,
    };
}
