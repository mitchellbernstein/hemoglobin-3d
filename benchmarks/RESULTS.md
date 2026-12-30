# Hemoglobin-3D Measured Benchmark Results

All numbers below were measured on the Linux build host using the same engine core logic and geometry. No numbers are extrapolated or mocked.

## Environment

- **Compiler:** `blood 0.0.28 (#de7e0ab5, store vintage #b6a0044a)`
- **C / Linker:** Ubuntu `clang 18.1.3`, `lld 18.1.3` (`wasm-ld`)
- **Host:** Linux `x86_64`, 4 vCPUs, 15 GiB RAM (headless DevBox VM, release build `--release`)
- **Benchmark harness:** `blood run --release -- bench` (10 warmup frames, 1280×720 viewport, onboarding step switches every 60 frames to exercise spatial-chunk frustum culling dynamically, zero heap allocations per frame enforced separately via `@budget(max_heap_allocs: 0)` in `src/tests/zero_alloc_tests.blood`)

## CPU Frame Prep (Simulation + Frustum Culling + Batching)

| Scenario | Total Meadow Instances | Visible Grass | Visible Wildflowers | Triangles | Draw Calls | Mean Step | Mean Compile | Mean Total | p99 Total | Max CPU FPS | % of 120 Hz (8.33 ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **12k meadow** | 13,760 | 7,106 | 1,064 | 136,783 | 7 | **13.64 µs** | **11.39 µs** | **25.02 µs** | 49.92 µs | 39,961 | **0.30%** |
| **50k dense** | 55,936 | 28,116 | 3,348 | 483,909 | 7 | **14.79 µs** | **62.56 µs** | **77.35 µs** | 137.80 µs | 12,929 | **0.93%** |
| **100k stress** | 111,936 | 56,232 | 6,732 | 953,025 | 7 | **14.99 µs** | **181.15 µs** | **196.14 µs** | 264.33 µs | 5,098 | **2.35%** |

*Default interactive meadow scene:* `30,000` 3-blade curved grass tufts (`90,000` blades) + `4,200` Perlin-clustered wildflowers (`4` starting companions, expandable up to `12` via zero-alloc `hemo_spawn_from_cloud` or cloud dragging `hemo_cloud_drag_begin/move/end`), persistent `64×64` spring-damper grass bend field, and 2-substep soft-body pass-through physics.

*Why did `mean_step` increase from ~1 µs to ~14 µs?* Every frame now integrates the 4,096-cell persistent spring-damper bend field, cursor meadow raycasting + velocity stamping, and 2-substep soft-body creature collision/squish/pass-through physics in zero-alloc Blood — adding only ~13 µs per frame (`< 0.16%` of a 120 Hz budget). Dropping the flat polygonal `PIPE_DISTANT_HILLS` draw also reduced draw calls from `8` to `7` while replacing distant silhouettes with continuous 3D ridged mountains raymarched in `sky_fs`.

## Artifact Sizes & Compiler Loop

| Artifact | Raw Size | Compressed (gzip) | Notes |
| --- | ---: | ---: | --- |
| `web/hemoglobin.wasm` | 172,854 B (168.8 KiB) | **66,554 B (65.0 KiB)** | `wasm32-unknown-unknown --emit cdylib`, **0 imports**, 40 exports |
| `build/libhemoglobin.a` | 1,503,774 B (1.43 MiB) | — | C-callable static archive (`--emit staticlib`) for Swift/Metal & C hosts |
| Warm `blood check` | **0.09 s** | — | Incremental check (consecutive warm run: 0.01 s) |

## Verification Summary

- `blood test --release`: **16 / 16 passed** (includes `@budget(max_heap_allocs: 0)` zero-alloc hot loops for cursor brushing, soft-body overlap, cloud dragging + 30 frames, bend field decay, anisotropic squish deformation, `Gpu.Sim` linear-handle leak check, ABI size/align checks for `288 B` `FrameUniforms`, determinism, property tests, PNG encode).
- `c-host/smoke_host.c` (`clang -std=c11 -O2 -Wall -Wextra -Werror`): **passed** (`vertices=9475 indices=51135 grass_vis=16380 wildflowers=2275 draws=7 tris=292527 lights=4 ex_grass=2240 trap=0`).
- Headless software render test: **passed** (`320×180`, `grass_vis=7106`, `flower_vis=1064`, `71,139 B`).
- Node.js / Browser `web/hemoglobin.wasm` test: verified (`172,854` B raw, 0 imports, 40 exports, 4 starting companions, cloud drag hit & spawn -> 7, zero console/page errors, WebGL2 SwiftShader capture OK).
- ABI parity check: exact byte match for `hemo.h` and `hemo_types.h` in `apple/Sources/CHemoglobin/include/`, verbatim prefix match for `hemo_types.metal` (163 lines) in `HemoglobinShaders.metal` and `hemo_types.wgsl` in `web/shaders.wgsl`.
- macOS Metal build (`xcodebuild -create-xcframework`, `xcrun metal -fmetal-math-mode=safe`, `swift build -c release`): configured in `.github/workflows/apple.yml` on `macos-latest` (`macOS 14+`).
