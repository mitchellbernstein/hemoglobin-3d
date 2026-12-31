# Hemoglobin-3D

Zero-allocation 3D engine core written in [Blood](https://github.com/anomalyco/blood) (`v0.0.28`) for **macOS/iOS (Swift + Metal)**, **Web (WebGPU / WebGL2 + 74.3 KiB gzipped WASM)**, and **Linux (C11 host + pure-Blood headless software rasterizer)**.

Showcases an interactive highland-valley onboarding scene with **real `2048×2048` directional sun shadow mapping (PCF/Vogel + alpha-tested dappled canopy shadows + 5-step valley horizon shadows)**, **botanical leaf-card broadleaf oaks (112 crossed serrated cards + 4 limbs) and conifer-frond spruces (96 drooping cards across 7 tiers + branch spokes)**, **daylight 4-octave multi-scattering cumulus clouds over crisp cerulean sky with 4-knot beaded wool elastic drag morphing**, **Halton(2,3) TAA + Karis 5-tap + 3-mip Dual-Kawase bloom + 32-tap hexagonal bokeh + 12-tap crepuscular sun shafts + AgX Punchy tonemapping**, **dynamic rolling wind gusts + 2-second grass trail memory + cursor/speaker gaze turning + soft-body ear flop + staggered blinks + subsurface ear translucency**, and a **zero-asset procedural DSP meadow soundscape** (WebAudio & Apple `AVAudioEngine`).

## Run the Mac Desktop App (Apple Silicon, macOS 14+)

```sh
git clone https://github.com/mitchellbernstein/hemoglobin-3d.git && cd hemoglobin-3d
./scripts/run-mac-demo.sh
```

`scripts/run-mac-demo.sh` installs Blood `v0.0.28` if missing (SHA-256 verified), builds `HemoglobinCore.xcframework` (`--macos-only`), and opens the native SwiftUI + Metal 3.x `MeadowDemo` window.

<p align="center">
  <img src="docs/assets/web_demo.png" alt="Hemoglobin-3D v8 live Blood + WebAssembly + WebGPU highland valley scene with 2048px PCF dappled canopy shadows, botanical leaf-card oaks and spruces, daylight cumulus clouds, AgX Punchy optical stack, and glowing roaming companions" width="100%">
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

- **Zero hidden runtime overhead:** No ARC retain/release traffic, no GC, and no Swift runtime inside the core. Hot paths carry `@budget(max_heap_allocs: 0)` and fail tests if a heap allocation appears (including cloud dragging, elastic recoil, cursor grass brushing, 2-substep bounce physics across up to 48 companions, and roaming).
- **One ABI source of truth:** All 8 GPU/FFI structs derive `@repr(C) @derive(abi.C, abi.Metal, abi.Wgsl, Copy)`. Blood emits `generated/hemo_types.{h,metal,wgsl}` with `static_assert` size, alignment, and offset checks (`FrameUniforms` = `288 B`).
- **Tiny portable core:** Same engine builds to `libhemoglobin.a` (~1.4 MiB) and `web/hemoglobin.wasm` (**205,357 B raw / 76,118 B (74.3 KiB) gzipped**, 0 imports, 40 exports).
- **Pre-alpha caveats:** Blood is `v0.0.28` (pre-1.0, changing APIs, smaller Xcode debugging surface, small slice-copy across `hemo_copy_*`). For Apple-only production apps leaning on RealityKit/ARKit, Swift + Metal remains the safer default today.

See [`benchmarks/swift_comparison_notes.md`](benchmarks/swift_comparison_notes.md) for full engineering tradeoffs.

---

## Measured Benchmarks (Linux x86-64, `--release`)

Measured with `blood run --release -- bench` (details in [`benchmarks/RESULTS.md`](benchmarks/RESULTS.md)):

| Scenario | Total Instances | Visible Grass | Wildflowers | Triangles | Draw Calls | Mean Step | Mean Compile | Mean Total | p99 Total | Max CPU FPS | % of 120 Hz |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **12k meadow** | 13,728 | 8,500 | 1,224 | 205,047 | 8 | 15.10 µs | 13.89 µs | **28.99 µs** | 53.47 µs | 34,489 | **0.35%** |
| **50k dense** | 55,872 | 31,720 | 3,782 | 589,159 | 8 | 16.76 µs | 79.90 µs | **96.66 µs** | 151.02 µs | 10,345 | **1.16%** |
| **100k stress** | 111,936 | 62,460 | 7,500 | 1,102,311 | 8 | 16.55 µs | 226.57 µs | **243.12 µs** | 319.66 µs | 4,113 | **2.92%** |

---

## Architecture

```
src/
├── abi_types.blood         # 8 @repr(C) GPU/FFI structs (@derive abi.C, abi.Metal, abi.Wgsl)
├── codegen.blood           # Emits generated/hemo_types.{h,metal,wgsl}
├── mesh.blood              # Unified VB/IB: highland valley, 40 leaf-card oaks & spruces, grass, daisies, 5 archetypes
├── scene.blood             # 64x64 2s bend field, wind gusts, gaze/blinks, elastic cloud drag, 48-avatar physics
├── renderer.blood          # Zero-alloc FrameBuffers, 16-light cap, compile_frame, linear-handle pkg/gpu
├── software_raster.blood   # Pure-Blood HDR Z-buffer + 3-pass Gaussian bloom + ACES + PNG
├── ffi.blood               # std.hot opaque handles + @export("hemo_*") slice-copy APIs
├── main.blood              # CLI: codegen | render | avatar-grid | bench
└── tests/                  # Math/frustum, @budget(0), bend decay, squish physics, Gpu.Sim, ABI

generated/                  # Blood-emitted hemo.h + hemo_types.{h,metal,wgsl}
apple/                      # SwiftPM package (macOS 14+ / iOS 17+), AVAudioEngine DSP, Metal 3.1 AgX/TAA/shadows
scripts/run-mac-demo.sh     # One-command macOS launcher
web/                        # WebGPU + WebGL2 demo loading hemoglobin.wasm (74.3 KiB gzip) + WebAudio DSP
c-host/smoke_host.c         # Strict C11 (-Wall -Wextra -Werror) smoke host over libhemoglobin.a
```

---

## Quick Start (Linux & Web)

### Linux Core, Tests, C Host, WASM

```sh
make check       # Incremental type/ownership/linear check
make test        # Release test suite (16/16 incl. zero-alloc & Gpu.Sim)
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

Includes onboarding headline & 4-step conversation flow with `Replay`, live `Bring Out a Friend` cloud spawning & seamless beaded-wool elastic cloud-drag morphing (`30k wild 3-blade grass tufts + 4.2k wildflowers` default, up to `48` companions with `16` dynamic glow lights), speaker toggle for the zero-asset procedural soundscape, cursor grass brushing with 2-second spring-damper trails, 2-substep non-penetrating bounce physics, cursor/speaker gaze turning, staggered eye blinks, drag orbit, scroll/pinch zoom, tap-a-companion to talk, dark studio 5×3 `Pick Avatar` modal (`Bear`, `Sprout`, `Droplet`, `Bunny`, `Puff`) with `Shuffle`, `Randomize`, and collapsible telemetry with `12k` / `30k` / `45k` live density toggle.

> **Verification note:** Core Blood engine, tests, C11 smoke host, headless renders, WebGL2 + WASM runtime, and offscreen WebGPU (`shaders.wgsl`) run on Linux; macOS `xcrun metal`, `build_xcframework.sh --macos-only`, and `swift build -c release` are verified in [`.github/workflows/apple.yml`](.github/workflows/apple.yml) on `macos-latest`.

## License

**MIT + NO CLAUDE License (MITNC-1.0)** (`LicenseRef-MITNC-1.0`, source-available) — © 2026 Mitchell Bernstein. See [`LICENSE`](LICENSE).
