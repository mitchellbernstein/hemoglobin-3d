# Hemoglobin-3D

Zero-allocation 3D engine core written in [Blood](https://github.com/anomalyco/blood) (`v0.0.28`) for **macOS/iOS (Swift + Metal)**, **Web (WebGPU / WebGL2 + 51.4 KiB gzipped WASM)**, and **Linux (C11 host + pure-Blood headless software rasterizer)**.

Inspired by `@fffabs`'s Swift/Metal desktop meadow onboarding flow (*"They talk to each other, too"*) and randomized glowing avatar picker.

## Run the Mac Desktop App (Apple Silicon, macOS 15+)

```sh
git clone https://github.com/mitchellbernstein/hemoglobin-3d.git && cd hemoglobin-3d
./scripts/run-mac-demo.sh
```

`scripts/run-mac-demo.sh` installs Blood `v0.0.28` if missing (SHA-256 verified), builds `HemoglobinCore.xcframework` (`--macos-only`), and opens the native SwiftUI + Metal 3.x `MeadowDemo` window.

<p align="center">
  <img src="docs/assets/web_demo.png" alt="Hemoglobin-3D live Blood + WebAssembly + WebGL2 meadow onboarding scene with glowing companions" width="100%">
</p>

| Avatar Selection / Randomized (Live WASM + WebGL2) | Pure-Blood CPU Rasterizer (Zero GPU) |
| :---: | :---: |
| ![Randomized glowing avatars in meadow](docs/assets/web_randomized.png) | ![Pure Blood software rasterizer meadow](docs/assets/meadow_hero.png) |

<p align="center">
  <img src="docs/assets/avatar_grid.png" alt="5x3 studio grid of 15 randomized glowing 3D avatars rendered by Blood's software rasterizer" width="88%">
</p>

---

## Is Blood + Metal More Efficient Than Swift + Metal?

**On the GPU: identical.** Both execute the exact same Metal Shading Language (MSL) shaders on Apple Silicon.

**On the CPU & across platforms: Blood gives stronger guarantees and a tiny portable core — with real pre-alpha tradeoffs.**

- **Zero hidden runtime overhead:** No ARC retain/release traffic, no GC, and no Swift runtime inside the core. Hot paths carry `@budget(max_heap_allocs: 0)` and fail tests if a heap allocation appears.
- **One ABI source of truth:** All 8 GPU/FFI structs derive `@repr(C) @derive(abi.C, abi.Metal, abi.Wgsl, Copy)`. Blood emits `generated/hemo_types.{h,metal,wgsl}` with `static_assert` size, alignment, and offset checks.
- **Tiny portable core:** Same engine builds to `libhemoglobin.a` (~1.26 MiB), a standalone Linux CLI (~681 KiB), and `web/hemoglobin.wasm` (**136,403 B raw / 52,601 B (51.4 KiB) gzipped**, 0 imports, 33 exports).
- **Pre-alpha caveats:** Blood is `v0.0.28` (pre-1.0, changing APIs, smaller Xcode debugging surface, small slice-copy across `hemo_copy_*`). For Apple-only production apps leaning on RealityKit/ARKit, Swift + Metal remains the safer default today.

See [`benchmarks/swift_comparison_notes.md`](benchmarks/swift_comparison_notes.md) for full engineering tradeoffs.

---

## Measured Benchmarks (Linux x86-64, `--release`)

Measured with `blood run --release -- bench` (details in [`benchmarks/RESULTS.md`](benchmarks/RESULTS.md)):

| Scenario | Total Instances | Visible Grass | Wildflowers | Triangles | Draw Calls | Mean Step | Mean Compile | Mean Total | Max CPU FPS | % of 120 Hz |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **12k meadow** | 13,739 | 7,275 | 1,089 | 45,080 | 7 | 0.65 µs | 65.12 µs | **65.76 µs** | 15,206 | **0.79%** |
| **50k dense** | 55,847 | 29,602 | 3,521 | 146,109 | 7 | 1.35 µs | 266.75 µs | **268.11 µs** | 3,730 | **3.22%** |
| **100k stress** | 111,730 | 57,621 | 6,886 | 277,276 | 7 | 1.22 µs | 528.39 µs | **529.61 µs** | 1,888 | **6.36%** |

---

## Architecture

```
src/
├── abi_types.blood         # 8 @repr(C) GPU/FFI structs (@derive abi.C, abi.Metal, abi.Wgsl)
├── codegen.blood           # Emits generated/hemo_types.{h,metal,wgsl}
├── mesh.blood              # Unified VB/IB: terrain, hills, grass, daisies, 5 avatar archetypes
├── scene.blood             # Right-handed [0,1] frustum, spring camera, 8×8 meadow chunks
├── renderer.blood          # Zero-alloc FrameBuffers, compile_frame, linear-handle pkg/gpu encoder
├── software_raster.blood   # Pure-Blood HDR Z-buffer + 3-pass Gaussian bloom + ACES + PNG
├── ffi.blood               # std.hot opaque handles + @export("hemo_*") slice-copy APIs
├── main.blood              # CLI: codegen | render | avatar-grid | bench
└── tests/                  # Math/frustum, @budget(0), Gpu.Sim, ABI layout, determinism

generated/                  # Blood-emitted hemo.h + hemo_types.{h,metal,wgsl}
apple/                      # SwiftPM package (macOS 15+ / iOS 17+), XCFramework script, MSL 3.x
scripts/run-mac-demo.sh     # One-command macOS launcher
web/                        # WebGPU + WebGL2 demo loading hemoglobin.wasm (51.4 KiB gzip)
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

Includes `@fffabs` conversation header + `Replay`, drag orbit, scroll/pinch zoom, tap-a-companion to talk, dark studio 5×3 `Pick Avatar` modal with `Shuffle`, `Randomize`, and collapsible telemetry with `12k` / `30k` / `60k` live density toggle.

> **Verification note:** Core Blood engine, tests, C11 smoke host, headless renders, and WebGL2 + WASM runtime run on Linux; macOS `xcrun metal`, `build_xcframework.sh --macos-only`, and `swift build -c release` are verified in [`.github/workflows/apple.yml`](.github/workflows/apple.yml) on `macos-15`.

## License

MIT — © 2026 Mitchell Bernstein. See [`LICENSE`](LICENSE).
