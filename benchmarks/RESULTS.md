# Crimson3D Measured Benchmark Results

All numbers below were measured directly on the build host after the `sin(PI)` pole fix in `src/mesh.blood`. No numbers are extrapolated or mocked.

## Environment

- **Compiler:** `blood 0.0.28 (#de7e0ab5, store vintage #b6a0044a)`
- **C / Linker:** Ubuntu `clang 18.1.3`, `lld 18.1.3` (`wasm-ld`)
- **Host:** Linux `x86_64`, 4 vCPUs, 15 GiB RAM (headless DevBox VM, release build `--release`)
- **Benchmark harness:** `blood run --release -- bench` (10 warmup frames, 1280×720 viewport, onboarding step switches every 60 frames to exercise spatial-chunk frustum culling dynamically, zero heap allocations per frame enforced separately via `@budget(max_heap_allocs: 0)` in `src/tests/zero_alloc_tests.blood`)

## CPU Frame Prep (Simulation + Frustum Culling + Batching)

| Scenario | Total Meadow Instances | Visible Grass | Visible Wildflowers | Triangles | Draw Calls | Mean Step | Mean Compile | Mean Total | p99 Total | Max CPU FPS | % of 120 Hz (8.33 ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **12k meadow** (default) | 13,739 | 7,275 | 1,089 | 45,080 | 7 | **0.65 µs** | **65.12 µs** | **65.76 µs** | 228.96 µs | 15,206 | **0.79%** |
| **50k dense** | 55,847 | 29,602 | 3,521 | 146,109 | 7 | **1.35 µs** | **266.75 µs** | **268.11 µs** | 547.92 µs | 3,730 | **3.22%** |
| **100k stress** | 111,730 | 57,621 | 6,886 | 277,276 | 7 | **1.22 µs** | **528.39 µs** | **529.61 µs** | 618.18 µs | 1,888 | **6.36%** |

*Why does `compile` dominate `step`?* Almost all of `mean_compile` is copying visible `GrassInstance` structs (`32 bytes` each) from the `8×8` spatial chunks into the flat GPU instance staging buffer (~57.6k + 6.9k visible = ~2.06 MB copied per frame in the 100k stress test). A persistent GPU-resident buffer with indirect culling or compute shader compaction would drop CPU frame prep time even lower.

## Artifact Sizes & Compiler Loop

| Artifact | Raw Size | Compressed (gzip) | Notes |
| --- | ---: | ---: | --- |
| `web/crimson.wasm` | 134,981 B (131.8 KiB) | **52,270 B (51.0 KiB)** | `wasm32-unknown-unknown --emit cdylib`, **0 imports**, 31 exports |
| `build/crimson-cli` | 697,376 B (681.0 KiB) | — | Standalone native executable (engine + software rasterizer + PNG encoder + CLI) |
| `build/libcrimson.a` | 1,324,574 B (1.26 MiB) | — | C-callable static archive (`--emit staticlib`) for Swift/Metal & C hosts |
| Warm `blood check` | **0.09 s** | — | Incremental check (earlier consecutive warm run: 0.01 s) |

## Verification Summary

- `blood test --release`: **12 / 12 passed** (`@budget(max_heap_allocs: 0)` zero-alloc hot loops, `Gpu.Sim` linear-handle leak check, ABI size/align checks, determinism, property tests, PNG encode).
- `c-host/smoke_host.c` (`clang -std=c11 -O2 -Wall -Wextra -Werror`): **passed**, 120 frames, all 26 `crimson_*` exports, finite vertices/uniforms/anchors, `trap=0`.
- Node.js `web/crimson.wasm` integration test: **passed**, 0 imports, 60 frames, `vc=6072`, `ic=31635`, `gc=7931`, `dc=7`, `ac=3`, zero NaNs.
- Headless Chrome (SwiftShader WebGL2 fallback): **0 page errors, 0 console errors**, live Blood WASM step time `0.00–0.20 ms` (GPU FPS limited only by CPU-emulated SwiftShader in the VM).
- ABI parity check: exact byte match for `crimson.h` and `crimson_types.h` in `apple/Sources/CCrimson/include/`, verbatim prefix match for `crimson_types.metal` in `CrimsonShaders.metal` and `crimson_types.wgsl` in `web/shaders.wgsl`.
- **Not yet run on this Linux VM:** native macOS `swift build`, `xcodebuild -create-xcframework`, `xcrun metal`, and hardware WebGPU adapter rendering (covered by `.github/workflows/apple.yml` on `macos-15` and ready to run locally on Apple Silicon).
