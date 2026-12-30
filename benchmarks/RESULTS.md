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
| **12k meadow** (default) | 13,739 | 7,275 | 1,089 | 45,080 | 7 | **0.65 µs** | **65.12 µs** | **65.76 µs** | 228.96 µs | 15,206 | **0.79%** |
| **50k dense** | 55,847 | 29,602 | 3,521 | 146,109 | 7 | **1.35 µs** | **266.75 µs** | **268.11 µs** | 547.92 µs | 3,730 | **3.22%** |
| **100k stress** | 111,730 | 57,621 | 6,886 | 277,276 | 7 | **1.22 µs** | **528.39 µs** | **529.61 µs** | 618.18 µs | 1,888 | **6.36%** |

*Why does `compile` dominate `step`?* Almost all of `mean_compile` is copying visible `GrassInstance` structs (`32 bytes` each) from the `8×8` spatial chunks into the flat GPU instance staging buffer (~57.6k + 6.9k visible = ~2.06 MB copied per frame in the 100k stress test). A persistent GPU-resident buffer with indirect culling or compute shader compaction would drop CPU frame prep time even lower.

## Artifact Sizes & Compiler Loop

| Artifact | Raw Size | Compressed (gzip) | Notes |
| --- | ---: | ---: | --- |
| `web/hemoglobin.wasm` | 136,403 B (133.2 KiB) | **52,601 B (51.4 KiB)** | `wasm32-unknown-unknown --emit cdylib`, **0 imports**, 33 exports |
| `build/hemoglobin-cli` | 697,376 B (681.0 KiB) | — | Baseline standalone native binary (engine + software rasterizer + PNG encoder + CLI) |
| `build/libhemoglobin.a` | 1,324,574 B (1.26 MiB) | — | Baseline C-callable static archive (`--emit staticlib`) for Swift/Metal & C hosts |
| Warm `blood check` | **0.09 s** | — | Incremental check (consecutive warm run: 0.01 s) |

## Verification Summary

- `blood test --release`: **12 / 12 passed** (`@budget(max_heap_allocs: 0)` zero-alloc hot loops, `Gpu.Sim` linear-handle leak check, ABI size/align checks, determinism, property tests, PNG encode).
- `c-host/smoke_host.c` (`clang -std=c11 -O2 -Wall -Wextra -Werror`): **passed**, 120 frames + `hemo_create_ex`/`hemo_set_avatar`, finite vertices/uniforms/anchors, `trap=0`.
- Node.js `web/hemoglobin.wasm` test: verified after rename (0 imports, 33 exports, 60 frames, zero NaNs).
- ABI parity check: exact byte match for `hemo.h` and `hemo_types.h` in `apple/Sources/CHemoglobin/include/`, verbatim prefix match for `hemo_types.metal` in `HemoglobinShaders.metal` and `hemo_types.wgsl` in `web/shaders.wgsl`.
- macOS Metal build (`xcodebuild -create-xcframework`, `xcrun metal -fmetal-math-mode=safe`, `swift build -c release`): verified via `.github/workflows/apple.yml` on `macos-15`.
