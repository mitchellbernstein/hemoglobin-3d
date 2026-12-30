import Foundation
import Metal
import MetalKit
import QuartzCore
import Combine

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
    @Published public private(set) var initializationError: String?

    // MARK: - Engine & GPU Core

    public let engine: HemoglobinEngine?
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let inFlightSemaphore = DispatchSemaphore(value: maxFramesInFlight)
    private var frameSlotIndex = 0

    // MARK: - Pipelines & Depth States

    private let skyPipeline: MTLRenderPipelineState
    private let hillsPipeline: MTLRenderPipelineState
    private let terrainPipeline: MTLRenderPipelineState
    private let grassPipeline: MTLRenderPipelineState
    private let flowerPipeline: MTLRenderPipelineState
    private let characterPipeline: MTLRenderPipelineState
    private let bloomDownsamplePipeline: MTLRenderPipelineState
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

    // MARK: - Offscreen HDR & Bloom Ping-Pong Textures

    private var offscreenWidth = 0
    private var offscreenHeight = 0
    private var hdrColorTexture: MTLTexture?
    private var hdrEmissiveTexture: MTLTexture?
    private var depthTexture: MTLTexture?
    private var bloomTextureA: MTLTexture?
    private var bloomTextureB: MTLTexture?
    private var dofTextureA: MTLTexture?
    private var dofTextureB: MTLTexture?
    private var bendTexture: MTLTexture?

    // MARK: - Pre-Allocated CPU Scratch Buffers (Zero Per-Frame Heap Allocations)

    private var drawCommandCapacity = 64
    nonisolated(unsafe) private var drawCommandScratch: UnsafeMutablePointer<UInt32>
    nonisolated(unsafe) private let statsScratch: UnsafeMutablePointer<UInt32>
    nonisolated(unsafe) private let bendScratch: UnsafeMutablePointer<UInt32>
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
            skyPipeline = try Self.makeScenePipeline(
                device: device, library: library, label: "Hemoglobin.Sky",
                vertexName: "sky_vs", fragmentName: "sky_fs"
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
            bloomDownsamplePipeline = try Self.makePostPipeline(
                device: device, library: library, label: "Hemoglobin.BloomDownsample",
                fragmentName: "bloom_downsample_fs", colorFormat: .rgba16Float
            )
            bloomBlurPipeline = try Self.makePostPipeline(
                device: device, library: library, label: "Hemoglobin.BloomBlur",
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
        skyDepthDesc.depthCompareFunction = .always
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
        }

        mtkView.delegate = self
    }

    deinit {
        drawCommandScratch.deallocate()
        statsScratch.deallocate()
        bendScratch.deallocate()
        anchorFloatScratch.deallocate()
        anchorColorScratch.deallocate()
    }

    // MARK: - Interactive Host Controls

    public func setPointer(normalizedX: Float, normalizedY: Float, isDown: Bool = false) {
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
    }

    public func cloudDragBegin(normalizedX: Float, normalizedY: Float) -> Bool {
        guard let engine else { return false }
        let hit = engine.cloudDragBegin(normalizedX: normalizedX, normalizedY: normalizedY)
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
        avatarCount = Int(engine.cloudDragEnd())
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
        let bloomDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba16Float,
            width: hw,
            height: hh,
            mipmapped: false
        )
        bloomDesc.usage = [.renderTarget, .shaderRead]
        bloomDesc.storageMode = .private

        bloomTextureA = device.makeTexture(descriptor: bloomDesc)
        bloomTextureA?.label = "Hemoglobin.BloomA"
        bloomTextureB = device.makeTexture(descriptor: bloomDesc)
        bloomTextureB?.label = "Hemoglobin.BloomB"
        dofTextureA = device.makeTexture(descriptor: bloomDesc)
        dofTextureA?.label = "Hemoglobin.DofA"
        dofTextureB = device.makeTexture(descriptor: bloomDesc)
        dofTextureB?.label = "Hemoglobin.DofB"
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

        guard let hdrColor = hdrColorTexture,
              let hdrEmissive = hdrEmissiveTexture,
              let depthTex = depthTexture,
              let bloomA = bloomTextureA,
              let bloomB = bloomTextureB,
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

        // Zero-copy write directly into triple-buffered MTLBuffer.contents().
        engine.copyFrameUniforms(
            into: slot.uniformBuffer.contents().assumingMemoryBound(to: Float.self),
            floatCapacity: HemoglobinEngine.frameUniformFloatCount
        )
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

        // Encode Pass 0: Main Offscreen HDR Scene Pass (MRT: color0 + emissive/eyeMask1 + depth32F).
        encodeScenePass(
            commandBuffer: commandBuffer,
            hdrColor: hdrColor,
            hdrEmissive: hdrEmissive,
            depthTex: depthTex,
            vertexBuffer: vertexBuffer,
            indexBuffer: indexBuffer,
            slot: slot,
            commandCount: copiedCommands
        )

        // Encode Pass 1..7: Half-res downsample + 3-pass wide separable Gaussian bloom.
        encodeBloomPasses(
            commandBuffer: commandBuffer,
            emissiveSource: hdrEmissive,
            bloomA: bloomA,
            bloomB: bloomB
        )

        // Encode half-res bokeh DoF blur of hdrColor.
        if let dofA = dofTextureA, let dofB = dofTextureB {
            encodeDofBlurPasses(commandBuffer: commandBuffer, sceneSource: hdrColor, dofA: dofA, dofB: dofB)
        }

        // Encode Final Pass: DoF bokeh + eye-safe bloom composite + vignette + ACES Filmic -> sRGB drawable.
        encodeCompositePass(
            commandBuffer: commandBuffer,
            renderPassDescriptor: finalPassDesc,
            uniformBuffer: slot.uniformBuffer,
            sceneColor: hdrColor,
            bloomColor: bloomB,
            emissiveEyeMask: hdrEmissive,
            depthTexture: depthTex,
            dofTexture: dofTextureA ?? hdrColor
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

    private func encodeScenePass(
        commandBuffer: MTLCommandBuffer,
        hdrColor: MTLTexture,
        hdrEmissive: MTLTexture,
        depthTex: MTLTexture,
        vertexBuffer: MTLBuffer,
        indexBuffer: MTLBuffer,
        slot: FrameRingSlot,
        commandCount: Int
    ) {
        let passDesc = MTLRenderPassDescriptor()
        passDesc.colorAttachments[0].texture = hdrColor
        passDesc.colorAttachments[0].loadAction = .dontCare // Sky fullscreen triangle overwrites every pixel.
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
                encoder.setRenderPipelineState(skyPipeline)
                encoder.setDepthStencilState(skyDepthState)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3, instanceCount: 1)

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

        encoder.endEncoding()
    }

    private func encodeBloomPasses(
        commandBuffer: MTLCommandBuffer,
        emissiveSource: MTLTexture,
        bloomA: MTLTexture,
        bloomB: MTLTexture
    ) {
        // 1. Half-resolution downsample from HDR emissive buffer.
        do {
            let desc = MTLRenderPassDescriptor()
            desc.colorAttachments[0].texture = bloomA
            desc.colorAttachments[0].loadAction = .dontCare
            desc.colorAttachments[0].storeAction = .store
            if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: desc) {
                encoder.label = "Hemoglobin.BloomDownsample"
                encoder.setRenderPipelineState(bloomDownsamplePipeline)
                encoder.setFragmentTexture(emissiveSource, index: 0)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                encoder.endEncoding()
            }
        }

        // 2. Three wide separable Gaussian H+V passes for silky isotropic character halos.
        let invW = 1.0 / Float(max(bloomA.width, 1))
        let invH = 1.0 / Float(max(bloomA.height, 1))
        let radii: [Float] = [1.0, 2.0, 3.2]

        for (passIdx, radius) in radii.enumerated() {
            var hParams = SIMD4<Float>(invW, 0.0, radius, 0.0)
            let hDesc = MTLRenderPassDescriptor()
            hDesc.colorAttachments[0].texture = bloomB
            hDesc.colorAttachments[0].loadAction = .dontCare
            hDesc.colorAttachments[0].storeAction = .store
            if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: hDesc) {
                encoder.label = "Hemoglobin.BloomBlurH[\(passIdx)]"
                encoder.setRenderPipelineState(bloomBlurPipeline)
                encoder.setFragmentTexture(bloomA, index: 0)
                encoder.setFragmentBytes(&hParams, length: MemoryLayout<SIMD4<Float>>.stride, index: 5)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                encoder.endEncoding()
            }

            var vParams = SIMD4<Float>(0.0, invH, radius, 0.0)
            let vDesc = MTLRenderPassDescriptor()
            vDesc.colorAttachments[0].texture = bloomA
            vDesc.colorAttachments[0].loadAction = .dontCare
            vDesc.colorAttachments[0].storeAction = .store
            if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: vDesc) {
                encoder.label = "Hemoglobin.BloomBlurV[\(passIdx)]"
                encoder.setRenderPipelineState(bloomBlurPipeline)
                encoder.setFragmentTexture(bloomB, index: 0)
                encoder.setFragmentBytes(&vParams, length: MemoryLayout<SIMD4<Float>>.stride, index: 5)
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
        for (passIdx, radius) in [Float(1.0), Float(1.8)].enumerated() {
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
        dofTexture: MTLTexture
    ) {
        renderPassDescriptor.colorAttachments[0].loadAction = .dontCare
        renderPassDescriptor.colorAttachments[0].storeAction = .store
        // Always composite from the texture written by the final BloomBlurV pass (bloomTextureA).
        let finalBloom = bloomTextureA ?? bloomColor

        var params = SIMD4<Float>(
            1.02, // exposure
            0.78, // eye-safe bloom strength
            0.30, // vignette
            0.0
        )

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else { return }
        encoder.label = "Hemoglobin.ACESComposite"
        encoder.setRenderPipelineState(compositePipeline)
        encoder.setFragmentBuffer(uniformBuffer, offset: 0, index: 1)
        encoder.setFragmentTexture(sceneColor, index: 0)
        encoder.setFragmentTexture(finalBloom, index: 1)
        encoder.setFragmentTexture(emissiveEyeMask, index: 2)
        encoder.setFragmentTexture(depthTexture, index: 3)
        encoder.setFragmentTexture(dofTexture, index: 4)
        encoder.setFragmentBytes(&params, length: MemoryLayout<SIMD4<Float>>.stride, index: 5)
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
}
