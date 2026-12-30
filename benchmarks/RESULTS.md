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
| **12k meadow** | 13,760 | 7,106 | 1,064 | 45,943 | 8 | **0.82 µs** | **13.56 µs** | **14.38 µs** | 34.02 µs | 69,550 | **0.17%** |
| **50k dense** | 55,936 | 29,678 | 3,534 | 148,239 | 8 | **1.28 µs** | **66.28 µs** | **67.56 µs** | 133.47 µs | 14,802 | **0.81%** |
| **100k stress** | 111,936 | 56,232 | 6,732 | 272,673 | 8 | **1.13 µs** | **181.61 µs** | **182.74 µs** | 329.13 µs | 5,472 | **2.19%** |

*Default interactive meadow scene:* `22,000` grass blades + `3,600` Perlin-clustered wildflowers (`4` starting companions, expandable up to `12` via zero-alloc `hemo_spawn_from_cloud`).

*Why does `compile` dominate `step`?* Almost all of `mean_compile` is copying visible `GrassInstance` structs (`32 bytes` each) from the `8×8` spatial chunks into the flat GPU instance staging buffer (~56.2k + 6.7k visible = ~2.01 MB copied per frame in the 100k stress test). A persistent GPU-resident buffer with indirect culling or compute shader compaction would drop CPU frame prep time even lower.

## Artifact Sizes & Compiler Loop

| Artifact | Raw Size | Compressed (gzip) | Notes |
| --- | ---: | ---: | --- |
| `web/hemoglobin.wasm` | 147,716 B (144.3 KiB) | **57,654 B (56.3 KiB)** | `wasm32-unknown-unknown --emit cdylib`, **0 imports**, 35 exports |
| `build/libhemoglobin.a` | 1,386,878 B (1.32 MiB) | — | C-callable static archive (`--emit staticlib`) for Swift/Metal & C hosts |
| Warm `blood check` | **0.09 s** | — | Incremental check (consecutive warm run: 0.01 s) |

## Verification Summary

- `blood test --release`: **13 / 13 passed** (includes `@budget(max_heap_allocs: 0)` zero-alloc hot loops for cloud spawning + 60 roaming frames, `Gpu.Sim` linear-handle leak check, ABI size/align checks, determinism, property tests, PNG encode).
- `c-host/smoke_host.c` (`clang -std=c11 -O2 -Wall -Wextra -Werror`): **passed** (`vertices=6531 indices=33819 grass_vis=12348 wildflowers=2016 draws=8 tris=74677 lights=4 ex_grass=2240 trap=0`).
- Node.js `web/hemoglobin.wasm` test: verified (`147,716` B raw, 0 imports, 35 exports, 4 starting companions, cloud spawn -> 5 -> 6, 60 frames, zero NaNs).
- ABI parity check: exact byte match for `hemo.h` and `hemo_types.h` in `apple/Sources/CHemoglobin/include/`, verbatim prefix match for `hemo_types.metal` in `HemoglobinShaders.metal` and `hemo_types.wgsl` in `web/shaders.wgsl`.
- macOS Metal build (`xcodebuild -create-xcframework`, `xcrun metal -fmetal-math-mode=safe`, `swift build -c release`): configured in `.github/workflows/apple.yml` on `macos-latest` (`macOS 14+`).
