# Hemoglobin-3D

Zero-allocation 3D engine core written in [Blood](https://github.com/anomalyco/blood) (`v0.0.28`) for **macOS/iOS (Swift + Metal)**, **Web (WebGPU / WebGL2 + 56.3 KiB gzipped WASM)**, and **Linux (C11 host + pure-Blood headless software rasterizer)**.

Showcases an interactive mountain-meadow onboarding scene with **3D raymarched volumetric cumulus clouds**, **smooth 4-pass depth-of-field bokeh**, **wind-wave grass & Perlin-clustered wildflowers**, **velvety glowing companions**, live **`Bring Out a Friend` cloud spawning with autonomous roaming**, and a 5×3 studio avatar picker.

## Run the Mac Desktop App (Apple Silicon, macOS 14+)

```sh
git clone https://github.com/mitchellbernstein/hemoglobin-3d.git && cd hemoglobin-3d
./scripts/run-mac-demo.sh
```

`scripts/run-mac-demo.sh` installs Blood `v0.0.28` if missing (SHA-256 verified), builds `HemoglobinCore.xcframework` (`--macos-only`), and opens the native SwiftUI + Metal 3.x `MeadowDemo` window.

<p align="center">
  <img src="docs/assets/web_demo.png" alt="Hemoglobin-3D live Blood + WebAssembly + WebGL2 meadow onboarding scene with volumetric cumulus clouds, depth-of-field bokeh, and glowing roaming companions" width="100%">
</p>

| Avatar Selection Modal (Live WASM + WebGL2) | Pure-Blood CPU Rasterizer (Zero GPU) |
| :---: | :---: |
| ![Dark studio 5x3 avatar picker modal over blurred meadow](docs/assets/web_randomized.png) | ![Pure Blood software rasterizer meadow](docs/assets/meadow_hero.png) |

<p align="center">
  <img src="docs/assets/avatar_grid.png" alt="5x3 studio grid of 15 randomized glowing 3D avatars rendered by Blood's software rasterizer" width="88%">
</p>

---

## Is Blood + Metal More Efficient Than Swift + Metal?

**On the GPU: identical.** Both execute the exact same Metal Shading Language (MSL) shaders on Apple Silicon.

**On the CPU & across platforms: Blood gives stronger guarantees and a tiny portable core — with real pre-alpha tradeoffs.**

- **Zero hidden runtime overhead:** No ARC retain/release traffic, no GC, and no Swift runtime inside the core. Hot paths carry `@budget(max_heap_allocs: 0)` and fail tests if a heap allocation appears (including cloud spawning and roaming).
- **One ABI source of truth:** All 8 GPU/FFI structs derive `@repr(C) @derive(abi.C, abi.Metal, abi.Wgsl, Copy)`. Blood emits `generated/hemo_types.{h,metal,wgsl}` with `static_assert` size, alignment, and offset checks.
- **Tiny portable core:** Same engine builds to `libhemoglobin.a` (~1.32 MiB) and `web/hemoglobin.wasm` (**147,716 B raw / 57,654 B (56.3 KiB) gzipped**, 0 imports, 35 exports).
- **Pre-alpha caveats:** Blood is `v0.0.28` (pre-1.0, changing APIs, smaller Xcode debugging surface, small slice-copy across `hemo_copy_*`). For Apple-only production apps leaning on RealityKit/ARKit, Swift + Metal remains the safer default today.

See [`benchmarks/swift_comparison_notes.md`](benchmarks/swift_comparison_notes.md) for full engineering tradeoffs.

---

## Measured Benchmarks (Linux x86-64, `--release`)

Measured with `blood run --release -- bench` (details in [`benchmarks/RESULTS.md`](benchmarks/RESULTS.md)):

| Scenario | Total Instances | Visible Grass | Wildflowers | Triangles | Draw Calls | Mean Step | Mean Compile | Mean Total | Max CPU FPS | % of 120 Hz |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **12k meadow** | 13,760 | 7,106 | 1,064 | 45,943 | 8 | 0.82 µs | 13.56 µs | **14.38 µs** | 69,550 | **0.17%** |
| **50k dense** | 55,936 | 29,678 | 3,534 | 148,239 | 8 | 1.28 µs | 66.28 µs | **67.56 µs** | 14,802 | **0.81%** |
| **100k stress** | 111,936 | 56,232 | 6,732 | 272,673 | 8 | 1.13 µs | 181.61 µs | **182.74 µs** | 5,472 | **2.19%** |

---

## Architecture

```
src/
├── abi_types.blood         # 8 @repr(C) GPU/FFI structs (@derive abi.C, abi.Metal, abi.Wgsl)
├── codegen.blood           # Emits generated/hemo_types.{h,metal,wgsl}
├── mesh.blood              # Unified VB/IB: terrain, hills, grass, daisies, 5 archetypes
├── scene.blood             # Right-handed [0,1] frustum, spring camera, roaming, cloud spawn
├── renderer.blood          # Zero-alloc FrameBuffers, compile_frame, linear-handle pkg/gpu
├── software_raster.blood   # Pure-Blood HDR Z-buffer + 3-pass Gaussian bloom + ACES + PNG
├── ffi.blood               # std.hot opaque handles + @export("hemo_*") slice-copy APIs
├── main.blood              # CLI: codegen | render | avatar-grid | bench
└── tests/                  # Math/frustum, @budget(0), Gpu.Sim, ABI layout, determinism

generated/                  # Blood-emitted hemo.h + hemo_types.{h,metal,wgsl}
apple/                      # SwiftPM package (macOS 14+ / iOS 17+), XCFramework script, MSL 3.x
scripts/run-mac-demo.sh     # One-command macOS launcher
web/                        # WebGPU + WebGL2 demo loading hemoglobin.wasm (56.3 KiB gzip)
c-host/smoke_host.c         # Strict C11 (-Wall -Wextra -Werror) smoke host over libhemoglobin.a
```

---

## Quick Start (Linux & Web)

### Linux Core, Tests, C Host, WASM

```sh
make check       # Incremental type/ownership/linear check
make test        # Release test suite (incl. zero-alloc & Gpu.Sim)
make codegen     # Regenerate generated/hemo_types.{h,metal,wgsl}
make c-host      # Build build/libhemoglobin.a and run c-host/smoke_host.c
make wasm        # Build web/hemoglobin.wasm (wasm32-unknown-unknown)
make render      # Render docs/assets/meadow_hero.png and avatar_grid.png
make bench       # Run 12k / 50k / 100k release CPU benchmarks
```

### Web Demo (WebGPU + Automatic WebGL2 Fallback)

```sh
python3 -m http.server 8080 --directory web
# Open http://localhost:8080
```

Includes onboarding headline & 4-step conversation flow with `Replay`, live `Bring Out a Friend` cloud spawning & autonomous roaming (`22k grass + 3.6k wildflowers` default), drag orbit, scroll/pinch zoom, tap-a-companion to talk, dark studio 5×3 `Pick Avatar` modal (`Bear`, `Sprout`, `Droplet`, `Bunny`, `Puff`) with `Shuffle`, `Randomize`, and collapsible telemetry with `12k` / `22k` / `45k` live density toggle.

> **Verification note:** Core Blood engine, tests, C11 smoke host, headless renders, and WebGL2 + WASM runtime run on Linux; macOS `xcrun metal`, `build_xcframework.sh --macos-only`, and `swift build -c release` are verified in [`.github/workflows/apple.yml`](.github/workflows/apple.yml) on `macos-latest`.

## License

**MIT + NO CLAUDE License (MITNC-1.0)** (`LicenseRef-MITNC-1.0`, source-available) — © 2026 Mitchell Bernstein. See [`LICENSE`](LICENSE).
