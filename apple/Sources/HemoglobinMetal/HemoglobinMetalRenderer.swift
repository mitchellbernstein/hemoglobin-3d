import Foundation
import Metal
import MetalKit
import QuartzCore
import Combine
import simd

/// Triple-buffered Metal 3.x renderer driving Hemoglobin-3D (`HemoglobinEngine`) with zero
/// per-frame Swift heap allocations on the hot render path.
@MainActor
public final class HemoglobinMetalRenderer: NSObject, MTKViewDelegate, ObservableObject {
    private static let maxFramesInFlight = 3
    private static let drawCommandStrideU32 = HemoglobinEngine.drawCommandU32Stride

    // MARK: - Published UI State

    @Published public private(set) var telemetry = EngineTelemetry()
    @Published public private(set) var anchors: [ProjectedAnchor] = []
    @Published public private(set) var onboardingStep: UInt32 = 0
    @Published public private(set) var avatarCount: Int = 4
    @Published public private(set) var soundEnabled: Bool = false
    @Published public private(set) var initializationError: String?

    // MARK: - Engine, Audio & GPU Core

    public let engine: HemoglobinEngine?
    private let audioEngine = HemoglobinAudioEngine()
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let inFlightSemaphore = DispatchSemaphore(value: maxFramesInFlight)
    private var frameSlotIndex = 0

    // MARK: - Pipelines & Depth States

    private let shadowTerrainPipeline: MTLRenderPipelineState
    private let shadowCharPipeline: MTLRenderPipelineState
    private let skyPipeline: MTLRenderPipelineState
    private let lowCloudPipeline: MTLRenderPipelineState
    private let particlePipeline: MTLRenderPipelineState
    private let hillsPipeline: MTLRenderPipelineState
    private let terrainPipeline: MTLRenderPipelineState
    private let grassPipeline: MTLRenderPipelineState
    private let flowerPipeline: MTLRenderPipelineState
    private let characterPipeline: MTLRenderPipelineState
    private let taaPipeline: MTLRenderPipelineState
    private let bloomDownsamplePipeline: MTLRenderPipelineState
    private let kawaseDownPipeline: MTLRenderPipelineState
    private let kawaseUpPipeline: MTLRenderPipelineState
    private let bloomBlurPipeline: MTLRenderPipelineState
    private let compositePipeline: MTLRenderPipelineState

    private let skyDepthState: MTLDepthStencilState
    private let sceneDepthState: MTLDepthStencilState

    // MARK: - Static Geometry Buffers (Uploaded Once)

    private var vertexBuffer: MTLBuffer?
    private var indexBuffer: MTLBuffer?

    // MARK: - Triple-Buffered Dynamic Ring Slots

    private struct FrameRingSlot {
        var uniformBuffer: MTLBuffer
        var meshInstanceBuffer: MTLBuffer
        var grassInstanceBuffer: MTLBuffer
        var pointLightBuffer: MTLBuffer
        var meshCapacity: Int
        var grassCapacity: Int
        var lightCapacity: Int
    }

    private var ringSlots: [FrameRingSlot] = []

    // MARK: - Offscreen HDR, Shadow, TAA & Bloom Textures

    private var offscreenWidth = 0
    private var offscreenHeight = 0
    private var shadowTexture: MTLTexture?
    private var hdrColorTexture: MTLTexture?
    private var hdrEmissiveTexture: MTLTexture?
    private var depthTexture: MTLTexture?
    private var taaTextureA: MTLTexture?
    private var taaTextureB: MTLTexture?
    private var bloomHalfTexture: MTLTexture?
    private var bloomQtrTexture: MTLTexture?
    private var bloomEighthTexture: MTLTexture?
    private var dofTextureA: MTLTexture?
    private var dofTextureB: MTLTexture?
    private var bendTexture: MTLTexture?
    private var cloudCellsTexture: MTLTexture?
    private var cloudBakeTexture: MTLTexture?

    // MARK: - TAA / Jitter / PostExtra State

    private struct PostExtraUniform {
        var prevVPCol0: SIMD4<Float> = .init(1, 0, 0, 0)
        var prevVPCol1: SIMD4<Float> = .init(0, 1, 0, 0)
        var prevVPCol2: SIMD4<Float> = .init(0, 0, 1, 0)
        var prevVPCol3: SIMD4<Float> = .init(0, 0, 0, 1)
        var currInvVPCol0: SIMD4<Float> = .init(1, 0, 0, 0)
        var currInvVPCol1: SIMD4<Float> = .init(0, 1, 0, 0)
        var currInvVPCol2: SIMD4<Float> = .init(0, 0, 1, 0)
        var currInvVPCol3: SIMD4<Float> = .init(0, 0, 0, 1)
        var jitterReset: SIMD4<Float> = .zero
        var sunUvInfo: SIMD4<Float> = .zero
    }

    private static let halton23: [(Float, Float)] = [
        (0.0, -1.0 / 6.0), (-0.25, 1.0 / 6.0), (0.25, -7.0 / 18.0), (-0.375, -1.0 / 18.0),
        (0.125, 5.0 / 18.0), (-0.125, -5.0 / 18.0), (0.375, 1.0 / 18.0), (-0.4375, 7.0 / 18.0),
    ]

    private var prevVP = matrix_identity_float4x4
    private var postExtra = PostExtraUniform()
    private var taaSlot = 0
    private var taaValid = false
    private var frameIdx = 0
    private var lastPointerNorm = SIMD2<Float>(0, 0)
    private var pointerSpeed: Float = 0
    private var isDraggingCloud = false

    // MARK: - Pre-Allocated CPU Scratch Buffers (Zero Per-Frame Heap Allocations)

    private var drawCommandCapacity = 64
    nonisolated(unsafe) private var drawCommandScratch: UnsafeMutablePointer<UInt32>
    nonisolated(unsafe) private let statsScratch: UnsafeMutablePointer<UInt32>
    nonisolated(unsafe) private let bendScratch: UnsafeMutablePointer<UInt32>
    nonisolated(unsafe) private let uniformScratch: UnsafeMutablePointer<Float>
    private var anchorCapacity = 16
    nonisolated(unsafe) private var anchorFloatScratch: UnsafeMutablePointer<Float>
    nonisolated(unsafe) private var anchorColorScratch: UnsafeMutablePointer<UInt32>
    private var anchorStaging: [ProjectedAnchor] = []

    // MARK: - Timing & Telemetry Throttling

    private var lastFrameTimestamp: CFTimeInterval = 0
    private var smoothedFPS: Double = 60.0
    private var lastTelemetryPublishTime: CFTimeInterval = 0
    private var seedCounter: UInt64 = 0xC213_504E_2026

    // MARK: - Initialization

    public init?(mtkView: MTKView, seed: UInt64 = 0xC213_504E_2026) {
        guard let device = mtkView.device ?? MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue() else {
            return nil
        }

        self.device = device
        self.commandQueue = queue
        self.seedCounter = seed

        mtkView.device = device
        mtkView.colorPixelFormat = .bgra8Unorm_srgb
        mtkView.depthStencilPixelFormat = .invalid // Managed offscreen as depth32Float.
        mtkView.framebufferOnly = true
        mtkView.clearColor = MTLClearColor(red: 0.14, green: 0.28, blue: 0.58, alpha: 1.0)
        mtkView.preferredFramesPerSecond = 60
        mtkView.isPaused = false
        mtkView.enableSetNeedsDisplay = false

        // Allocate reusable unmanaged scratch buffers.
        self.drawCommandScratch = .allocate(capacity: 64 * Self.drawCommandStrideU32)
        self.drawCommandScratch.initialize(repeating: 0, count: 64 * Self.drawCommandStrideU32)
        self.statsScratch = .allocate(capacity: HemoglobinEngine.statsU32Count)
        self.statsScratch.initialize(repeating: 0, count: HemoglobinEngine.statsU32Count)
        self.bendScratch = .allocate(capacity: HemoglobinEngine.bendGridCells)
        self.bendScratch.initialize(repeating: 0x0000_8080, count: HemoglobinEngine.bendGridCells)
        self.uniformScratch = .allocate(capacity: HemoglobinEngine.frameUniformFloatCount)
        self.uniformScratch.initialize(repeating: 0, count: HemoglobinEngine.frameUniformFloatCount)
        self.anchorFloatScratch = .allocate(capacity: 16 * HemoglobinEngine.anchorFloatStride)
        self.anchorFloatScratch.initialize(repeating: 0, count: 16 * HemoglobinEngine.anchorFloatStride)
        self.anchorColorScratch = .allocate(capacity: 16)
        self.anchorColorScratch.initialize(repeating: 0, count: 16)
        self.anchorStaging.reserveCapacity(16)

        // Load compiled metallib if present (Xcode builds), or compile HemoglobinShaders.metal
        // with safe math mode for CLI `swift build`.
        let library: MTLLibrary
        do {
            library = try Self.loadShaderLibrary(device: device)
        } catch {
            NSLog("[HemoglobinMetalRenderer] Failed to load MSL library: %@", error.localizedDescription)
            return nil
        }

        // Build all render pipeline states & depth stencil states up front.
        do {
            shadowTerrainPipeline = try Self.makeShadowPipeline(
                device: device, library: library, label: "Hemoglobin.ShadowTerrain",
                vertexName: "shadow_terrain_vs", fragmentName: "shadow_terrain_fs"
            )
            shadowCharPipeline = try Self.makeShadowPipeline(
                device: device, library: library, label: "Hemoglobin.ShadowChar",
                vertexName: "shadow_char_vs", fragmentName: nil
            )
            skyPipeline = try Self.makeScenePipeline(
                device: device, library: library, label: "Hemoglobin.Sky",
                vertexName: "sky_vs", fragmentName: "sky_fs"
            )
            lowCloudPipeline = try Self.makeLowCloudPipeline(
                device: device, library: library, label: "Hemoglobin.LowCloud"
            )
            particlePipeline = try Self.makeParticlePipeline(
                device: device, library: library, label: "Hemoglobin.Particles"
            )
            hillsPipeline = try Self.makeScenePipeline(
                device: device, library: library, label: "Hemoglobin.Hills",
                vertexName: "hills_vs", fragmentName: "hills_fs"
            )
            terrainPipeline = try Self.makeScenePipeline(
                device: device, library: library, label: "Hemoglobin.Terrain",
                vertexName: "terrain_vs", fragmentName: "terrain_fs"
            )
            grassPipeline = try Self.makeScenePipeline(
                device: device, library: library, label: "Hemoglobin.Grass",
                vertexName: "grass_vs", fragmentName: "grass_fs"
            )
            flowerPipeline = try Self.makeScenePipeline(
                device: device, library: library, label: "Hemoglobin.Flower",
                vertexName: "flower_vs", fragmentName: "flower_fs"
            )
            characterPipeline = try Self.makeScenePipeline(
                device: device, library: library, label: "Hemoglobin.Character",
                vertexName: "character_vs", fragmentName: "character_fs"
            )
            taaPipeline = try Self.makePostPipeline(
                device: device, library: library, label: "Hemoglobin.TAA",
                fragmentName: "taa_fs", colorFormat: .rgba16Float
            )
            bloomDownsamplePipeline = try Self.makePostPipeline(
                device: device, library: library, label: "Hemoglobin.BloomKaris",
                fragmentName: "bloom_downsample_fs", colorFormat: .rgba16Float
            )
            kawaseDownPipeline = try Self.makePostPipeline(
                device: device, library: library, label: "Hemoglobin.KawaseDown",
                fragmentName: "kawase_down_fs", colorFormat: .rgba16Float
            )
            kawaseUpPipeline = try Self.makeAdditivePostPipeline(
                device: device, library: library, label: "Hemoglobin.KawaseUp",
                fragmentName: "kawase_up_fs", colorFormat: .rgba16Float
            )
            bloomBlurPipeline = try Self.makePostPipeline(
                device: device, library: library, label: "Hemoglobin.DofBlur",
                fragmentName: "bloom_blur_fs", colorFormat: .rgba16Float
            )
            compositePipeline = try Self.makePostPipeline(
                device: device, library: library, label: "Hemoglobin.Composite",
                fragmentName: "tonemap_composite_fs", colorFormat: mtkView.colorPixelFormat
            )
        } catch {
            NSLog("[HemoglobinMetalRenderer] Pipeline creation failed: %@", error.localizedDescription)
            return nil
        }

        let skyDepthDesc = MTLDepthStencilDescriptor()
        skyDepthDesc.depthCompareFunction = .lessEqual
        skyDepthDesc.isDepthWriteEnabled = false
        guard let sds = device.makeDepthStencilState(descriptor: skyDepthDesc) else { return nil }
        skyDepthState = sds

        let sceneDepthDesc = MTLDepthStencilDescriptor()
        sceneDepthDesc.depthCompareFunction = .lessEqual
        sceneDepthDesc.isDepthWriteEnabled = true
        guard let ods = device.makeDepthStencilState(descriptor: sceneDepthDesc) else { return nil }
        sceneDepthState = ods

        // Initialize the Blood core engine.
        let initialW = max(UInt32(mtkView.drawableSize.width), 1040)
        let initialH = max(UInt32(mtkView.drawableSize.height), 660)
        var createdEngine: HemoglobinEngine?
        var initErr: String?
        do {
            createdEngine = try HemoglobinEngine(width: initialW, height: initialH, seed: seed)
        } catch {
            initErr = error.localizedDescription
            NSLog("[HemoglobinMetalRenderer] %@", error.localizedDescription)
        }
        self.engine = createdEngine
        self.initializationError = initErr

        super.init()

        if let engine {
            uploadStaticGeometry(from: engine)
            let meshCap = max(engine.meshInstanceCount + 16, 32)
            let grassCap = max(engine.grassInstanceCount + 256, 16_384)
            let lightCap = max(engine.pointLightCount + 8, 16)
            allocateRingSlots(meshCapacity: meshCap, grassCapacity: grassCap, lightCapacity: lightCap)
            let shadowDesc = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .depth32Float,
                width: 2048,
                height: 2048,
                mipmapped: false
            )
            shadowDesc.usage = [.renderTarget, .shaderRead]
            shadowDesc.storageMode = .private
            shadowTexture = device.makeTexture(descriptor: shadowDesc)
            shadowTexture?.label = "Hemoglobin.SunShadow2048"
            ensureOffscreenTextures(width: Int(initialW), height: Int(initialH))
            let bendDesc = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .rgba8Unorm,
                width: 64,
                height: 64,
                mipmapped: false
            )
            bendDesc.usage = [.shaderRead]
            #if os(macOS)
            bendDesc.storageMode = device.hasUnifiedMemory ? .shared : .managed
            #else
            bendDesc.storageMode = .shared
            #endif
            bendTexture = device.makeTexture(descriptor: bendDesc)
            bendTexture?.label = "Hemoglobin.BendField64"
            bendTexture?.replace(
                region: MTLRegionMake2D(0, 0, 64, 64),
                mipmapLevel: 0,
                withBytes: bendScratch,
                bytesPerRow: 64 * 4
            )
            buildAndUploadCloudVolumes()
        }

        mtkView.delegate = self
    }

    deinit {
        drawCommandScratch.deallocate()
        statsScratch.deallocate()
        bendScratch.deallocate()
        uniformScratch.deallocate()
        anchorFloatScratch.deallocate()
        anchorColorScratch.deallocate()
    }

    // MARK: - Interactive Host Controls

    public func toggleSound() {
        soundEnabled = audioEngine.setEnabled(!soundEnabled)
    }

    public func stopAudio() {
        soundEnabled = false
        audioEngine.stop()
    }

    public func setPointer(normalizedX: Float, normalizedY: Float, isDown: Bool = false) {
        let p = SIMD2<Float>(normalizedX, normalizedY)
        let d = simd_length(p - lastPointerNorm)
        lastPointerNorm = p
        pointerSpeed = min(3.5, max(pointerSpeed, d * 18.0))
        engine?.setPointer(normalizedX: normalizedX, normalizedY: normalizedY, isDown: isDown)
    }

    public func orbitCamera(dx: Float, dy: Float, zoom: Float) {
        engine?.orbitCamera(dx: dx, dy: dy, zoom: zoom)
    }

    public func setOnboardingStep(_ step: UInt32) {
        let wrapped = step % 4
        onboardingStep = wrapped
        engine?.setOnboardingStep(wrapped)
    }

    public func triggerTalk(characterIndex: UInt32) {
        engine?.triggerTalk(characterIndex: characterIndex)
        audioEngine.playChime()
    }

    public func randomizeAvatars() {
        seedCounter = seedCounter &* 6364136223846793005 &+ 1442695040888963407
        engine?.randomizeAvatars(seed: seedCounter)
    }

    public func setAvatar(index: UInt32, archetype: UInt32, paletteIndex: UInt32) {
        engine?.setAvatar(index: index, archetype: archetype, paletteIndex: paletteIndex)
    }

    public func spawnFromCloud() {
        guard let engine else { return }
        avatarCount = Int(engine.spawnFromCloud())
        audioEngine.playPop()
    }

    public func cloudDragBegin(normalizedX: Float, normalizedY: Float) -> Bool {
        guard let engine else { return false }
        let hit = engine.cloudDragBegin(normalizedX: normalizedX, normalizedY: normalizedY)
        isDraggingCloud = hit
        if hit {
            avatarCount = engine.avatarCount
        }
        return hit
    }

    public func cloudDragMove(normalizedX: Float, normalizedY: Float) {
        engine?.cloudDragMove(normalizedX: normalizedX, normalizedY: normalizedY)
    }

    public func cloudDragEnd() {
        guard let engine else { return }
        isDraggingCloud = false
        avatarCount = Int(engine.cloudDragEnd())
        audioEngine.playPop()
    }

    public func setDensity(grass: UInt32, flowers: UInt32) {
        guard let engine else { return }
        do {
            try engine.recreate(grassCount: grass, flowerCount: flowers, seed: seedCounter)
            engine.setOnboardingStep(onboardingStep)
            let neededGrass = Int(grass) + Int(flowers) + 256
            if let firstSlot = ringSlots.first, neededGrass > firstSlot.grassCapacity {
                allocateRingSlots(
                    meshCapacity: max(engine.meshInstanceCount + 16, firstSlot.meshCapacity),
                    grassCapacity: neededGrass,
                    lightCapacity: max(engine.pointLightCount + 8, firstSlot.lightCapacity)
                )
            }
        } catch {
            initializationError = error.localizedDescription
            NSLog("[HemoglobinMetalRenderer] setDensity failed: %@", error.localizedDescription)
        }
    }

    /// Hit-test the closest visible projected avatar anchor in normalized view coordinates `[0, 1]`.
    public func hitTestAvatar(normalizedX: Double, normalizedY: Double, maxRadius: Double = 0.14) -> UInt32? {
        var bestID: UInt32?
        var bestDistSq = maxRadius * maxRadius
        for anchor in anchors where anchor.visible {
            // Character head anchor sits slightly above body center; shift hit center slightly down.
            let dx = normalizedX - anchor.normalizedX
            let dy = normalizedY - (anchor.normalizedY + 0.08)
            let d2 = dx * dx + dy * dy
            if d2 < bestDistSq {
                bestDistSq = d2
                bestID = anchor.id
            }
        }
        return bestID
    }

    // MARK: - Static Geometry & Ring Allocation

    private func uploadStaticGeometry(from engine: HemoglobinEngine) {
        let vCount = engine.vertexCount
        let iCount = engine.indexCount
        guard vCount > 0, iCount > 0 else { return }

        let vFloatCount = vCount * HemoglobinEngine.vertexFloatStride
        let vByteLength = vFloatCount * MemoryLayout<Float>.stride
        let iByteLength = iCount * MemoryLayout<UInt32>.stride

        if let vb = device.makeBuffer(length: vByteLength, options: .storageModeShared) {
            vb.label = "Hemoglobin.UnifiedVertices"
            let dst = vb.contents().assumingMemoryBound(to: Float.self)
            engine.copyVertices(into: dst, floatCapacity: vFloatCount)
            vertexBuffer = vb
        }

        if let ib = device.makeBuffer(length: iByteLength, options: .storageModeShared) {
            ib.label = "Hemoglobin.UnifiedIndices"
            let dst = ib.contents().assumingMemoryBound(to: UInt32.self)
            engine.copyIndices(into: dst, countCapacity: iCount)
            indexBuffer = ib
        }
    }

    private func allocateRingSlots(meshCapacity: Int, grassCapacity: Int, lightCapacity: Int) {
        ringSlots.removeAll(keepingCapacity: true)
        ringSlots.reserveCapacity(Self.maxFramesInFlight)

        for idx in 0..<Self.maxFramesInFlight {
            let uniformLen = HemoglobinEngine.frameUniformFloatCount * MemoryLayout<Float>.stride
            let meshLen = meshCapacity * HemoglobinEngine.meshInstanceFloatStride * MemoryLayout<Float>.stride
            let grassLen = grassCapacity * HemoglobinEngine.grassInstanceFloatStride * MemoryLayout<Float>.stride
            let lightLen = lightCapacity * HemoglobinEngine.pointLightFloatStride * MemoryLayout<Float>.stride

            guard let uBuf = device.makeBuffer(length: uniformLen, options: .storageModeShared),
                  let mBuf = device.makeBuffer(length: meshLen, options: .storageModeShared),
                  let gBuf = device.makeBuffer(length: grassLen, options: .storageModeShared),
                  let lBuf = device.makeBuffer(length: lightLen, options: .storageModeShared) else {
                fatalError("Failed to allocate triple-buffered Metal ring buffers")
            }

            uBuf.label = "Hemoglobin.Uniforms[\(idx)]"
            mBuf.label = "Hemoglobin.MeshInstances[\(idx)]"
            gBuf.label = "Hemoglobin.GrassInstances[\(idx)]"
            lBuf.label = "Hemoglobin.PointLights[\(idx)]"

            ringSlots.append(FrameRingSlot(
                uniformBuffer: uBuf,
                meshInstanceBuffer: mBuf,
                grassInstanceBuffer: gBuf,
                pointLightBuffer: lBuf,
                meshCapacity: meshCapacity,
                grassCapacity: grassCapacity,
                lightCapacity: lightCapacity
            ))
        }
    }

    private func ensureRingCapacity(slotIndex: Int, meshCount: Int, grassCount: Int, lightCount: Int) {
        var slot = ringSlots[slotIndex]
        if meshCount > slot.meshCapacity {
            let cap = max(meshCount * 2, 32)
            let len = cap * HemoglobinEngine.meshInstanceFloatStride * MemoryLayout<Float>.stride
            if let buf = device.makeBuffer(length: len, options: .storageModeShared) {
                buf.label = "Hemoglobin.MeshInstances[\(slotIndex)]"
                slot.meshInstanceBuffer = buf
                slot.meshCapacity = cap
            }
        }
        if grassCount > slot.grassCapacity {
            let cap = max(grassCount * 2, 16_384)
            let len = cap * HemoglobinEngine.grassInstanceFloatStride * MemoryLayout<Float>.stride
            if let buf = device.makeBuffer(length: len, options: .storageModeShared) {
                buf.label = "Hemoglobin.GrassInstances[\(slotIndex)]"
                slot.grassInstanceBuffer = buf
                slot.grassCapacity = cap
            }
        }
        if lightCount > slot.lightCapacity {
            let cap = max(lightCount * 2, 16)
            let len = cap * HemoglobinEngine.pointLightFloatStride * MemoryLayout<Float>.stride
            if let buf = device.makeBuffer(length: len, options: .storageModeShared) {
                buf.label = "Hemoglobin.PointLights[\(slotIndex)]"
                slot.pointLightBuffer = buf
                slot.lightCapacity = cap
            }
        }
        ringSlots[slotIndex] = slot
    }

    private func ensureOffscreenTextures(width: Int, height: Int) {
        let w = max(width, 1)
        let h = max(height, 1)
        guard w != offscreenWidth || h != offscreenHeight else { return }

        offscreenWidth = w
        offscreenHeight = h
        taaValid = false

        let colorDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba16Float,
            width: w,
            height: h,
            mipmapped: false
        )
        colorDesc.usage = [.renderTarget, .shaderRead]
        colorDesc.storageMode = .private

        hdrColorTexture = device.makeTexture(descriptor: colorDesc)
        hdrColorTexture?.label = "Hemoglobin.HDRColor"

        hdrEmissiveTexture = device.makeTexture(descriptor: colorDesc)
        hdrEmissiveTexture?.label = "Hemoglobin.HDREmissiveEyeMask"

        taaTextureA = device.makeTexture(descriptor: colorDesc)
        taaTextureA?.label = "Hemoglobin.TAA.A"

        taaTextureB = device.makeTexture(descriptor: colorDesc)
        taaTextureB?.label = "Hemoglobin.TAA.B"

        let depthDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .depth32Float,
            width: w,
            height: h,
            mipmapped: false
        )
        depthDesc.usage = [.renderTarget, .shaderRead]
        depthDesc.storageMode = .private
        depthTexture = device.makeTexture(descriptor: depthDesc)
        depthTexture?.label = "Hemoglobin.Depth32F"

        let hw = max(w / 2, 1)
        let hh = max(h / 2, 1)
        let qw = max(w / 4, 1)
        let qh = max(h / 4, 1)
        let ew = max(w / 8, 1)
        let eh = max(h / 8, 1)

        func makeBloomTex(_ tw: Int, _ th: Int, _ label: String) -> MTLTexture? {
            let desc = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .rgba16Float,
                width: tw,
                height: th,
                mipmapped: false
            )
            desc.usage = [.renderTarget, .shaderRead]
            desc.storageMode = .private
            let tex = device.makeTexture(descriptor: desc)
            tex?.label = label
            return tex
        }

        bloomHalfTexture = makeBloomTex(hw, hh, "Hemoglobin.BloomHalf")
        bloomQtrTexture = makeBloomTex(qw, qh, "Hemoglobin.BloomQtr")
        bloomEighthTexture = makeBloomTex(ew, eh, "Hemoglobin.BloomEighth")
        dofTextureA = makeBloomTex(hw, hh, "Hemoglobin.DofA")
        dofTextureB = makeBloomTex(hw, hh, "Hemoglobin.DofB")
    }

    private func updatePostExtraAndJitter(width: Int, height: Int, dstUniforms: UnsafeMutablePointer<Float>) -> (exposure: Float, bloomStrength: Float) {
        let u = uniformScratch
        let exposure = u[51]
        let bloomRaw = u[47]

        // Copy unjittered uniforms verbatim first.
        let count = HemoglobinEngine.frameUniformFloatCount
        for i in 0..<count {
            dstUniforms[i] = u[i]
        }

        let j = Self.halton23[frameIdx & 7]
        let jx = (j.0 * 2.0) / Float(max(width, 1))
        let jy = (j.1 * 2.0) / Float(max(height, 1))
        for c in 0..<4 {
            let b = c * 4
            let cw = u[b + 3]
            dstUniforms[b] = u[b] + jx * cw
            dstUniforms[b + 1] = u[b + 1] + jy * cw
        }

        let vpJ = simd_float4x4(
            SIMD4<Float>(dstUniforms[0], dstUniforms[1], dstUniforms[2], dstUniforms[3]),
            SIMD4<Float>(dstUniforms[4], dstUniforms[5], dstUniforms[6], dstUniforms[7]),
            SIMD4<Float>(dstUniforms[8], dstUniforms[9], dstUniforms[10], dstUniforms[11]),
            SIMD4<Float>(dstUniforms[12], dstUniforms[13], dstUniforms[14], dstUniforms[15])
        )
        let invVpJ = vpJ.inverse
        for c in 0..<4 {
            let col = invVpJ[c]
            let b = 16 + c * 4
            dstUniforms[b] = col.x
            dstUniforms[b + 1] = col.y
            dstUniforms[b + 2] = col.z
            dstUniforms[b + 3] = col.w
        }

        let currVP = simd_float4x4(
            SIMD4<Float>(u[0], u[1], u[2], u[3]),
            SIMD4<Float>(u[4], u[5], u[6], u[7]),
            SIMD4<Float>(u[8], u[9], u[10], u[11]),
            SIMD4<Float>(u[12], u[13], u[14], u[15])
        )
        let resetFlag = !taaValid
        if resetFlag {
            prevVP = currVP
            taaValid = true
        }

        postExtra.prevVPCol0 = prevVP.columns.0
        postExtra.prevVPCol1 = prevVP.columns.1
        postExtra.prevVPCol2 = prevVP.columns.2
        postExtra.prevVPCol3 = prevVP.columns.3
        postExtra.currInvVPCol0 = SIMD4<Float>(u[16], u[17], u[18], u[19])
        postExtra.currInvVPCol1 = SIMD4<Float>(u[20], u[21], u[22], u[23])
        postExtra.currInvVPCol2 = SIMD4<Float>(u[24], u[25], u[26], u[27])
        postExtra.currInvVPCol3 = SIMD4<Float>(u[28], u[29], u[30], u[31])
        postExtra.jitterReset = SIMD4<Float>(jx, jy, Float(frameIdx & 15), resetFlag ? 1.0 : 0.0)

        // Project distant sun point into top-left UV space (matches post_vs flipY = true).
        let camP = SIMD3<Float>(u[32], u[33], u[34])
        let sunRaw = SIMD3<Float>(u[36], u[37], u[38])
        let sunLen = max(simd_length(sunRaw), 1.0e-5)
        let sd = sunRaw / sunLen
        let sunP = SIMD4<Float>(camP + sd * 200.0, 1.0)
        let clip = currVP * sunP
        let forward = clip.w > 0.1
        let ndcX = forward ? (clip.x / clip.w) : 0.5
        let ndcY = forward ? (clip.y / clip.w) : 0.5
        let sunU = ndcX * 0.5 + 0.5
        let sunV = 0.5 - ndcY * 0.5
        let fwdRaw = SIMD3<Float>(u[3], u[7], u[11])
        let fwdLen = max(simd_length(fwdRaw), 1.0e-5)
        let dotSun = simd_dot(sd, fwdRaw / fwdLen)
        let facing = forward ? max(0.0, min(1.0, (dotSun - 0.10) / 0.65)) : 0.0
        postExtra.sunUvInfo = SIMD4<Float>(sunU, sunV, facing, 1.0)

        prevVP = currVP
        frameIdx &+= 1
        return (exposure: exposure, bloomStrength: bloomRaw * 0.56)
    }

    // MARK: - MTKViewDelegate

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        let w = max(Int(size.width), 1)
        let h = max(Int(size.height), 1)
        engine?.resize(width: UInt32(w), height: UInt32(h))
        ensureOffscreenTextures(width: w, height: h)
    }

    public func draw(in view: MTKView) {
        guard let engine,
              let vertexBuffer,
              let indexBuffer,
              !ringSlots.isEmpty else {
            return
        }

        let drawableSize = view.drawableSize
        let dw = max(Int(drawableSize.width), 1)
        let dh = max(Int(drawableSize.height), 1)
        ensureOffscreenTextures(width: dw, height: dh)
        engine.resize(width: UInt32(dw), height: UInt32(dh))

        guard let shadowTex = shadowTexture,
              let hdrColor = hdrColorTexture,
              let hdrEmissive = hdrEmissiveTexture,
              let depthTex = depthTexture,
              let taaA = taaTextureA,
              let taaB = taaTextureB,
              let bloomHalf = bloomHalfTexture,
              let bloomQtr = bloomQtrTexture,
              let bloomEighth = bloomEighthTexture,
              let currentDrawable = view.currentDrawable,
              let finalPassDesc = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer() else {
            return
        }

        inFlightSemaphore.wait()
        let semaphore = inFlightSemaphore
        commandBuffer.addCompletedHandler { _ in
            semaphore.signal()
        }
        commandBuffer.label = "Hemoglobin.Frame"

        let slotIdx = frameSlotIndex
        frameSlotIndex = (frameSlotIndex + 1) % Self.maxFramesInFlight

        // Compute clamped delta time & smoothed FPS.
        let now = CACurrentMediaTime()
        let rawDT = lastFrameTimestamp > 0 ? (now - lastFrameTimestamp) : (1.0 / 60.0)
        lastFrameTimestamp = now
        let dt = Float(min(max(rawDT, 1.0 / 240.0), 1.0 / 20.0))
        let instFPS = rawDT > 0.0001 ? (1.0 / rawDT) : 60.0
        smoothedFPS = smoothedFPS * 0.90 + min(instFPS, 240.0) * 0.10

        // Advance Blood simulation and zero-alloc frame compiler.
        engine.step(dt: dt)

        // Ensure dynamic ring slot can hold this frame's instances without reallocating in steady state.
        let meshCount = engine.meshInstanceCount
        let grassCount = engine.grassInstanceCount
        let lightCount = engine.pointLightCount
        ensureRingCapacity(slotIndex: slotIdx, meshCount: meshCount, grassCount: grassCount, lightCount: lightCount)
        let slot = ringSlots[slotIdx]

        // Copy Blood's unjittered uniforms to scratch, inject Halton(2,3) jitter into GPU slot copy only.
        engine.copyFrameUniforms(
            into: uniformScratch,
            floatCapacity: HemoglobinEngine.frameUniformFloatCount
        )
        let compositeParams = updatePostExtraAndJitter(
            width: dw,
            height: dh,
            dstUniforms: slot.uniformBuffer.contents().assumingMemoryBound(to: Float.self)
        )

        // Update procedural audio engine from Blood wind and pointer state.
        let pullW = uniformScratch[71]
        let dragPull: Float
        if isDraggingCloud && pullW >= 1.0 && pullW < 20.0 {
            let frac = (pullW - 1.0).truncatingRemainder(dividingBy: 2.0)
            dragPull = max(0.12, min(1.0, 1.0 - frac))
        } else {
            dragPull = 0.0
        }
        audioEngine.update(windStrength: uniformScratch[54], cursorSpeed: pointerSpeed, dragPull: dragPull)
        pointerSpeed *= max(0.0, 1.0 - dt * 8.5)

        if meshCount > 0 {
            engine.copyMeshInstances(
                into: slot.meshInstanceBuffer.contents().assumingMemoryBound(to: Float.self),
                floatCapacity: slot.meshCapacity * HemoglobinEngine.meshInstanceFloatStride
            )
        }
        if grassCount > 0 {
            engine.copyGrassInstances(
                into: slot.grassInstanceBuffer.contents().assumingMemoryBound(to: Float.self),
                floatCapacity: slot.grassCapacity * HemoglobinEngine.grassInstanceFloatStride
            )
        }
        if lightCount > 0 {
            engine.copyPointLights(
                into: slot.pointLightBuffer.contents().assumingMemoryBound(to: Float.self),
                floatCapacity: slot.lightCapacity * HemoglobinEngine.pointLightFloatStride
            )
        }
        if let bendTexture {
            engine.copyBendField(into: bendScratch, u32Capacity: HemoglobinEngine.bendGridCells)
            bendTexture.replace(
                region: MTLRegionMake2D(0, 0, 64, 64),
                mipmapLevel: 0,
                withBytes: bendScratch,
                bytesPerRow: 64 * 4
            )
        }

        // Grow CPU draw command scratch only if command count exceeds initial budget.
        let cmdCount = engine.drawCommandCount
        if cmdCount > drawCommandCapacity {
            drawCommandScratch.deallocate()
            drawCommandCapacity = max(cmdCount * 2, 64)
            drawCommandScratch = .allocate(capacity: drawCommandCapacity * Self.drawCommandStrideU32)
        }
        let copiedCommands = engine.copyDrawCommands(
            into: drawCommandScratch,
            u32Capacity: drawCommandCapacity * Self.drawCommandStrideU32
        )

        // Pass 0: 2048x2048 directional sun shadow map (alpha-tested leaf cards + companions).
        encodeShadowPass(
            commandBuffer: commandBuffer,
            shadowTex: shadowTex,
            vertexBuffer: vertexBuffer,
            indexBuffer: indexBuffer,
            slot: slot,
            commandCount: copiedCommands
        )

        // Pass 1: Main Offscreen HDR Scene Pass (MRT: color0 + emissive/eyeMask1 + depth32F).
        encodeScenePass(
            commandBuffer: commandBuffer,
            hdrColor: hdrColor,
            hdrEmissive: hdrEmissive,
            depthTex: depthTex,
            shadowTex: shadowTex,
            vertexBuffer: vertexBuffer,
            indexBuffer: indexBuffer,
            slot: slot,
            commandCount: copiedCommands
        )

        // Pass 2: YCoCg variance-clipped TAA resolve.
        let taaRead = (taaSlot == 0) ? taaB : taaA
        let taaWrite = (taaSlot == 0) ? taaA : taaB
        taaSlot ^= 1
        encodeTaaPass(
            commandBuffer: commandBuffer,
            currColor: hdrColor,
            histColor: taaRead,
            depthTex: depthTex,
            outColor: taaWrite
        )

        // Pass 3: Karis 5-tap extract + 3-mip Dual-Kawase bloom pyramid.
        encodeBloomPasses(
            commandBuffer: commandBuffer,
            emissiveSource: hdrEmissive,
            bloomHalf: bloomHalf,
            bloomQtr: bloomQtr,
            bloomEighth: bloomEighth
        )

        // Pass 4: Half-res bokeh DoF blur of TAA-resolved color.
        if let dofA = dofTextureA, let dofB = dofTextureB {
            encodeDofBlurPasses(commandBuffer: commandBuffer, sceneSource: taaWrite, dofA: dofA, dofB: dofB)
        }

        // Pass 5: 32-tap hex bokeh + crepuscular sun shafts + Dual-Kawase bloom + AgX Punchy -> sRGB drawable.
        encodeCompositePass(
            commandBuffer: commandBuffer,
            renderPassDescriptor: finalPassDesc,
            uniformBuffer: slot.uniformBuffer,
            sceneColor: taaWrite,
            bloomColor: bloomHalf,
            emissiveEyeMask: hdrEmissive,
            depthTexture: depthTex,
            dofTexture: dofTextureA ?? taaWrite,
            exposure: compositeParams.exposure,
            bloomStrength: compositeParams.bloomStrength
        )

        commandBuffer.present(currentDrawable)
        commandBuffer.commit()

        // Publish projected head anchors (keeping speech bubbles silky-locked during orbit & talk hops).
        let neededAnchors = engine.anchorCount
        if neededAnchors > anchorCapacity {
            anchorFloatScratch.deallocate()
            anchorColorScratch.deallocate()
            anchorCapacity = max(neededAnchors * 2, 16)
            anchorFloatScratch = .allocate(capacity: anchorCapacity * HemoglobinEngine.anchorFloatStride)
            anchorColorScratch = .allocate(capacity: anchorCapacity)
        }
        engine.readProjectedAnchors(
            floatScratch: anchorFloatScratch,
            colorScratch: anchorColorScratch,
            capacity: anchorCapacity,
            into: &anchorStaging
        )
        if anchors != anchorStaging {
            anchors = anchorStaging
        }

        // Throttle telemetry updates (~10 Hz) so the pill reads calmly with minimal SwiftUI diffing.
        if now - lastTelemetryPublishTime >= 0.10 {
            lastTelemetryPublishTime = now
            let copiedStats = engine.copyStats(into: statsScratch)
            var next = telemetry
            next.load(from: statsScratch, count: copiedStats)
            next.stepTimeMicros = engine.lastHostStepMicros
            next.fps = smoothedFPS
            telemetry = next
        }
    }

    // MARK: - Pass Encoders

    private func encodeShadowPass(
        commandBuffer: MTLCommandBuffer,
        shadowTex: MTLTexture,
        vertexBuffer: MTLBuffer,
        indexBuffer: MTLBuffer,
        slot: FrameRingSlot,
        commandCount: Int
    ) {
        let passDesc = MTLRenderPassDescriptor()
        passDesc.depthAttachment.texture = shadowTex
        passDesc.depthAttachment.loadAction = .clear
        passDesc.depthAttachment.clearDepth = 1.0
        passDesc.depthAttachment.storeAction = .store

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDesc) else { return }
        encoder.label = "Hemoglobin.SunShadow"
        encoder.setCullMode(.none)
        encoder.setDepthBias(1.0, slopeScale: 1.4, clamp: 0.0)
        encoder.setDepthStencilState(sceneDepthState)

        encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBuffer(slot.uniformBuffer, offset: 0, index: 1)
        encoder.setVertexBuffer(slot.meshInstanceBuffer, offset: 0, index: 2)

        for i in 0..<commandCount {
            let base = i * Self.drawCommandStrideU32
            let pipelineRaw = drawCommandScratch[base + 1]
            let firstIndex = Int(drawCommandScratch[base + 2])
            let indexCount = Int(drawCommandScratch[base + 3])
            let firstInstance = Int(drawCommandScratch[base + 4])
            let instanceCount = Int(drawCommandScratch[base + 5])
            let baseVertex = Int(Int32(bitPattern: drawCommandScratch[base + 6]))

            guard let kind = HemoglobinPipelineKind(rawValue: pipelineRaw), instanceCount > 0 else {
                continue
            }

            switch kind {
            case .terrain:
                encoder.setRenderPipelineState(shadowTerrainPipeline)
                encoder.drawIndexedPrimitives(
                    type: .triangle,
                    indexCount: indexCount,
                    indexType: .uint32,
                    indexBuffer: indexBuffer,
                    indexBufferOffset: firstIndex * MemoryLayout<UInt32>.stride,
                    instanceCount: instanceCount,
                    baseVertex: baseVertex,
                    baseInstance: firstInstance
                )
            case .characterOpaque, .characterGlow:
                encoder.setRenderPipelineState(shadowCharPipeline)
                encoder.drawIndexedPrimitives(
                    type: .triangle,
                    indexCount: indexCount,
                    indexType: .uint32,
                    indexBuffer: indexBuffer,
                    indexBufferOffset: firstIndex * MemoryLayout<UInt32>.stride,
                    instanceCount: instanceCount,
                    baseVertex: baseVertex,
                    baseInstance: firstInstance
                )
            default:
                break
            }
        }
        encoder.endEncoding()
    }

    private func encodeScenePass(
        commandBuffer: MTLCommandBuffer,
        hdrColor: MTLTexture,
        hdrEmissive: MTLTexture,
        depthTex: MTLTexture,
        shadowTex: MTLTexture,
        vertexBuffer: MTLBuffer,
        indexBuffer: MTLBuffer,
        slot: FrameRingSlot,
        commandCount: Int
    ) {
        let passDesc = MTLRenderPassDescriptor()
        passDesc.colorAttachments[0].texture = hdrColor
        passDesc.colorAttachments[0].loadAction = .clear
        passDesc.colorAttachments[0].clearColor = MTLClearColor(red: 0.14, green: 0.28, blue: 0.56, alpha: 1.0)
        passDesc.colorAttachments[0].storeAction = .store

        passDesc.colorAttachments[1].texture = hdrEmissive
        passDesc.colorAttachments[1].loadAction = .clear
        passDesc.colorAttachments[1].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        passDesc.colorAttachments[1].storeAction = .store

        passDesc.depthAttachment.texture = depthTex
        passDesc.depthAttachment.loadAction = .clear
        passDesc.depthAttachment.clearDepth = 1.0
        passDesc.depthAttachment.storeAction = .store

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDesc) else { return }
        encoder.label = "Hemoglobin.SceneMRT"
        encoder.setCullMode(.none) // Handles mixed CW/CCW procedural character meshes & two-sided hills/grass cleanly.

        encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBuffer(slot.uniformBuffer, offset: 0, index: 1)
        encoder.setVertexBuffer(slot.meshInstanceBuffer, offset: 0, index: 2)
        encoder.setVertexBuffer(slot.grassInstanceBuffer, offset: 0, index: 3)
        encoder.setVertexBuffer(slot.pointLightBuffer, offset: 0, index: 4)

        encoder.setFragmentBuffer(slot.uniformBuffer, offset: 0, index: 1)
        encoder.setFragmentBuffer(slot.pointLightBuffer, offset: 0, index: 4)
        if let bendTexture {
            encoder.setVertexTexture(bendTexture, index: 0)
        }
        encoder.setVertexTexture(shadowTex, index: 1)
        if let cloudCellsTexture {
            encoder.setFragmentTexture(cloudCellsTexture, index: 0)
        }
        if let cloudBakeTexture {
            encoder.setFragmentTexture(cloudBakeTexture, index: 1)
        }
        encoder.setFragmentTexture(shadowTex, index: 2)

        var hasSky = false
        for i in 0..<commandCount {
            let base = i * Self.drawCommandStrideU32
            let pipelineRaw = drawCommandScratch[base + 1]
            let firstIndex = Int(drawCommandScratch[base + 2])
            let indexCount = Int(drawCommandScratch[base + 3])
            let firstInstance = Int(drawCommandScratch[base + 4])
            let instanceCount = Int(drawCommandScratch[base + 5])
            let baseVertex = Int(Int32(bitPattern: drawCommandScratch[base + 6]))

            guard let kind = HemoglobinPipelineKind(rawValue: pipelineRaw), instanceCount > 0 else {
                continue
            }

            switch kind {
            case .sky:
                hasSky = true

            case .distantHills:
                encoder.setRenderPipelineState(hillsPipeline)
                encoder.setDepthStencilState(sceneDepthState)
                encoder.drawIndexedPrimitives(
                    type: .triangle,
                    indexCount: indexCount,
                    indexType: .uint32,
                    indexBuffer: indexBuffer,
                    indexBufferOffset: firstIndex * MemoryLayout<UInt32>.stride,
                    instanceCount: instanceCount,
                    baseVertex: baseVertex,
                    baseInstance: firstInstance
                )

            case .terrain:
                encoder.setRenderPipelineState(terrainPipeline)
                encoder.setDepthStencilState(sceneDepthState)
                encoder.drawIndexedPrimitives(
                    type: .triangle,
                    indexCount: indexCount,
                    indexType: .uint32,
                    indexBuffer: indexBuffer,
                    indexBufferOffset: firstIndex * MemoryLayout<UInt32>.stride,
                    instanceCount: instanceCount,
                    baseVertex: baseVertex,
                    baseInstance: firstInstance
                )

            case .grassInstanced:
                // Both grass blades (kind 0.0) and wildflowers (kind 1.0 / 2.0) share grassInstanceBuffer.
                encoder.setDepthStencilState(sceneDepthState)
                encoder.setRenderPipelineState(grassPipeline)
                encoder.drawIndexedPrimitives(
                    type: .triangle,
                    indexCount: indexCount,
                    indexType: .uint32,
                    indexBuffer: indexBuffer,
                    indexBufferOffset: firstIndex * MemoryLayout<UInt32>.stride,
                    instanceCount: instanceCount,
                    baseVertex: baseVertex,
                    baseInstance: firstInstance
                )

                encoder.setRenderPipelineState(flowerPipeline)
                encoder.drawPrimitives(
                    type: .triangle,
                    vertexStart: 0,
                    vertexCount: 12,
                    instanceCount: instanceCount,
                    baseInstance: firstInstance
                )

            case .characterOpaque, .characterGlow:
                encoder.setRenderPipelineState(characterPipeline)
                encoder.setDepthStencilState(sceneDepthState)
                encoder.drawIndexedPrimitives(
                    type: .triangle,
                    indexCount: indexCount,
                    indexType: .uint32,
                    indexBuffer: indexBuffer,
                    indexBufferOffset: firstIndex * MemoryLayout<UInt32>.stride,
                    instanceCount: instanceCount,
                    baseVertex: baseVertex,
                    baseInstance: firstInstance
                )
            }
        }

        if hasSky {
            encoder.setRenderPipelineState(skyPipeline)
            encoder.setDepthStencilState(skyDepthState)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3, instanceCount: 1)
        }

        encoder.setRenderPipelineState(lowCloudPipeline)
        encoder.setDepthStencilState(skyDepthState)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: 10)

        encoder.setRenderPipelineState(particlePipeline)
        encoder.setDepthStencilState(skyDepthState)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: 220)

        encoder.endEncoding()
    }

    // MARK: - 3D Perlin-Worley & Baked Light-Cache Cloud Volumes

    private func buildAndUploadCloudVolumes() {
        let cellN = 48
        let bakeW = 96
        let bakeH = 48
        let bakeD = 64
        let origin = SIMD3<Float>(0.0, 26.0, -98.0)
        let span = SIMD3<Float>(196.0, 38.0, 66.0)
        let sunDir = simd_normalize(SIMD3<Float>(0.46, 0.23, -0.86))

        var seed: UInt32 = 773134
        func rand() -> Float {
            seed = seed &* 1664525 &+ 1013904223
            return Float(seed) / 4294967296.0
        }
        func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float {
            a + (b - a) * t
        }
        func smooth(_ t: Float) -> Float {
            t * t * (3.0 - 2.0 * t)
        }
        func smoothstep(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
            let t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
            return t * t * (3.0 - 2.0 * t)
        }
        func smax(_ a: Float, _ b: Float, _ k: Float) -> Float {
            let h = max(k - abs(a - b), 0.0) / k
            return max(a, b) + h * h * k * 0.25
        }
        func toU8(_ v: Float) -> UInt8 {
            let clamped = max(0.0, min(1.0, v))
            return UInt8(Int((clamped * 255.0).rounded()))
        }

        func makeValueLattice(_ n: Int) -> (Float, Float, Float) -> Float {
            var a = [Float](repeating: 0.0, count: n * n * n)
            for i in 0..<a.count { a[i] = rand() }
            let mask = n - 1
            let n2 = n * n
            return { x, y, z in
                let sx = x * Float(n)
                let sy = y * Float(n)
                let sz = z * Float(n)
                let ix = Int(floor(sx))
                let iy = Int(floor(sy))
                let iz = Int(floor(sz))
                let u = smooth(sx - Float(ix))
                let v = smooth(sy - Float(iy))
                let w = smooth(sz - Float(iz))
                let x0 = ix & mask
                let x1 = (ix + 1) & mask
                let y0 = (iy & mask) * n
                let y1 = ((iy + 1) & mask) * n
                let z0 = (iz & mask) * n2
                let z1 = ((iz + 1) & mask) * n2
                let c000 = a[x0 + y0 + z0], c100 = a[x1 + y0 + z0]
                let c010 = a[x0 + y1 + z0], c110 = a[x1 + y1 + z0]
                let c001 = a[x0 + y0 + z1], c101 = a[x1 + y0 + z1]
                let c011 = a[x0 + y1 + z1], c111 = a[x1 + y1 + z1]
                let ab0 = lerp(c000, c100, u), cd0 = lerp(c010, c110, u)
                let ab1 = lerp(c001, c101, u), cd1 = lerp(c011, c111, u)
                return lerp(lerp(ab0, cd0, v), lerp(ab1, cd1, v), w)
            }
        }

        func makeWorleyLattice(_ n: Int) -> (Float, Float, Float) -> Float {
            var a = [Float](repeating: 0.0, count: n * n * n * 3)
            for i in 0..<a.count { a[i] = rand() }
            let mask = n - 1
            let n2 = n * n
            return { x, y, z in
                let sx = x * Float(n)
                let sy = y * Float(n)
                let sz = z * Float(n)
                let ix = Int(floor(sx))
                let iy = Int(floor(sy))
                let iz = Int(floor(sz))
                var minD2: Float = 9.0
                for dz in -1...1 {
                    let cz = ((iz + dz) & mask) * n2
                    let pz = Float(iz + dz) - sz
                    for dy in -1...1 {
                        let cy = ((iy + dy) & mask) * n
                        let py = Float(iy + dy) - sy
                        for dx in -1...1 {
                            let cx = (ix + dx) & mask
                            let q = (cx + cy + cz) * 3
                            let rx = Float(ix + dx) + a[q] - sx
                            let ry = py + a[q + 1]
                            let rz = pz + a[q + 2]
                            let d2 = rx * rx + ry * ry + rz * rz
                            if d2 < minD2 { minD2 = d2 }
                        }
                    }
                }
                return max(0.0, 1.0 - sqrt(minD2))
            }
        }

        let f4 = makeValueLattice(4), f8 = makeValueLattice(8), f16 = makeValueLattice(16), f32 = makeValueLattice(32)
        let w4 = makeWorleyLattice(4), w8 = makeWorleyLattice(8), w16 = makeWorleyLattice(16)

        let cellTotal = cellN * cellN * cellN
        var cellsData = [UInt8](repeating: 0, count: cellTotal * 4)
        var cellsF = [Float](repeating: 0.0, count: cellTotal * 4)
        var idx = 0
        for z in 0..<cellN {
            let nz = (Float(z) + 0.5) / Float(cellN)
            for y in 0..<cellN {
                let ny = (Float(y) + 0.5) / Float(cellN)
                for x in 0..<cellN {
                    let nx = (Float(x) + 0.5) / Float(cellN)
                    let r = 0.55 * f4(nx, ny, nz) + 0.25 * f8(nx, ny, nz) + 0.13 * f16(nx, ny, nz) + 0.07 * f32(nx, ny, nz)
                    let g = w4(nx, ny, nz)
                    let b = w8(nx, ny, nz)
                    let a = w16(nx, ny, nz)
                    cellsF[idx] = r; cellsData[idx] = toU8(r); idx += 1
                    cellsF[idx] = g; cellsData[idx] = toU8(g); idx += 1
                    cellsF[idx] = b; cellsData[idx] = toU8(b); idx += 1
                    cellsF[idx] = a; cellsData[idx] = toU8(a); idx += 1
                }
            }
        }

        func wrapN(_ i: Int) -> Int {
            let m = i % cellN
            return m < 0 ? m + cellN : m
        }
        func sampleCells(_ x: Float, _ y: Float, _ z: Float) -> SIMD4<Float> {
            let sx = x * Float(cellN) - 0.5
            let sy = y * Float(cellN) - 0.5
            let sz = z * Float(cellN) - 0.5
            let ix = Int(floor(sx)), iy = Int(floor(sy)), iz = Int(floor(sz))
            let fx = sx - Float(ix), fy = sy - Float(iy), fz = sz - Float(iz)
            let x0 = wrapN(ix), x1 = wrapN(ix + 1)
            let y0 = wrapN(iy) * cellN, y1 = wrapN(iy + 1) * cellN
            let z0 = wrapN(iz) * cellN * cellN, z1 = wrapN(iz + 1) * cellN * cellN
            let i000 = (x0 + y0 + z0) * 4, i100 = (x1 + y0 + z0) * 4
            let i010 = (x0 + y1 + z0) * 4, i110 = (x1 + y1 + z0) * 4
            let i001 = (x0 + y0 + z1) * 4, i101 = (x1 + y0 + z1) * 4
            let i011 = (x0 + y1 + z1) * 4, i111 = (x1 + y1 + z1) * 4
            var out = SIMD4<Float>(repeating: 0.0)
            for c in 0..<4 {
                let c00 = cellsF[i000 + c] + (cellsF[i100 + c] - cellsF[i000 + c]) * fx
                let c10 = cellsF[i010 + c] + (cellsF[i110 + c] - cellsF[i010 + c]) * fx
                let c01 = cellsF[i001 + c] + (cellsF[i101 + c] - cellsF[i001 + c]) * fx
                let c11 = cellsF[i011 + c] + (cellsF[i111 + c] - cellsF[i011 + c]) * fx
                let c0 = c00 + (c10 - c00) * fy
                let c1 = c01 + (c11 - c01) * fy
                out[c] = c0 + (c1 - c0) * fz
            }
            return out
        }

        let lobes: [(Float, Float, Float, Float, Float, Float)] = [
            (  0.0, 21.5, -96.0, 18.0,  9.8, 14.0),
            (  8.5, 27.8, -98.5, 11.8,  9.2, 11.2),
            (-12.5, 24.4, -97.0, 13.0,  8.8, 11.4),
            ( 21.0, 22.8, -95.0, 15.2,  9.0, 12.2),
            (-27.5, 20.6, -93.8, 14.2,  8.0, 11.0),
            ( 38.0, 19.8, -93.0, 13.5,  7.4, 10.6),
            ( -6.2, 28.4, -95.8,  9.4,  7.2,  9.0),
            ( 17.5, 27.6, -97.4,  8.8,  6.6,  8.6),
            (-64.0, 23.0, -101.0, 19.2, 10.8, 14.0),
            (-49.5, 19.6, -96.5, 13.6,  7.6, 10.8),
            ( 66.5, 23.8, -100.0, 19.8, 11.2, 14.4),
            ( 52.0, 20.2, -96.0, 14.0,  7.8, 10.8),
            (-42.0, 33.4, -107.0, 11.8,  6.2,  8.4),
            ( 44.5, 34.0, -108.0, 12.0,  6.4,  8.6),
        ]

        func macroField(_ px: Float, _ py: Float, _ pz: Float) -> Float {
            var d: Float = -2.0
            for L in lobes {
                let dx = (px - L.0) / L.3
                let dy = (py - L.1) / L.4
                let dz = (pz - L.2) / L.5
                let v = (1.0 - sqrt(dx * dx + dy * dy + dz * dz)) * 1.15
                d = smax(d, v, 0.20)
            }
            return d
        }

        let totalVox = bakeW * bakeH * bakeD
        var fieldD = [Float](repeating: -0.5, count: totalVox)
        var fieldCov = [Float](repeating: 0.0, count: totalVox)

        var vi = 0
        for z in 0..<bakeD {
            let vz = (Float(z) + 0.5) / Float(bakeD)
            let pz = (vz - 0.5) * span.z + origin.z
            let wzEdge = abs(vz - 0.5)
            for y in 0..<bakeH {
                let vy = (Float(y) + 0.5) / Float(bakeH)
                let py = (vy - 0.5) * span.y + origin.y
                let wyEdge = abs(vy - 0.5)
                for x in 0..<bakeW {
                    let vx = (Float(x) + 0.5) / Float(bakeW)
                    let px = (vx - 0.5) * span.x + origin.x
                    let wxEdge = abs(vx - 0.5)

                    let baseD = macroField(px, py, pz)
                    if baseD < -0.58 {
                        vi += 1
                        continue
                    }

                    let m = sampleCells(px * 0.014, py * 0.014, pz * 0.014)
                    let qx = px + (m[2] - 0.5) * 7.8
                    let qy = py + (m[1] - 0.5) * 5.6
                    let qz = pz + (m[3] - 0.5) * 7.8
                    let ca = sampleCells(qx * 0.030, qy * 0.030, qz * 0.030)
                    let cb = sampleCells(
                        qx * 0.074 + (ca[2] - 0.5) * 0.07,
                        qy * 0.074 + (ca[0] - 0.5) * 0.07,
                        qz * 0.074 + (ca[1] - 0.5) * 0.07
                    )

                    let cA = 0.64 * ca[1] + 0.265 * ca[2] + 0.095 * ca[3] - 0.485
                    let cB = 0.64 * cb[1] + 0.265 * cb[2] + 0.095 * cb[3] - 0.485
                    var d = macroField(qx, qy, qz) + 0.52 * (m[0] - 0.5) + 0.62 * cA + 0.40 * cB - 0.03

                    let dx1 = (px + 4.4) / 7.0
                    let dy1 = (py - 25.0) / 5.4
                    let dz1 = (pz + 85.0) / 6.6
                    let scoop1 = 0.24 * exp(-(dx1 * dx1 + dy1 * dy1 + dz1 * dz1))
                    let dx2 = (px - 12.2) / 7.6
                    let dy2 = (py - 23.0) / 5.8
                    let dz2 = (pz + 86.5) / 7.2
                    let scoop2 = 0.20 * exp(-(dx2 * dx2 + dy2 * dy2 + dz2 * dz2))
                    d -= scoop1 + scoop2

                    let baseCut = (py - 14.2) * 0.16 + 0.12 * (m[1] - 0.5)
                    d = min(d, baseCut)

                    let wall = max(wxEdge, max(wyEdge, wzEdge))
                    let edgeFade = smoothstep(0.44, 0.495, wall)
                    d = d + (-0.5 - d) * edgeFade

                    fieldD[vi] = d
                    fieldCov[vi] = smoothstep(-0.018, 0.18, d)
                    vi += 1
                }
            }
        }

        func covAt(_ u: Float, _ v: Float, _ w: Float) -> Float {
            if u < 0.0 || u >= 1.0 || v < 0.0 || v >= 1.0 || w < 0.0 || w >= 1.0 { return 0.0 }
            let ix = min(bakeW - 1, Int(u * Float(bakeW)))
            let iy = min(bakeH - 1, Int(v * Float(bakeH)))
            let iz = min(bakeD - 1, Int(w * Float(bakeD)))
            return fieldCov[ix + (iy + iz * bakeH) * bakeW]
        }

        var mip0 = [UInt8](repeating: 0, count: totalVox * 4)
        let sdx = sunDir.x / span.x
        let sdy = sunDir.y / span.y
        let sdz = sunDir.z / span.z
        let ext: Float = 24.0
        vi = 0
        for z in 0..<bakeD {
            let uz = (Float(z) + 0.5) / Float(bakeD)
            for y in 0..<bakeH {
                let uy = (Float(y) + 0.5) / Float(bakeH)
                for x in 0..<bakeW {
                    let ux = (Float(x) + 0.5) / Float(bakeW)
                    let dVal = fieldD[vi]
                    let cov = fieldCov[vi]

                    var tau: Float = 0.0
                    var step: Float = 0.024
                    var cu = ux, cv = uy, cw = uz
                    for _ in 0..<12 {
                        let sd = covAt(cu + sdx * step * 0.5, cv + sdy * step * 0.5, cw + sdz * step * 0.5)
                        tau += step * sd * ext
                        if tau > 65.0 { break }
                        cu += sdx * step
                        cv += sdy * step
                        cw += sdz * step
                        step *= 1.28
                    }
                    let lightCache = 1.0 / (1.0 + 0.24 * tau)

                    let cover = 0.31 * covAt(ux, uy + 0.06, uz)
                        + 0.30 * covAt(ux, uy + 0.15, uz)
                        + 0.23 * covAt(ux, uy + 0.30, uz)
                        + 0.16 * covAt(ux, uy + 0.52, uz)
                    let openSky = exp(-3.6 * cover)
                    let outgoing = cov * (0.67 * exp(-0.21 * tau) + 0.33 * exp(-0.047 * tau))

                    let bi = vi * 4
                    mip0[bi]     = toU8(dVal + 0.5)
                    mip0[bi + 1] = toU8(lightCache)
                    mip0[bi + 2] = toU8(openSky)
                    mip0[bi + 3] = toU8(outgoing)
                    vi += 1
                }
            }
        }

        var bakeMips: [(data: [UInt8], w: Int, h: Int, d: Int)] = [(mip0, bakeW, bakeH, bakeD)]
        for lv in 1..<4 {
            let prev = bakeMips[lv - 1]
            let nw = max(1, prev.w >> 1)
            let nh = max(1, prev.h >> 1)
            let nd = max(1, prev.d >> 1)
            var dst = [UInt8](repeating: 0, count: nw * nh * nd * 4)
            let pd = prev.data
            let pw = prev.w
            let ph = prev.h
            for z in 0..<nd {
                let pz = z * 2
                for y in 0..<nh {
                    let py = y * 2
                    for x in 0..<nw {
                        let px = x * 2
                        var r = 0, g = 0, b = 0, a = 0
                        for dz in 0..<2 {
                            for dy in 0..<2 {
                                for dx in 0..<2 {
                                    let si = ((px + dx) + ((py + dy) + (pz + dz) * ph) * pw) * 4
                                    r += Int(pd[si])
                                    g += Int(pd[si + 1])
                                    b += Int(pd[si + 2])
                                    a += Int(pd[si + 3])
                                }
                            }
                        }
                        let di = (x + (y + z * nh) * nw) * 4
                        dst[di]     = UInt8(r >> 3)
                        dst[di + 1] = UInt8(g >> 3)
                        dst[di + 2] = UInt8(b >> 3)
                        dst[di + 3] = UInt8(a >> 3)
                    }
                }
            }
            bakeMips.append((dst, nw, nh, nd))
        }

        let cellsDesc = MTLTextureDescriptor()
        cellsDesc.textureType = .type3D
        cellsDesc.pixelFormat = .rgba8Unorm
        cellsDesc.width = cellN
        cellsDesc.height = cellN
        cellsDesc.depth = cellN
        cellsDesc.mipmapLevelCount = 1
        cellsDesc.usage = [.shaderRead]
        #if os(macOS)
        cellsDesc.storageMode = device.hasUnifiedMemory ? .shared : .managed
        #else
        cellsDesc.storageMode = .shared
        #endif
        if let tex = device.makeTexture(descriptor: cellsDesc) {
            tex.label = "Hemoglobin.CloudCells48"
            cellsData.withUnsafeBytes { raw in
                if let base = raw.baseAddress {
                    tex.replace(
                        region: MTLRegionMake3D(0, 0, 0, cellN, cellN, cellN),
                        mipmapLevel: 0,
                        slice: 0,
                        withBytes: base,
                        bytesPerRow: cellN * 4,
                        bytesPerImage: cellN * cellN * 4
                    )
                }
            }
            cloudCellsTexture = tex
        }

        let bakeDesc = MTLTextureDescriptor()
        bakeDesc.textureType = .type3D
        bakeDesc.pixelFormat = .rgba8Unorm
        bakeDesc.width = bakeW
        bakeDesc.height = bakeH
        bakeDesc.depth = bakeD
        bakeDesc.mipmapLevelCount = bakeMips.count
        bakeDesc.usage = [.shaderRead]
        #if os(macOS)
        bakeDesc.storageMode = device.hasUnifiedMemory ? .shared : .managed
        #else
        bakeDesc.storageMode = .shared
        #endif
        if let tex = device.makeTexture(descriptor: bakeDesc) {
            tex.label = "Hemoglobin.CloudBake96x48x64"
            for lv in 0..<bakeMips.count {
                let m = bakeMips[lv]
                m.data.withUnsafeBytes { raw in
                    if let base = raw.baseAddress {
                        tex.replace(
                            region: MTLRegionMake3D(0, 0, 0, m.w, m.h, m.d),
                            mipmapLevel: lv,
                            slice: 0,
                            withBytes: base,
                            bytesPerRow: m.w * 4,
                            bytesPerImage: m.w * m.h * 4
                        )
                    }
                }
            }
            cloudBakeTexture = tex
        }
    }

    private func encodeTaaPass(
        commandBuffer: MTLCommandBuffer,
        currColor: MTLTexture,
        histColor: MTLTexture,
        depthTex: MTLTexture,
        outColor: MTLTexture
    ) {
        let desc = MTLRenderPassDescriptor()
        desc.colorAttachments[0].texture = outColor
        desc.colorAttachments[0].loadAction = .dontCare
        desc.colorAttachments[0].storeAction = .store
        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: desc) else { return }
        encoder.label = "Hemoglobin.TAA"
        encoder.setRenderPipelineState(taaPipeline)
        encoder.setFragmentTexture(currColor, index: 0)
        encoder.setFragmentTexture(histColor, index: 1)
        encoder.setFragmentTexture(depthTex, index: 2)
        var pe = postExtra
        encoder.setFragmentBytes(&pe, length: MemoryLayout<PostExtraUniform>.stride, index: 6)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
    }

    private func encodeBloomPasses(
        commandBuffer: MTLCommandBuffer,
        emissiveSource: MTLTexture,
        bloomHalf: MTLTexture,
        bloomQtr: MTLTexture,
        bloomEighth: MTLTexture
    ) {
        // 1. Half-resolution Karis 5-tap extract from HDR emissive buffer.
        do {
            let desc = MTLRenderPassDescriptor()
            desc.colorAttachments[0].texture = bloomHalf
            desc.colorAttachments[0].loadAction = .dontCare
            desc.colorAttachments[0].storeAction = .store
            if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: desc) {
                encoder.label = "Hemoglobin.BloomKaris"
                encoder.setRenderPipelineState(bloomDownsamplePipeline)
                encoder.setFragmentTexture(emissiveSource, index: 0)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                encoder.endEncoding()
            }
        }

        let hw = Float(max(bloomHalf.width, 1))
        let hh = Float(max(bloomHalf.height, 1))
        let qw = Float(max(bloomQtr.width, 1))
        let qh = Float(max(bloomQtr.height, 1))
        let ew = Float(max(bloomEighth.width, 1))
        let eh = Float(max(bloomEighth.height, 1))

        // 2. Dual-Kawase downsample pyramid (unified constants with WebGPU/WebGL2).
        var down0 = SIMD4<Float>(1.0 / hw, 1.0 / hh, 0.0, 0.0)
        do {
            let desc = MTLRenderPassDescriptor()
            desc.colorAttachments[0].texture = bloomQtr
            desc.colorAttachments[0].loadAction = .dontCare
            desc.colorAttachments[0].storeAction = .store
            if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: desc) {
                encoder.label = "Hemoglobin.KawaseDownQtr"
                encoder.setRenderPipelineState(kawaseDownPipeline)
                encoder.setFragmentTexture(bloomHalf, index: 0)
                encoder.setFragmentBytes(&down0, length: MemoryLayout<SIMD4<Float>>.stride, index: 5)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                encoder.endEncoding()
            }
        }

        var down1 = SIMD4<Float>(1.0 / qw, 1.0 / qh, 0.0, 0.0)
        do {
            let desc = MTLRenderPassDescriptor()
            desc.colorAttachments[0].texture = bloomEighth
            desc.colorAttachments[0].loadAction = .dontCare
            desc.colorAttachments[0].storeAction = .store
            if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: desc) {
                encoder.label = "Hemoglobin.KawaseDownEighth"
                encoder.setRenderPipelineState(kawaseDownPipeline)
                encoder.setFragmentTexture(bloomQtr, index: 0)
                encoder.setFragmentBytes(&down1, length: MemoryLayout<SIMD4<Float>>.stride, index: 5)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                encoder.endEncoding()
            }
        }

        // 3. Dual-Kawase additive upsample pyramid (.load preserves destination mip!).
        var up0 = SIMD4<Float>(0.5 / ew, 0.5 / eh, 0.72, 0.0)
        do {
            let desc = MTLRenderPassDescriptor()
            desc.colorAttachments[0].texture = bloomQtr
            desc.colorAttachments[0].loadAction = .load
            desc.colorAttachments[0].storeAction = .store
            if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: desc) {
                encoder.label = "Hemoglobin.KawaseUpQtr"
                encoder.setRenderPipelineState(kawaseUpPipeline)
                encoder.setFragmentTexture(bloomEighth, index: 0)
                encoder.setFragmentBytes(&up0, length: MemoryLayout<SIMD4<Float>>.stride, index: 5)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                encoder.endEncoding()
            }
        }

        var up1 = SIMD4<Float>(0.5 / qw, 0.5 / qh, 0.62, 0.0)
        do {
            let desc = MTLRenderPassDescriptor()
            desc.colorAttachments[0].texture = bloomHalf
            desc.colorAttachments[0].loadAction = .load
            desc.colorAttachments[0].storeAction = .store
            if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: desc) {
                encoder.label = "Hemoglobin.KawaseUpHalf"
                encoder.setRenderPipelineState(kawaseUpPipeline)
                encoder.setFragmentTexture(bloomQtr, index: 0)
                encoder.setFragmentBytes(&up1, length: MemoryLayout<SIMD4<Float>>.stride, index: 5)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                encoder.endEncoding()
            }
        }
    }

    private func encodeDofBlurPasses(
        commandBuffer: MTLCommandBuffer,
        sceneSource: MTLTexture,
        dofA: MTLTexture,
        dofB: MTLTexture
    ) {
        do {
            let desc = MTLRenderPassDescriptor()
            desc.colorAttachments[0].texture = dofA
            desc.colorAttachments[0].loadAction = .dontCare
            desc.colorAttachments[0].storeAction = .store
            if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: desc) {
                encoder.label = "Hemoglobin.DofDownsample"
                encoder.setRenderPipelineState(bloomDownsamplePipeline)
                encoder.setFragmentTexture(sceneSource, index: 0)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                encoder.endEncoding()
            }
        }
        let invW = 1.0 / Float(max(dofA.width, 1))
        let invH = 1.0 / Float(max(dofA.height, 1))
        for (passIdx, radius) in [Float(1.0), Float(1.35)].enumerated() {
            var hParams = SIMD4<Float>(invW, 0.0, radius, 0.0)
            let hDesc = MTLRenderPassDescriptor()
            hDesc.colorAttachments[0].texture = dofB
            hDesc.colorAttachments[0].loadAction = .dontCare
            hDesc.colorAttachments[0].storeAction = .store
            if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: hDesc) {
                encoder.label = "Hemoglobin.DofBlurH[\(passIdx)]"
                encoder.setRenderPipelineState(bloomBlurPipeline)
                encoder.setFragmentTexture(dofA, index: 0)
                encoder.setFragmentBytes(&hParams, length: MemoryLayout<SIMD4<Float>>.stride, index: 5)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                encoder.endEncoding()
            }
            var vParams = SIMD4<Float>(0.0, invH, radius, 0.0)
            let vDesc = MTLRenderPassDescriptor()
            vDesc.colorAttachments[0].texture = dofA
            vDesc.colorAttachments[0].loadAction = .dontCare
            vDesc.colorAttachments[0].storeAction = .store
            if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: vDesc) {
                encoder.label = "Hemoglobin.DofBlurV[\(passIdx)]"
                encoder.setRenderPipelineState(bloomBlurPipeline)
                encoder.setFragmentTexture(dofB, index: 0)
                encoder.setFragmentBytes(&vParams, length: MemoryLayout<SIMD4<Float>>.stride, index: 5)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                encoder.endEncoding()
            }
        }
    }

    private func encodeCompositePass(
        commandBuffer: MTLCommandBuffer,
        renderPassDescriptor: MTLRenderPassDescriptor,
        uniformBuffer: MTLBuffer,
        sceneColor: MTLTexture,
        bloomColor: MTLTexture,
        emissiveEyeMask: MTLTexture,
        depthTexture: MTLTexture,
        dofTexture: MTLTexture,
        exposure: Float,
        bloomStrength: Float
    ) {
        renderPassDescriptor.colorAttachments[0].loadAction = .dontCare
        renderPassDescriptor.colorAttachments[0].storeAction = .store

        var params = SIMD4<Float>(
            exposure,
            bloomStrength,
            0.14, // vignette matching WGSL/WebGL2 AgX Punchy composite
            0.0
        )
        var pe = postExtra

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else { return }
        encoder.label = "Hemoglobin.AgXComposite"
        encoder.setRenderPipelineState(compositePipeline)
        encoder.setFragmentBuffer(uniformBuffer, offset: 0, index: 1)
        encoder.setFragmentTexture(sceneColor, index: 0)
        encoder.setFragmentTexture(bloomColor, index: 1)
        encoder.setFragmentTexture(emissiveEyeMask, index: 2)
        encoder.setFragmentTexture(depthTexture, index: 3)
        encoder.setFragmentTexture(dofTexture, index: 4)
        encoder.setFragmentBytes(&params, length: MemoryLayout<SIMD4<Float>>.stride, index: 5)
        encoder.setFragmentBytes(&pe, length: MemoryLayout<PostExtraUniform>.stride, index: 6)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
    }

    // MARK: - Library & Pipeline Builders

    private static func loadShaderLibrary(device: MTLDevice) throws -> MTLLibrary {
        // Prefer precompiled metallib when Xcode compiles Metal shaders directly.
        if let compiled = try? device.makeDefaultLibrary(bundle: .module) {
            return compiled
        }

        // Fallback for CLI `swift build`: load HemoglobinShaders.metal resource and compile with safe math.
        guard let url = Bundle.module.url(forResource: "HemoglobinShaders", withExtension: "metal", subdirectory: "Shaders")
            ?? Bundle.module.url(forResource: "HemoglobinShaders", withExtension: "metal") else {
            throw NSError(
                domain: "HemoglobinMetal",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "HemoglobinShaders.metal missing from Bundle.module"]
            )
        }

        let source = try String(contentsOf: url, encoding: .utf8)
        let options = MTLCompileOptions()
        options.languageVersion = .version3_1
        if #available(macOS 15.0, iOS 18.0, *) {
            options.mathMode = .safe
        } else {
            options.fastMathEnabled = false
        }
        return try device.makeLibrary(source: source, options: options)
    }

    private static func makeShadowPipeline(
        device: MTLDevice,
        library: MTLLibrary,
        label: String,
        vertexName: String,
        fragmentName: String?
    ) throws -> MTLRenderPipelineState {
        let desc = MTLRenderPipelineDescriptor()
        desc.label = label
        desc.vertexFunction = library.makeFunction(name: vertexName)
        desc.fragmentFunction = fragmentName.flatMap { library.makeFunction(name: $0) }
        desc.colorAttachments[0].pixelFormat = .invalid
        desc.depthAttachmentPixelFormat = .depth32Float
        return try device.makeRenderPipelineState(descriptor: desc)
    }

    private static func makeScenePipeline(
        device: MTLDevice,
        library: MTLLibrary,
        label: String,
        vertexName: String,
        fragmentName: String
    ) throws -> MTLRenderPipelineState {
        let desc = MTLRenderPipelineDescriptor()
        desc.label = label
        desc.vertexFunction = library.makeFunction(name: vertexName)
        desc.fragmentFunction = library.makeFunction(name: fragmentName)
        desc.colorAttachments[0].pixelFormat = .rgba16Float
        desc.colorAttachments[1].pixelFormat = .rgba16Float
        desc.depthAttachmentPixelFormat = .depth32Float
        return try device.makeRenderPipelineState(descriptor: desc)
    }

    private static func makeLowCloudPipeline(
        device: MTLDevice,
        library: MTLLibrary,
        label: String
    ) throws -> MTLRenderPipelineState {
        let desc = MTLRenderPipelineDescriptor()
        desc.label = label
        desc.vertexFunction = library.makeFunction(name: "low_cloud_vs")
        desc.fragmentFunction = library.makeFunction(name: "low_cloud_fs")
        desc.colorAttachments[0].pixelFormat = .rgba16Float
        desc.colorAttachments[0].isBlendingEnabled = true
        desc.colorAttachments[0].rgbBlendOperation = .add
        desc.colorAttachments[0].sourceRGBBlendFactor = .one
        desc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        desc.colorAttachments[0].alphaBlendOperation = .add
        desc.colorAttachments[0].sourceAlphaBlendFactor = .zero
        desc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        desc.colorAttachments[1].pixelFormat = .rgba16Float
        desc.colorAttachments[1].writeMask = []
        desc.depthAttachmentPixelFormat = .depth32Float
        return try device.makeRenderPipelineState(descriptor: desc)
    }

    private static func makeParticlePipeline(
        device: MTLDevice,
        library: MTLLibrary,
        label: String
    ) throws -> MTLRenderPipelineState {
        let desc = MTLRenderPipelineDescriptor()
        desc.label = label
        desc.vertexFunction = library.makeFunction(name: "particle_vs")
        desc.fragmentFunction = library.makeFunction(name: "particle_fs")
        desc.colorAttachments[0].pixelFormat = .rgba16Float
        desc.colorAttachments[0].isBlendingEnabled = true
        desc.colorAttachments[0].rgbBlendOperation = .add
        desc.colorAttachments[0].sourceRGBBlendFactor = .one
        desc.colorAttachments[0].destinationRGBBlendFactor = .one
        desc.colorAttachments[0].alphaBlendOperation = .add
        desc.colorAttachments[0].sourceAlphaBlendFactor = .zero
        desc.colorAttachments[0].destinationAlphaBlendFactor = .one
        desc.colorAttachments[1].pixelFormat = .rgba16Float
        desc.colorAttachments[1].writeMask = []
        desc.depthAttachmentPixelFormat = .depth32Float
        return try device.makeRenderPipelineState(descriptor: desc)
    }

    private static func makePostPipeline(
        device: MTLDevice,
        library: MTLLibrary,
        label: String,
        fragmentName: String,
        colorFormat: MTLPixelFormat
    ) throws -> MTLRenderPipelineState {
        let desc = MTLRenderPipelineDescriptor()
        desc.label = label
        desc.vertexFunction = library.makeFunction(name: "post_vs")
        desc.fragmentFunction = library.makeFunction(name: fragmentName)
        desc.colorAttachments[0].pixelFormat = colorFormat
        return try device.makeRenderPipelineState(descriptor: desc)
    }

    private static func makeAdditivePostPipeline(
        device: MTLDevice,
        library: MTLLibrary,
        label: String,
        fragmentName: String,
        colorFormat: MTLPixelFormat
    ) throws -> MTLRenderPipelineState {
        let desc = MTLRenderPipelineDescriptor()
        desc.label = label
        desc.vertexFunction = library.makeFunction(name: "post_vs")
        desc.fragmentFunction = library.makeFunction(name: fragmentName)
        desc.colorAttachments[0].pixelFormat = colorFormat
        desc.colorAttachments[0].isBlendingEnabled = true
        desc.colorAttachments[0].rgbBlendOperation = .add
        desc.colorAttachments[0].sourceRGBBlendFactor = .one
        desc.colorAttachments[0].destinationRGBBlendFactor = .one
        desc.colorAttachments[0].alphaBlendOperation = .add
        desc.colorAttachments[0].sourceAlphaBlendFactor = .zero
        desc.colorAttachments[0].destinationAlphaBlendFactor = .one
        return try device.makeRenderPipelineState(descriptor: desc)
    }
}
