# Crimson3D

A custom, zero-allocation 3D engine core written in [Blood](https://github.com/anomalyco/blood) (`v0.0.28`) for **macOS/iOS (Swift + Metal)**, **Web (WebGPU / WebGL2 + 51 KB gzipped WASM)**, and **Linux (C11 host + pure-Blood headless software rasterizer)**.

Inspired by `@fffabs`'s Swift/Metal meadow onboarding engine and randomized glowing avatar system—built to test an honest engineering question: **if you write the 3D engine core in Blood instead of Swift, is it more efficient?**

<p align="center">
  <img src="docs/assets/web_demo.png" alt="Crimson3D live Blood + WebAssembly + WebGL2 meadow onboarding scene with glowing Blob, Sprout, and Droplet companions" width="100%">
</p>

| Randomized Avatars (Live WASM + WebGL2) | Pure-Blood CPU Rasterizer (Zero GPU) |
| :---: | :---: |
| ![Randomized glowing avatars in meadow](docs/assets/web_randomized.png) | ![Pure Blood software rasterizer meadow](docs/assets/meadow_hero.png) |

<p align="center">
  <img src="docs/assets/avatar_grid.png" alt="5x3 studio grid of 15 randomized glowing 3D avatars rendered by Blood's software rasterizer" width="88%">
</p>

---

## Short Answer: Is Blood + Metal More Efficient Than Swift + Metal?

**On the GPU: identical.** Both execute the exact same Metal Shading Language (MSL) shaders on Apple Silicon.

**On the CPU & across platforms: Blood gives you stronger guarantees and a tiny portable core—with real pre-alpha tradeoffs.**

- **Zero hidden runtime overhead:** Blood has no ARC retain/release traffic, no garbage collector, and no Swift runtime. Hot-path functions (`scene_step` + `compile_frame`) carry `@budget(max_heap_allocs: 0)` and fail the test suite if a single heap allocation sneaks in.
- **One ABI source of truth:** All 8 GPU/FFI structs derive `@repr(C) @derive(abi.C, abi.Metal, abi.Wgsl, Copy)`. Blood emits `generated/crimson_types.{h,metal,wgsl}` with `static_assert` size, alignment, and field-offset checks so C, Metal, Swift, and WGSL cannot silently drift.
- **Tiny portable footprint:** The exact same engine core compiles to a **1.26 MiB** static archive (`libcrimson.a`) for macOS/iOS, a **681 KiB** standalone Linux CLI (including software rasterizer + PNG encoder), and a **131.8 KiB raw / 51.0 KiB gzipped** zero-import WebAssembly module (`web/crimson.wasm`).
- **Pre-alpha caveats:** Blood is `v0.0.28` with no backward-compatibility promise before 1.0, known ownership-checker gaps, less mature Xcode debugging ergonomics, and a small copy across the `crimson_copy_*` FFI boundary into `MTLBuffer.contents()`. For a shipping Apple-only app that leans heavily on SwiftUI/RealityKit/ARKit, Swift + Metal is still the safer daily driver today.

See the full breakdown in [`benchmarks/swift_comparison_notes.md`](benchmarks/swift_comparison_notes.md).

---

## Measured Benchmarks (Linux x86-64, `--release`)

Measured on this repo with `blood run --release -- bench` (details in [`benchmarks/RESULTS.md`](benchmarks/RESULTS.md)):

| Scenario | Total Instances | Visible Grass | Wildflowers | Triangles | Draw Calls | Mean Step | Mean Compile | Mean Total | Max CPU FPS | % of 120 Hz |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **12k meadow** | 13,739 | 7,275 | 1,089 | 45,080 | 7 | 0.65 µs | 65.12 µs | **65.76 µs** | 15,206 | **0.79%** |
| **50k dense** | 55,847 | 29,602 | 3,521 | 146,109 | 7 | 1.35 µs | 266.75 µs | **268.11 µs** | 3,730 | **3.22%** |
| **100k stress** | 111,730 | 57,621 | 6,886 | 277,276 | 7 | 1.22 µs | 528.39 µs | **529.61 µs** | 1,888 | **6.36%** |

| Metric | Value |
| --- | ---: |
| `web/crimson.wasm` | **52,270 B (51.0 KiB) gzipped** / 134,981 B raw (0 imports, 31 exports) |
| `build/crimson-cli` | 697,376 B (681.0 KiB) standalone native binary |
| `build/libcrimson.a` | 1,324,574 B (1.26 MiB) static library |
| Warm `blood check` | 0.09 s (0.01 s on back-to-back cache hit) |
| `blood test --release` | 12 / 12 passed (incl. `@budget(max_heap_allocs: 0)` & `Gpu.Sim`) |

---

## Architecture

```
src/
├── abi_types.blood         # 8 @repr(C) GPU/FFI structs (@derive abi.C, abi.Metal, abi.Wgsl)
├── codegen.blood           # Emits generated/crimson_types.{h,metal,wgsl}
├── mesh.blood              # Unified VB/IB: terrain, hills, grass, daisies, 5 avatar archetypes
├── scene.blood             # Right-handed [0,1] frustum, spring camera, 8×8 meadow chunks
├── renderer.blood          # Zero-alloc FrameBuffers, compile_frame, linear-handle pkg/gpu encoder
├── software_raster.blood   # Pure-Blood HDR Z-buffer + 3-pass Gaussian bloom + ACES + PNG
├── ffi.blood               # std.hot opaque handles + 26 @export("crimson_*") slice-copy APIs
├── main.blood              # CLI: codegen | render | avatar-grid | bench
└── tests/                  # Math/frustum, @budget(0), Gpu.Sim, ABI layout, determinism

generated/                  # Blood-emitted crimson.h + crimson_types.{h,metal,wgsl}
apple/                      # SwiftPM package (macOS 15+ / iOS 17+), XCFramework script, MSL 3.x
web/                        # WebGPU + WebGL2 fallback demo loading crimson.wasm (51 KB gzip)
c-host/smoke_host.c         # Strict C11 (-Wall -Wextra -Werror) integration test over libcrimson.a
```

### Key Design Choices
- **Linear GPU handles (`pkg/gpu`):** `encode_gpu_frame` uses Blood's `linear` `Buffer`, `Texture`, `Shader`, `Pipeline`, `BindGroupBuilder`, `Encoder`, `RenderPass`, and `CommandBuffer` handles, tested under `provide { gpu.Gpu.Sim }` so leaked or misordered GPU resources are compile-time errors.
- **Zero dangling pointers across FFI:** Instead of returning pointers to temporary Blood buffers, hosts query `crimson_*_count(handle)` and pass their own memory (`MTLBuffer.contents()`, WASM scratch slice, or C array) into `crimson_copy_*`. Engine instances live inside thread-pinned `std.hot` opaque `u64` slots with zero mutable globals.
- **Right-handed `[0, 1]` clip space:** Native to both Metal and WebGPU (`math.Mat4.perspective_rh_zo`), with Gribb-Hartmann frustum extraction and `ScreenAnchor` projection driving floating SwiftUI/HTML speech bubbles directly from the engine.
- **5 procedural avatar archetypes:** `Blob`, `Sprout`, `Droplet`, `Star`, and `Cloud`, with material channels encoded in `Vertex3D.color.w` (`0.0` glowing body, `1.0` glossy dark obsidian pupil protected from bloom, `2.0` catchlight, `3.0` leaf accent).

---

## Quick Start

### Linux (Core Engine, Tests, C Host, Headless Renders, WASM)

Install [Blood v0.0.28](https://github.com/anomalyco/blood/releases/tag/v0.0.28) into `~/.local/blood` (and `lld` for `wasm-ld`), then:

```sh
make check       # Incremental type/ownership/linear check
make test        # Release test suite (incl. zero-alloc & Gpu.Sim)
make codegen     # Regenerate generated/crimson_types.{h,metal,wgsl}
make c-host      # Build build/libcrimson.a and run c-host/smoke_host.c
make wasm        # Build web/crimson.wasm (wasm32-unknown-unknown)
make render      # Render docs/assets/meadow_hero.png and avatar_grid.png
make bench       # Run 12k / 50k / 100k release CPU benchmarks
```

### Web Demo (WebGPU + Automatic WebGL2 Fallback)

Serve the repository root with any static HTTP server (needed for `application/wasm` streaming):

```sh
python3 -m http.server 8080 --directory web
# Open http://localhost:8080
```

Features: interactive orbit drag, scroll/pinch zoom, hover parallax, tap-a-companion to talk, onboarding step switcher (`0..3`), `Randomize` button, dynamic speech bubbles anchored to Blood's `ScreenAnchor` projection, and a collapsible real-time telemetry HUD.

### macOS 15+ & iOS 17+ (Swift + Metal)

On Apple Silicon with Xcode 16+ and Blood `v0.0.28` installed:

```sh
./apple/scripts/build_xcframework.sh   # Pass --macos-only for fast local dev
cd apple && swift run MeadowDemo
```

> **Verification note:** `apple/` headers, `CrimsonShaders.metal` ABI prefix parity, C11 `_Static_assert`s, and shell syntax are verified on Linux; full `xcodebuild -create-xcframework`, `xcrun metal -fmetal-math-mode=safe`, and `swift build` run in [`.github/workflows/apple.yml`](.github/workflows/apple.yml) on `macos-15`.

---

## License

MIT — © 2026 Mitchell Bernstein. See [`LICENSE`](LICENSE).
