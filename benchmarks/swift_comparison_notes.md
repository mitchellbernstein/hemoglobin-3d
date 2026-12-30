# Blood + Metal vs. Swift + Metal — Engineering Comparison Notes

**Question:** *Is a custom 3D engine core in Blood + Metal more efficient than writing the same engine in Swift + Metal?*

**Short answer:** **On the GPU, no difference.** Both drive the exact same Metal Shading Language (MSL) pipelines on Apple Silicon. **On the CPU, footprint, ABI safety, and cross-platform reach, Blood has real architectural advantages**—primarily zero reference counting, compiler-enforced zero-allocation frame budgets, single-source-of-truth ABI codegen, and a 51.4 KiB gzipped WebAssembly build with zero imports. **For Apple-only production apps today, Swift + Metal still wins on tooling maturity, framework ergonomics, and stability** while Blood remains pre-alpha.

All measured CPU frame timings, percentiles, and head-to-head numbers belong in `benchmarks/RESULTS.md` (not duplicated here).

---

## 1. GPU Shader Execution: Parity

On Apple Silicon, fragment throughput, vertex shading, tile memory bandwidth, TBDR visibility sorting, and Metal indirect/instanced draw execution happen entirely in the GPU driver and shader cores. Once buffers and `MTLRenderCommandEncoder` calls reach Metal:

- Both engines execute identical MSL shaders (for Hemoglobin-3D, compiled with `xcrun metal -fmetal-math-mode=safe`).
- Neither language makes ALU instructions, texture fetches, or rasterization faster on the GPU.
- Any real frame-time win therefore has to come from **CPU frame preparation** (simulation, culling, draw-command sorting, uniform packing), **GPU buffer upload discipline**, **binary/memory footprint**, or **reduced cross-layer bug surface**.

---

## 2. CPU Frame Prep: ARC vs. Value Ownership

| Aspect | Swift + Metal | Blood + Metal (Hemoglobin-3D) |
|---|---|---|
| Memory management | Automatic Reference Counting (ARC); value types avoid RC until boxed in existentials, classes, or escaping closures. CoW buffers (`Array`, `ContiguousArray`) add uniqueness checks on mutation unless carefully managed with `UnsafeMutableBufferPointer` or `Span`/`~Copyable`. | Ownership-checked value semantics with zero GC and zero ARC retain/release traffic. No hidden class boxing or implicit shared mutation (`Box<T>` owns a single value). |
| Allocation discipline on hot paths | Convention + Instruments profiling (Allocations trace). You *can* write zero-alloc Swift, but nothing in the compiler stops a helper call or existential from allocating. | Compiler- and runtime-enforced budgets via `@budget(max_heap_allocs: 0)`. Hemoglobin-3D gates 60 consecutive `scene_step` + `compile_frame` ticks and avatar randomization/step switches under zero-alloc budgets in `src/tests/zero_alloc_tests.blood`. |
| Layout & SIMD | `SIMD4<Float>` works cleanly and maps well to Metal types, though Swift arrays of structs remain AoS unless manually split into parallel arrays (SoA). | Native `simd<f32, 4>` types (`Vertex3D`, `MeshInstance`, `GrassInstance`, `PointLight`, `FrameUniforms`) and built-in `@derive(std.SoA)` support that splits fields into separate `Vec` columns. (Note: Hemoglobin-3D currently stores flat typed `Vec` buffers and SIMD-packed GPU structs; widening hot simulation arrays to `@derive(std.SoA)` is an incremental option rather than already active everywhere.) |
| Arithmetic safety | Checked overflow by default; `&+`/`&-`/`&*` for wrapping. | Checked overflow by default with `@overflow(wrap)` per function when wrapping math is desired. Release builds keep overflow checks enabled, so fair cross-language comparisons should match overflow-check settings (see `benchmarks/RESULTS.md`). |
| FFI boundary cost | Direct in-process calls to `Metal.framework` and `QuartzCore` with zero copy layer; `MTLBuffer.contents()` is written directly in place. | C11 handle boundary (`std.hot` opaque `u64` boxes). Hemoglobin-3D avoids returning pointers to Blood-owned scratch memory by having hosts pass destination buffers into `hemo_copy_*`. That keeps ownership sound across C/Swift/WASM, **at the cost of an extra linear copy per frame** unless the host later maps `MTLBuffer.contents()` directly into those `hemo_copy_*` calls (which still runs the pack loop in `src/ffi.blood`, unpacking SIMD lanes element-by-element). |

**Measured CPU timings:** See `benchmarks/RESULTS.md` for `12k meadow`, `50k dense`, and `100k stress` release numbers (`mean_step`, `mean_compile`, `mean_total`, `p99`) and any direct Swift/C comparisons recorded on identical hardware.

---

## 3. Memory & Binary Footprint

- **No Swift runtime overhead in the core:** A Blood `staticlib` does not pull in Swift's runtime, metadata reflection tables, Objective-C bridging thunks, or Foundation. (An Apple app shell that still embeds SwiftUI + MetalKit naturally pays Swift's app-level runtime cost regardless.)
- **Tiny portable core:** Compiled to `wasm32-unknown-unknown --emit cdylib` (`web/hemoglobin.wasm`), Hemoglobin-3D's complete scene, frustum culler, avatar generator, spring-damped camera rig, and ABI frame compiler weighs **136,403 bytes raw / 52,601 bytes gzipped (51.4 KiB)** with **zero host imports** (`imports: []`).
- **Pre-allocated staging buffers:** `frame_buffers_new` allocates `FrameBuffers` once per instance; `compile_frame` clears and refills in place, keeping per-frame heap churn at zero.

---

## 4. Single-Source-of-Truth ABI Codegen

In a typical Swift + Metal codebase, shared structs live in a bridging `.h` header (C-compatible structs imported into both Swift and MSL), or developers manually mirror Swift structs alongside Metal structs and hope padding/alignment never drift.

In Hemoglobin-3D, `src/abi_types.blood` declares each GPU struct once with `@repr(C)` and `@derive(abi.C, abi.Metal, abi.Wgsl, Copy)`, and `src/codegen.blood` emits all three targets automatically:

- `generated/hemo_types.h` (C11 with `_Static_assert` checks on `sizeof`, `_Alignof`, and `offsetof`)
- `generated/hemo_types.metal` (MSL with `static_assert` checks on `sizeof`, `alignof`, and `__builtin_offsetof`)
- `generated/hemo_types.wgsl` (WGSL with annotated offsets, sizes, and 16-byte alignment comments)

CI diffs fresh codegen output against `generated/` on every push and PR, making silent struct-layout drift across Blood, C, Swift, Metal, and WebGPU/WGSL structurally impossible.

---

## 5. Cross-Platform Reach from One Core

A Swift + Metal engine is effectively tied to Apple platforms for production graphics (Swift on Linux/WASM exists, but Metal does not, and Swift WASM binaries carry substantially heavier runtime overhead).

Hemoglobin-3D compiles the same Blood core without `#ifdef` forks into:

1. **Apple Metal (macOS / iOS / iOS Simulator):** `staticlib` linked behind a thin Swift/Metal shell.
2. **WebGPU & WebGL2 (Browser):** `wasm32-unknown-unknown` cdylib (`web/hemoglobin.wasm`, 51.4 KiB gzipped, zero imports).
3. **Linux headless / C11 hosts:** `libhemoglobin.a` + `smoke_host.c` and pure-Blood CLI software rendering (`render`, `avatar-grid`, `bench`).

If you only ever ship on macOS/iOS, cross-platform reach is a minor bonus. If you need identical deterministic simulation across web onboarding previews, headless CI snapshot tests, and native iOS/macOS Metal, a single portable core eliminates duplicate engine code.

---

## 6. Honest Blood Pre-Alpha Caveats

Blood (`0.0.28` in this repository) is **early pre-alpha** and carries real costs that a senior engineering team should weigh honestly:

- **Pre-1.0 churn and no stability guarantees:** Language syntax, stdlib signatures, and compiler behavior change between minor releases without backward compatibility guarantees. Every upgrade requires running `blood rewrite` / checking `UPGRADE.md` and `api-diff.txt`.
- **Xcode / Apple debugger ergonomics:** You do not get native Swift-level LLDB variable inspection, Xcode Playgrounds, SwiftUI Previews, or seamless source-stepping inside Metal GPU frame captures across the Blood staticlib boundary.
- **FFI copy & scalar-unpacking boundary:** Currently `src/ffi.blood` copies `FrameUniforms`, `MeshInstance`, `GrassInstance`, `PointLight`, `DrawCommand`, and `ScreenAnchor` lane-by-lane (`f4_x/y/z/w`) into host buffers, and `hemo_copy_anchors` converts `u32` IDs/colors to `f32` (requiring the companion `hemo_copy_anchor_colors` call for exact RGBA bits). Eliminating extra copies requires careful zero-copy buffer design (e.g., writing directly into mapped `MTLBuffer.contents()` or passing contiguous `@repr(C)` slices via `memcpy`).
- **Ownership checker & compiler ergonomics:** Pre-alpha ownership rules and gaps require occasional workarounds (no `dyn`, no associated types, no implicit sharing, no `/* */` comments, explicit integer casts, `@budget` placed on private wrappers rather than hot leaves because budgets inhibit inlining, and occasional false rejections around borrows/views that require restructuring).
- **Platform integration friction:** Apple APIs (`SwiftUI`, `MetalKit`, `ARKit`, `RealityKit`, `CoreMotion`, `Haptics`, Accessibility) are still authored in Swift anyway, so a Blood core always introduces a two-language boundary and an XCFramework build step.

---

## 7. Practical Verdict

- **Choose Swift + Metal** when targeting Apple platforms exclusively, when tight `SwiftUI`/`ARKit`/`RealityKit` integration matters more than a tiny portable core, or when you need mature tooling, LLDB polish, and production compiler stability today.
- **Choose Blood + Metal** when you want one deterministic, zero-allocation-verified simulation/culling core shared across Metal, WebGPU/WebGL2 (via a ~51 KiB gzipped WASM module), and headless Linux CI—and you accept pre-alpha compiler churn and a thin C/Swift ABI boundary.
- **For actual CPU numbers on this repo:** consult `benchmarks/RESULTS.md` before drawing any absolute performance conclusion. Do not cite architectural advantages as measured speedups without paired, same-machine, overflow-matched benchmark runs.
