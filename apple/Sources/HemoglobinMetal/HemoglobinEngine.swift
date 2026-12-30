import Foundation
import CHemoglobin

/// Per-frame telemetry snapshot decoded from Blood's `EngineStats` (48 bytes / 12 x `UInt32`).
public struct EngineTelemetry: Sendable, Equatable {
    public var frameIndex: UInt32 = 0
    public var totalEntities: UInt32 = 0
    public var visibleEntities: UInt32 = 0
    public var culledEntities: UInt32 = 0
    public var grassTotal: UInt32 = 0
    public var grassVisible: UInt32 = 0
    public var flowerVisible: UInt32 = 0
    public var drawCalls: UInt32 = 0
    public var triangleCount: UInt32 = 0
    public var lightCount: UInt32 = 0
    public var engineStepTimeNs: UInt32 = 0
    public var encodeTimeNs: UInt32 = 0
    /// Host wall-clock timing around `hemo_step` in microseconds.
    public var stepTimeMicros: Double = 0
    /// Smoothed presentation frame rate reported by the Metal renderer.
    public var fps: Double = 0

    public init() {}

    @inline(__always)
    public mutating func load(from raw: UnsafePointer<UInt32>, count: Int) {
        guard count >= HemoglobinEngine.statsU32Count else { return }
        frameIndex = raw[0]
        totalEntities = raw[1]
        visibleEntities = raw[2]
        culledEntities = raw[3]
        grassTotal = raw[4]
        grassVisible = raw[5]
        flowerVisible = raw[6]
        drawCalls = raw[7]
        triangleCount = raw[8]
        lightCount = raw[9]
        engineStepTimeNs = raw[10]
        encodeTimeNs = raw[11]
    }
}

/// Projected 2D character head anchor for SwiftUI speech bubbles.
/// Color bits come directly from `hemo_copy_anchor_colors` (exact packed RGBA8).
public struct ProjectedAnchor: Identifiable, Sendable, Equatable {
    public let id: UInt32
    public let visible: Bool
    /// Normalized viewport X in `[0, 1]` (left = 0, right = 1).
    public let normalizedX: Double
    /// Normalized viewport Y in `[0, 1]` (top = 0, bottom = 1).
    public let normalizedY: Double
    public let screenX: Float
    public let screenY: Float
    public let ndcDepth: Float
    public let talkingWeight: Float
    /// Exact packed RGBA8 bits `(R << 24) | (G << 16) | (B << 8) | A`.
    public let colorRGBA: UInt32
    public let archetype: UInt32

    public var red: Double { Double((colorRGBA >> 24) & 0xFF) / 255.0 }
    public var green: Double { Double((colorRGBA >> 16) & 0xFF) / 255.0 }
    public var blue: Double { Double((colorRGBA >> 8) & 0xFF) / 255.0 }
    public var alpha: Double { Double(colorRGBA & 0xFF) / 255.0 }
}

/// Pipeline tags matching `HEMO_PIPE_*` in `generated/hemo_types.h`.
public enum HemoglobinPipelineKind: UInt32, Sendable {
    case sky = 0
    case terrain = 1
    case grassInstanced = 2
    case characterOpaque = 3
    case characterGlow = 4
    case distantHills = 5
}

/// Errors raised when initializing the Blood core engine.
public enum HemoglobinEngineError: Error, LocalizedError {
    case createFailed(trapCode: Int32, message: String?)

    public var errorDescription: String? {
        switch self {
        case .createFailed(let code, let message):
            if let message, !message.isEmpty {
                return "hemo_create failed (trap \(code)): \(message)"
            }
            return "hemo_create failed (trap \(code))"
        }
    }
}

/// Main-thread-bound safe Swift wrapper around the Blood `hemo_*` C11 ABI.
///
/// Ownership contract:
/// - `hemo_create` allocates a thread-pinned `std.hot` opaque handle, so all calls
///   from creation through destruction run on `@MainActor`.
/// - Zero-copy `copy*` methods write straight into caller-provided raw pointers
///   (typically triple-buffered `MTLBuffer.contents()`) with zero per-frame heap allocations.
@MainActor
public final class HemoglobinEngine {
    public static let vertexFloatStride = 12       // 48 bytes / 4
    public static let meshInstanceFloatStride = 28 // 112 bytes / 4
    public static let grassInstanceFloatStride = 8 // 32 bytes / 4
    public static let pointLightFloatStride = 8    // 32 bytes / 4
    public static let frameUniformFloatCount = 72  // 288 bytes / 4
    public static let bendGridCells = 4096         // 64 x 64 RGBA8 texels
    public static let drawCommandU32Stride = 8     // 32 bytes / 4
    public static let anchorFloatStride = 8        // 32 bytes / 4
    public static let statsU32Count = 12           // 48 bytes / 4

    nonisolated(unsafe) private var handle: UInt64
    private(set) public var viewportWidth: UInt32
    private(set) public var viewportHeight: UInt32
    private(set) public var lastHostStepMicros: Double = 0
    nonisolated(unsafe) private var didEnterThread: Bool = false

    public init(width: UInt32, height: UInt32, seed: UInt64 = 0xC213_504E_2026) throws {
        let safeW = max(width, 1)
        let safeH = max(height, 1)
        self.viewportWidth = safeW
        self.viewportHeight = safeH

        let enterStatus = blood_thread_enter()
        self.didEnterThread = (enterStatus == 0)

        let created = hemo_create(safeW, safeH, seed)
        if created == 0 {
            let code = blood_last_trap_code()
            let msgPtr = blood_last_trap_msg()
            let msg = msgPtr.map { String(cString: $0) }
            if didEnterThread {
                blood_thread_leave()
                didEnterThread = false
            }
            throw HemoglobinEngineError.createFailed(trapCode: code, message: msg)
        }
        self.handle = created
    }

    public func shutdown() {
        if handle != 0 {
            hemo_destroy(handle)
            handle = 0
        }
        if didEnterThread {
            blood_thread_leave()
            didEnterThread = false
        }
    }

    deinit {
        if handle != 0 && Thread.isMainThread {
            hemo_destroy(handle)
            handle = 0
        }
        if didEnterThread && Thread.isMainThread {
            blood_thread_leave()
            didEnterThread = false
        }
    }

    // MARK: - Error / Trap Checking

    @inline(__always)
    public static func lastTrapCode() -> Int32 {
        blood_last_trap_code()
    }

    public static func lastTrapMessage() -> String? {
        blood_last_trap_msg().map { String(cString: $0) }
    }

    // MARK: - Simulation Controls

    public func resize(width: UInt32, height: UInt32) {
        let safeW = max(width, 1)
        let safeH = max(height, 1)
        guard safeW != viewportWidth || safeH != viewportHeight else { return }
        viewportWidth = safeW
        viewportHeight = safeH
        hemo_resize(handle, safeW, safeH)
    }

    public func step(dt: Float) {
        let t0 = DispatchTime.now().uptimeNanoseconds
        hemo_step(handle, dt)
        let t1 = DispatchTime.now().uptimeNanoseconds
        lastHostStepMicros = Double(t1 &- t0) / 1_000.0
    }

    public func setPointer(normalizedX nx: Float, normalizedY ny: Float, isDown: Bool = false) {
        hemo_set_pointer(handle, nx, ny, isDown ? 1 : 0)
    }

    public func orbitCamera(dx: Float, dy: Float, zoom: Float) {
        hemo_orbit_camera(handle, dx, dy, zoom)
    }

    public func setOnboardingStep(_ step: UInt32) {
        hemo_set_onboarding_step(handle, step)
    }

    public func triggerTalk(characterIndex: UInt32) {
        hemo_trigger_talk(handle, characterIndex)
    }

    public func randomizeAvatars(seed: UInt64) {
        hemo_randomize_avatars(handle, seed)
    }

    public func setAvatar(index: UInt32, archetype: UInt32, paletteIndex: UInt32) {
        hemo_set_avatar(handle, index, archetype, paletteIndex)
    }

    @discardableResult
    public func spawnFromCloud() -> UInt32 {
        hemo_spawn_from_cloud(handle)
    }

    public func cloudDragBegin(normalizedX nx: Float, normalizedY ny: Float) -> Bool {
        hemo_cloud_drag_begin(handle, nx, ny) != 0
    }

    public func cloudDragMove(normalizedX nx: Float, normalizedY ny: Float) {
        hemo_cloud_drag_move(handle, nx, ny)
    }

    @discardableResult
    public func cloudDragEnd() -> UInt32 {
        hemo_cloud_drag_end(handle)
    }

    @inline(__always) public var bendGridDim: Int { Int(hemo_bend_grid_dim()) }

    /// Recreate the Blood engine instance with new grass & wildflower counts (for live density toggles).
    public func recreate(grassCount: UInt32, flowerCount: UInt32, seed: UInt64 = 0xC213_504E_2026) throws {
        let created = hemo_create_ex(viewportWidth, viewportHeight, seed, grassCount, flowerCount)
        if created == 0 {
            let code = blood_last_trap_code()
            let msgPtr = blood_last_trap_msg()
            throw HemoglobinEngineError.createFailed(trapCode: code, message: msgPtr.map { String(cString: $0) })
        }
        if handle != 0 {
            hemo_destroy(handle)
        }
        handle = created
    }

    // MARK: - Element Counts

    @inline(__always) public var vertexCount: Int { Int(hemo_vertex_count(handle)) }
    @inline(__always) public var indexCount: Int { Int(hemo_index_count(handle)) }
    @inline(__always) public var meshInstanceCount: Int { Int(hemo_mesh_instance_count(handle)) }
    @inline(__always) public var grassInstanceCount: Int { Int(hemo_grass_instance_count(handle)) }
    @inline(__always) public var pointLightCount: Int { Int(hemo_point_light_count(handle)) }
    @inline(__always) public var drawCommandCount: Int { Int(hemo_draw_command_count(handle)) }
    @inline(__always) public var anchorCount: Int { Int(hemo_anchor_count(handle)) }
    @inline(__always) public var avatarCount: Int { Int(hemo_avatar_count(handle)) }

    // MARK: - Zero-Copy Buffer Fills (Write Directly Into MTLBuffer.contents())

    @discardableResult
    @inline(__always)
    public func copyBendField(into destination: UnsafeMutablePointer<UInt32>, u32Capacity: Int = bendGridCells) -> Int {
        Int(hemo_copy_bend_field(handle, destination, u32Capacity))
    }

    @discardableResult
    @inline(__always)
    public func copyVertices(into destination: UnsafeMutablePointer<Float>, floatCapacity: Int) -> Int {
        Int(hemo_copy_vertices(handle, destination, floatCapacity))
    }

    @discardableResult
    @inline(__always)
    public func copyIndices(into destination: UnsafeMutablePointer<UInt32>, countCapacity: Int) -> Int {
        Int(hemo_copy_indices(handle, destination, countCapacity))
    }

    @discardableResult
    @inline(__always)
    public func copyFrameUniforms(into destination: UnsafeMutablePointer<Float>, floatCapacity: Int = frameUniformFloatCount) -> Int {
        Int(hemo_copy_frame_uniforms(handle, destination, floatCapacity))
    }

    @discardableResult
    @inline(__always)
    public func copyMeshInstances(into destination: UnsafeMutablePointer<Float>, floatCapacity: Int) -> Int {
        Int(hemo_copy_mesh_instances(handle, destination, floatCapacity))
    }

    @discardableResult
    @inline(__always)
    public func copyGrassInstances(into destination: UnsafeMutablePointer<Float>, floatCapacity: Int) -> Int {
        Int(hemo_copy_grass_instances(handle, destination, floatCapacity))
    }

    @discardableResult
    @inline(__always)
    public func copyPointLights(into destination: UnsafeMutablePointer<Float>, floatCapacity: Int) -> Int {
        Int(hemo_copy_point_lights(handle, destination, floatCapacity))
    }

    @discardableResult
    @inline(__always)
    public func copyDrawCommands(into destination: UnsafeMutablePointer<UInt32>, u32Capacity: Int) -> Int {
        Int(hemo_copy_draw_commands(handle, destination, u32Capacity))
    }

    @discardableResult
    @inline(__always)
    public func copyStats(into destination: UnsafeMutablePointer<UInt32>, u32Capacity: Int = statsU32Count) -> Int {
        Int(hemo_copy_stats(handle, destination, u32Capacity))
    }

    @discardableResult
    @inline(__always)
    public func copyAnchorsRaw(into destination: UnsafeMutablePointer<Float>, floatCapacity: Int) -> Int {
        Int(hemo_copy_anchors(handle, destination, floatCapacity))
    }

    @discardableResult
    @inline(__always)
    public func copyAnchorColors(into destination: UnsafeMutablePointer<UInt32>, u32Capacity: Int) -> Int {
        Int(hemo_copy_anchor_colors(handle, destination, u32Capacity))
    }

    /// Populate caller-owned scratch arrays into typed `ProjectedAnchor` values using exact
    /// RGBA color bits from `hemo_copy_anchor_colors`.
    public func readProjectedAnchors(
        floatScratch: UnsafeMutablePointer<Float>,
        colorScratch: UnsafeMutablePointer<UInt32>,
        capacity: Int,
        into outAnchors: inout [ProjectedAnchor]
    ) {
        outAnchors.removeAll(keepingCapacity: true)
        guard capacity > 0 else { return }

        let nAnchors = Int(hemo_copy_anchors(handle, floatScratch, capacity * Self.anchorFloatStride))
        let nColors = Int(hemo_copy_anchor_colors(handle, colorScratch, capacity))
        let count = min(nAnchors, nColors)
        let invW = viewportWidth > 0 ? 1.0 / Double(viewportWidth) : 1.0
        let invH = viewportHeight > 0 ? 1.0 / Double(viewportHeight) : 1.0

        for i in 0..<count {
            let base = i * Self.anchorFloatStride
            let entityID = UInt32(max(0, Int(floatScratch[base].rounded())))
            let visible = floatScratch[base + 1] > 0.5
            let sx = floatScratch[base + 2]
            let sy = floatScratch[base + 3]
            let ndcZ = floatScratch[base + 4]
            let talking = floatScratch[base + 5]
            let rgba = colorScratch[i]
            let archetype = UInt32(max(0, Int(floatScratch[base + 7].rounded())))

            outAnchors.append(
                ProjectedAnchor(
                    id: entityID,
                    visible: visible,
                    normalizedX: Double(sx) * invW,
                    normalizedY: Double(sy) * invH,
                    screenX: sx,
                    screenY: sy,
                    ndcDepth: ndcZ,
                    talkingWeight: talking,
                    colorRGBA: rgba,
                    archetype: archetype
                )
            )
        }
    }
}
