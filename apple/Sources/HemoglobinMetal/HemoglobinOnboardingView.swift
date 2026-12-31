import SwiftUI
import MetalKit
import Combine

#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif

/// Cross-platform SwiftUI onboarding showcase backed by Blood + Metal 3.x (`HemoglobinMetalRenderer`).
///
/// Features:
/// - Drag-to-orbit camera rig & scroll/pinch zoom (spring-damped in Blood).
/// - Subtle hover pointer parallax on macOS.
/// - Tap/click any character to trigger bounce + talk glow.
/// - Floating speech bubbles anchored directly to Blood's projected `ScreenAnchor` coordinates.
/// - Onboarding step indicator (0..3) with Continue control & "Randomize Avatars" button.
/// - Compact collapsible telemetry pill (FPS, Blood step µs, visible grass/flowers, draw calls).
public struct HemoglobinOnboardingView: View {
    @StateObject private var coordinator = HemoglobinViewHost()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showTelemetryDetails = false
    @State private var showAvatarPicker = false
    @State private var scriptTurn = 3
    @State private var scriptTask: Task<Void, Never>?
    @State private var pickerSeed: UInt64 = 1337
    @State private var selectedPickerIndex = 1

    private let conversationScript: [(speaker: UInt32, line: String)] = [
        (0, "Beach! Warm sun, cold waves."),
        (2, "Mountains — crisp air and wildflowers."),
        (1, "Look around... we're literally in a mountain meadow."),
        (1, "Fair point. I take it back..."),
    ]

    private let steps: [OnboardingStepCopy] = [
        .init(
            title: "Welcome to Hemoglobin-3D",
            subtitle: "Where your AIs live, and talk to each other.",
            cta: "Continue",
            bubbles: [:]
        ),
        .init(
            title: "They talk to each other, too",
            subtitle: "You ask: \"Beach or mountains this weekend?\"",
            cta: "Continue",
            bubbles: [:]
        ),
        .init(
            title: "Zero-allocation frames",
            subtitle: "Sim, frustum culling, and batching stay under 0.1 ms on CPU.",
            cta: "Continue",
            bubbles: [
                0: "Boing! Try Randomize or Pick Avatar",
            ]
        ),
        .init(
            title: "One core, desktop & web",
            subtitle: "The same Blood engine drives Metal on Mac and WebGPU/WASM in browsers.",
            cta: "Start Over",
            bubbles: [
                2: "Ready when you are!",
            ]
        ),
    ]

    public init() {}

    public var body: some View {
        GeometryReader { geo in
            ZStack {
                HemoglobinMetalCanvas(host: coordinator)
                    .ignoresSafeArea()

                if let errorMessage = coordinator.initializationError {
                    errorBanner(errorMessage)
                }

                // Projected floating speech bubbles anchored to Blood's ScreenAnchor stream.
                speechBubbleLayer(in: geo.size)
                    .allowsHitTesting(false)

                // Top chrome: centered onboarding headline over sky, telemetry pill at top-right.
                VStack {
                    ZStack(alignment: .top) {
                        centeredOnboardingHeader
                        HStack(alignment: .top, spacing: 12) {
                            Spacer()
                            telemetryPill
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 26)

                    Spacer()

                    // Bottom onboarding dock: Back, step dots, Pick Avatar, Continue.
                    onboardingFooter
                        .padding(.horizontal, 20)
                        .padding(.bottom, 22)
                }
            }
        }
        .background(Color(red: 0.11, green: 0.24, blue: 0.56))
        .onAppear { replayConversation() }
        .onDisappear {
            scriptTask?.cancel()
            coordinator.stopAudio()
        }
        .sheet(isPresented: $showAvatarPicker) {
            AvatarPickerSheet(
                seed: $pickerSeed,
                selectedIndex: $selectedPickerIndex,
                onSelect: { arch, palette in
                    coordinator.setAvatar(index: 1, archetype: arch, paletteIndex: palette)
                    coordinator.triggerTalk(characterIndex: 1)
                },
                onClose: { showAvatarPicker = false }
            )
        }
    }

    // MARK: - Subviews

    private var centeredOnboardingHeader: some View {
        let current = Int(coordinator.onboardingStep) % steps.count
        let step = steps[current]
        return VStack(spacing: 6) {
            Text(step.title)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: Color.black.opacity(0.22), radius: 8, y: 2)
            Text(step.subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.92))
                .shadow(color: Color.black.opacity(0.18), radius: 6, y: 1)
            if current == 1 {
                Button {
                    replayConversation()
                } label: {
                    Text("Replay")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.28), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.32), lineWidth: 0.75))
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 90)
    }

    private func replayConversation() {
        scriptTask?.cancel()
        scriptTask = Task { @MainActor in
            for turn in 0..<conversationScript.count {
                if Task.isCancelled { return }
                scriptTurn = turn
                coordinator.triggerTalk(characterIndex: conversationScript[turn].speaker)
                if turn < conversationScript.count - 1 {
                    try? await Task.sleep(nanoseconds: 2_100_000_000)
                }
            }
        }
    }

    @ViewBuilder
    private func speechBubbleLayer(in size: CGSize) -> some View {
        let currentIdx = Int(coordinator.onboardingStep) % steps.count
        let stepCopy = steps[currentIdx]
        ForEach(coordinator.anchors) { anchor in
            if anchor.visible {
                let bubbleText: String? = {
                    if currentIdx == 1 {
                        let turn = conversationScript[min(scriptTurn, conversationScript.count - 1)]
                        return turn.speaker == anchor.id ? turn.line : nil
                    }
                    if currentIdx == 0 { return nil }
                    if let text = stepCopy.bubbles[anchor.id] { return text }
                    return anchor.talkingWeight > 0.35 ? talkingQuip(for: anchor.id) : nil
                }()
                if let bubbleText {
                    let accent = Color(red: anchor.red, green: anchor.green, blue: anchor.blue)
                    let clampedX = min(max(anchor.normalizedX * size.width, 108), max(size.width - 108, 108))
                    let clampedY = min(max(anchor.normalizedY * size.height - 34, 118), max(size.height - 150, 118))

                    SpeechBubbleView(text: bubbleText, accent: accent, talkingWeight: Double(anchor.talkingWeight))
                        .position(x: clampedX, y: clampedY)
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.88).combined(with: .opacity))
                }
            }
        }
    }

    private var telemetryPill: some View {
        let stats = coordinator.telemetry
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(reduceMotion ? .none : .spring(response: 0.30, dampingFraction: 0.82)) {
                    showTelemetryDetails.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Circle()
                        .fill(stats.fps >= 50 ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    Text(String(format: "%.0f FPS", stats.fps))
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                    Text("•")
                        .foregroundStyle(.secondary)
                    Text(String(format: "%.0f µs", stats.stepTimeMicros))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Image(systemName: showTelemetryDetails ? "chevron.up" : "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)

            if showTelemetryDetails {
                Divider()
                    .opacity(0.35)
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 3) {
                    telemetryRow("Grass visible", "\(stats.grassVisible) / \(stats.grassTotal)")
                    telemetryRow("Wildflowers", "\(stats.flowerVisible)")
                    telemetryRow("Draw calls", "\(stats.drawCalls)")
                    telemetryRow("Triangles", "\(stats.triangleCount)")
                    telemetryRow("Entities", "\(stats.visibleEntities) vis · \(stats.culledEntities) culled")
                    telemetryRow("Point lights", "\(stats.lightCount)")
                }
                .font(.system(size: 11, design: .monospaced))
                .monospacedDigit()

                Divider()
                    .opacity(0.35)
                HStack(spacing: 6) {
                    Text("Density")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    densityButton(label: "12k", grass: 12_000, flowers: 2_000)
                    densityButton(label: "30k", grass: 30_000, flowers: 4_200)
                    densityButton(label: "45k", grass: 45_000, flowers: 6_500)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.75)
        )
        .shadow(color: Color.black.opacity(0.16), radius: 12, y: 4)
    }

    private func telemetryRow(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label)
                .foregroundStyle(.secondary)
            Text(value)
                .foregroundStyle(.primary)
                .gridColumnAlignment(.trailing)
        }
    }

    private func densityButton(label: String, grass: UInt32, flowers: UInt32) -> some View {
        let isActive = coordinator.activeDensity == Int(grass)
        return Button {
            coordinator.setDensity(grass: grass, flowers: flowers)
        } label: {
            Text(label)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(isActive ? Color.black : Color.primary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(isActive ? Color.white : Color.primary.opacity(0.08), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var onboardingFooter: some View {
        let current = Int(coordinator.onboardingStep) % steps.count
        let step = steps[current]

        return HStack(spacing: 12) {
            Button {
                coordinator.spawnFromCloud()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "cloud.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Bring Out a Friend")
                        .font(.system(size: 12.5, weight: .semibold))
                    Text("\(coordinator.avatarCount)")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.18), in: Capsule())
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(Color.black.opacity(0.24), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.32), lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Bring out a friend from the cloud")

            Button {
                coordinator.toggleSound()
            } label: {
                Image(systemName: coordinator.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(
                        coordinator.soundEnabled ? Color(red: 0.08, green: 0.53, blue: 0.99).opacity(0.62) : Color.black.opacity(0.24),
                        in: Circle()
                    )
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.32), lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(coordinator.soundEnabled ? "Mute meadow soundscape" : "Enable meadow soundscape")

            Spacer()

            HStack(spacing: 6) {
                ForEach(0..<steps.count, id: \.self) { idx in
                    Button {
                        withAnimation(reduceMotion ? .none : .spring(response: 0.35, dampingFraction: 0.85)) {
                            coordinator.setOnboardingStep(UInt32(idx))
                            if idx == 0 { replayConversation() }
                        }
                    } label: {
                        Capsule()
                            .fill(idx == current ? Color.white : Color.white.opacity(0.4))
                            .frame(width: idx == current ? 20 : 6, height: 6)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Onboarding step \(idx + 1)")
                }
            }

            Spacer()

            Button {
                showAvatarPicker = true
            } label: {
                Label("Pick Avatar", systemImage: "sparkles")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.28), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.75))
            }
            .buttonStyle(.plain)

            Button {
                let next = (coordinator.onboardingStep + 1) % UInt32(steps.count)
                withAnimation(reduceMotion ? .none : .spring(response: 0.35, dampingFraction: 0.85)) {
                    coordinator.setOnboardingStep(next)
                    if next == 0 { replayConversation() }
                }
            } label: {
                Text(step.cta)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                    .background(Color(red: 0.08, green: 0.53, blue: 0.99), in: Capsule())
                    .shadow(color: Color(red: 0.08, green: 0.53, blue: 0.99).opacity(0.42), radius: 10, y: 3)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 4)
    }

    private func errorBanner(_ message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(.yellow)
            Text("Hemoglobin-3D Engine Unavailable")
                .font(.headline)
            Text(message)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(20)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(24)
    }

    private func talkingQuip(for id: UInt32) -> String {
        switch id % 3 {
        case 0: return "Whoa, hi!"
        case 1: return "Ooh, that tickles!"
        default: return "Glowing brighter!"
        }
    }
}

// MARK: - Supporting View Types

private struct OnboardingStepCopy {
    let title: String
    let subtitle: String
    let cta: String
    let bubbles: [UInt32: String]
}

private struct SpeechBubbleView: View {
    let text: String
    let accent: Color
    let talkingWeight: Double

    var body: some View {
        let scale = 0.94 + min(max(talkingWeight, 0.0), 1.0) * 0.08
        Text(text)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(.regularMaterial, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(accent.opacity(0.75), lineWidth: 1.4)
            )
            .shadow(color: accent.opacity(0.28 + talkingWeight * 0.25), radius: 10, y: 3)
            .scaleEffect(scale)
    }
}

// MARK: - Dark Studio Avatar Picker Sheet

private struct AvatarPickerSheet: View {
    @Binding var seed: UInt64
    @Binding var selectedIndex: Int
    let onSelect: (UInt32, UInt32) -> Void
    let onClose: () -> Void

    private static let archetypeNames = ["Bear", "Sprout", "Droplet", "Bunny", "Puff"]
    private static let paletteRGB: [(Double, Double, Double)] = [
        (0.58, 0.96, 0.14), // Lime
        (0.14, 0.94, 0.46), // Emerald
        (0.16, 0.52, 1.00), // Sapphire
        (1.00, 0.80, 0.14), // Sunburst Gold
        (0.98, 0.30, 0.52), // Coral Pink
        (0.66, 0.36, 1.00), // Violet Glow
        (0.14, 0.86, 0.98), // Cyan Mist
        (1.00, 0.48, 0.16), // Tangerine
        (0.96, 0.34, 0.86), // Orchid
        (0.34, 0.98, 0.78), // Mint
    ]

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 5)

    private func slotHash(_ idx: Int) -> UInt64 {
        var x = seed &+ (UInt64(idx) &* 0x9E37_79B9_7F4A_7C15)
        x = (x ^ (x >> 30)) &* 0xBF58_476D_1CE4_E5B9
        x = (x ^ (x >> 27)) &* 0x94D0_49BB_1331_11EB
        return x ^ (x >> 31)
    }

    var body: some View {
        VStack(spacing: 18) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Avatar selection")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("Randomised characters · applied live to Metal scene")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.62))
                }
                Spacer()
                Button {
                    seed = seed &* 6364136223846793005 &+ 1442695040888963407
                } label: {
                    Label("Shuffle", systemImage: "shuffle")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.white.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    onClose()
                } label: {
                    Text("Done")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.white, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(0..<15, id: \.self) { idx in
                    let h = slotHash(idx)
                    let arch = UInt32(h % 5)
                    let palette = UInt32((h >> 8) % 10)
                    let rgb = Self.paletteRGB[Int(palette)]
                    let glow = Color(red: rgb.0, green: rgb.1, blue: rgb.2)
                    let isSelected = selectedIndex == idx

                    Button {
                        selectedIndex = idx
                        onSelect(arch, palette)
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                RadialGradient(
                                    colors: [glow.opacity(0.65), glow.opacity(0.08), .clear],
                                    center: .center,
                                    startRadius: 4,
                                    endRadius: 38
                                )
                                avatarSilhouette(arch: arch, color: glow)
                                // Glossy obsidian eyes with tiny specular catchlights
                                HStack(spacing: 8) {
                                    eyeDot
                                    eyeDot
                                }
                                .offset(y: -3)
                            }
                            .frame(height: 66)

                            Text(Self.archetypeNames[Int(arch)])
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Color.white.opacity(isSelected ? 0.98 : 0.72))
                        }
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background(
                            Color.white.opacity(isSelected ? 0.14 : 0.06),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(isSelected ? Color.white : glow.opacity(0.28), lineWidth: isSelected ? 1.8 : 0.8)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(22)
        .background(Color(red: 0.08, green: 0.09, blue: 0.11))
        #if os(macOS)
        .frame(minWidth: 560, minHeight: 460)
        #endif
    }

    private var eyeDot: some View {
        ZStack(alignment: .topLeading) {
            Circle()
                .fill(Color(red: 0.05, green: 0.06, blue: 0.08))
                .frame(width: 7, height: 9)
            Circle()
                .fill(Color.white.opacity(0.92))
                .frame(width: 2.5, height: 2.5)
                .offset(x: 1.5, y: 1.5)
        }
    }

    @ViewBuilder
    private func avatarSilhouette(arch: UInt32, color: Color) -> some View {
        switch arch {
        case 1: // Sprout
            ZStack(alignment: .top) {
                Circle()
                    .fill(color.gradient)
                    .frame(width: 40, height: 40)
                    .offset(y: 6)
                Capsule()
                    .fill(Color(red: 0.25, green: 0.78, blue: 0.32))
                    .frame(width: 14, height: 7)
                    .rotationEffect(.degrees(-28))
                    .offset(x: -5, y: -1)
                Capsule()
                    .fill(Color(red: 0.25, green: 0.78, blue: 0.32))
                    .frame(width: 12, height: 6)
                    .rotationEffect(.degrees(32))
                    .offset(x: 6, y: 0)
            }
        case 2: // Droplet
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(color.gradient)
                .frame(width: 36, height: 44)
        case 3: // Bunny
            ZStack(alignment: .top) {
                Circle().fill(color.gradient).frame(width: 38, height: 38).offset(y: 8)
                Capsule().fill(color.gradient).frame(width: 10, height: 22).rotationEffect(.degrees(-12)).offset(x: -9, y: -4)
                Capsule().fill(color.gradient).frame(width: 10, height: 22).rotationEffect(.degrees(12)).offset(x: 9, y: -4)
            }
        case 4: // Cloud
            ZStack {
                Circle().fill(color.gradient).frame(width: 30, height: 30).offset(x: -11, y: 4)
                Circle().fill(color.gradient).frame(width: 30, height: 30).offset(x: 11, y: 4)
                Circle().fill(color.gradient).frame(width: 34, height: 34).offset(y: -4)
            }
        default: // Bear
            ZStack(alignment: .top) {
                Capsule().fill(color.gradient).frame(width: 42, height: 36).offset(y: 6)
                Circle().fill(color.gradient).frame(width: 14, height: 14).offset(x: -14, y: -1)
                Circle().fill(color.gradient).frame(width: 14, height: 14).offset(x: 14, y: -1)
            }
        }
    }
}

// MARK: - View Host Coordinating Renderer & Observation

@MainActor
private final class HemoglobinViewHost: ObservableObject {
    @Published var telemetry = EngineTelemetry()
    @Published var anchors: [ProjectedAnchor] = []
    @Published var onboardingStep: UInt32 = 0
    @Published var initializationError: String?
    @Published var activeDensity: Int = 30_000
    @Published var avatarCount: Int = 4
    @Published var soundEnabled: Bool = false

    private(set) var renderer: HemoglobinMetalRenderer?
    private var cancellables = Set<AnyCancellable>()

    func attach(to mtkView: MTKView) {
        if renderer != nil { return }
        guard let newRenderer = HemoglobinMetalRenderer(mtkView: mtkView) else {
            initializationError = "Unable to initialize Metal 3.x device or render pipelines."
            return
        }
        renderer = newRenderer
        initializationError = newRenderer.initializationError

        newRenderer.$telemetry
            .sink { [weak self] value in self?.telemetry = value }
            .store(in: &cancellables)
        newRenderer.$anchors
            .sink { [weak self] value in self?.anchors = value }
            .store(in: &cancellables)
        newRenderer.$onboardingStep
            .sink { [weak self] value in self?.onboardingStep = value }
            .store(in: &cancellables)
        newRenderer.$initializationError
            .sink { [weak self] value in self?.initializationError = value }
            .store(in: &cancellables)
        newRenderer.$avatarCount
            .sink { [weak self] value in self?.avatarCount = value }
            .store(in: &cancellables)
        newRenderer.$soundEnabled
            .sink { [weak self] value in self?.soundEnabled = value }
            .store(in: &cancellables)
    }

    func setOnboardingStep(_ step: UInt32) {
        renderer?.setOnboardingStep(step)
    }

    func randomizeAvatars() {
        renderer?.randomizeAvatars()
    }

    func triggerTalk(characterIndex: UInt32) {
        renderer?.triggerTalk(characterIndex: characterIndex)
    }

    func setAvatar(index: UInt32, archetype: UInt32, paletteIndex: UInt32) {
        renderer?.setAvatar(index: index, archetype: archetype, paletteIndex: paletteIndex)
    }

    func setDensity(grass: UInt32, flowers: UInt32) {
        activeDensity = Int(grass)
        renderer?.setDensity(grass: grass, flowers: flowers)
    }

    func spawnFromCloud() {
        renderer?.spawnFromCloud()
    }

    func toggleSound() {
        renderer?.toggleSound()
    }

    func stopAudio() {
        renderer?.stopAudio()
    }
}

// MARK: - Platform MTKView Representable

#if os(macOS)
private struct HemoglobinMetalCanvas: NSViewRepresentable {
    let host: HemoglobinViewHost

    func makeNSView(context: Context) -> InteractiveMTKView {
        let view = InteractiveMTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        host.attach(to: view)
        view.renderer = host.renderer
        return view
    }

    func updateNSView(_ nsView: InteractiveMTKView, context: Context) {
        nsView.renderer = host.renderer
    }
}

private final class InteractiveMTKView: MTKView {
    weak var renderer: HemoglobinMetalRenderer?
    private var lastDragPoint: NSPoint?
    private var totalDragDistance: CGFloat = 0
    private var isDraggingCloud = false
    private var trackingAreaRef: NSTrackingArea?

    override var acceptsFirstResponder: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingAreaRef {
            removeTrackingArea(trackingAreaRef)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.activeInKeyWindow, .mouseMoved, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    private func ndc(from viewPoint: NSPoint) -> (Float, Float) {
        let w = max(bounds.width, 1.0)
        let h = max(bounds.height, 1.0)
        let nx = Float((viewPoint.x / w) * 2.0 - 1.0)
        // AppKit origin is bottom-left: +1 top, -1 bottom (matches Blood/Web NDC).
        let ny = Float((viewPoint.y / h) * 2.0 - 1.0)
        return (nx, ny)
    }

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        guard bounds.width > 1, bounds.height > 1 else { return }
        let (nx, ny) = ndc(from: p)
        renderer?.setPointer(normalizedX: nx, normalizedY: ny, isDown: false)
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        lastDragPoint = p
        totalDragDistance = 0
        let (nx, ny) = ndc(from: p)
        let hitX = Double(p.x / max(bounds.width, 1.0))
        let hitY = Double((bounds.height - p.y) / max(bounds.height, 1.0))
        if renderer?.hitTestAvatar(normalizedX: hitX, normalizedY: hitY) == nil,
           renderer?.cloudDragBegin(normalizedX: nx, normalizedY: ny) == true {
            isDraggingCloud = true
        } else {
            isDraggingCloud = false
            renderer?.setPointer(normalizedX: nx, normalizedY: ny, isDown: true)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let (nx, ny) = ndc(from: p)
        if isDraggingCloud {
            renderer?.cloudDragMove(normalizedX: nx, normalizedY: ny)
        } else if let prev = lastDragPoint {
            let dx = Float(p.x - prev.x)
            let dy = Float(-(p.y - prev.y))
            totalDragDistance += hypot(p.x - prev.x, p.y - prev.y)
            renderer?.orbitCamera(dx: dx, dy: dy, zoom: 0)
            renderer?.setPointer(normalizedX: nx, normalizedY: ny, isDown: true)
        }
        lastDragPoint = p
    }

    override func mouseUp(with event: NSEvent) {
        if isDraggingCloud {
            isDraggingCloud = false
            renderer?.cloudDragEnd()
        } else if totalDragDistance < 6.0 {
            let p = convert(event.locationInWindow, from: nil)
            guard bounds.width > 1, bounds.height > 1 else { return }
            let nx = Double(p.x / bounds.width)
            let ny = Double((bounds.height - p.y) / bounds.height)
            if let hitID = renderer?.hitTestAvatar(normalizedX: nx, normalizedY: ny) {
                renderer?.triggerTalk(characterIndex: hitID)
            }
        }
        lastDragPoint = nil
    }

    override func scrollWheel(with event: NSEvent) {
        let delta = Float(-event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 0.35 : 2.0))
        renderer?.orbitCamera(dx: 0, dy: 0, zoom: delta)
    }
}

#elseif os(iOS)
private struct HemoglobinMetalCanvas: UIViewRepresentable {
    let host: HemoglobinViewHost

    func makeCoordinator() -> GestureCoordinator {
        GestureCoordinator()
    }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        host.attach(to: view)
        context.coordinator.renderer = host.renderer

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(GestureCoordinator.handlePan(_:)))
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(GestureCoordinator.handlePinch(_:)))
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(GestureCoordinator.handleTap(_:)))
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(pinch)
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        context.coordinator.renderer = host.renderer
    }

    @MainActor
    final class GestureCoordinator: NSObject {
        weak var renderer: HemoglobinMetalRenderer?
        private var lastTranslation: CGPoint = .zero
        private var lastScale: CGFloat = 1.0

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            let t = gesture.translation(in: gesture.view)
            if gesture.state == .began {
                lastTranslation = .zero
            }
            let dx = Float(t.x - lastTranslation.x)
            let dy = Float(t.y - lastTranslation.y)
            lastTranslation = t
            renderer?.orbitCamera(dx: dx, dy: dy, zoom: 0)
        }

        @objc func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            if gesture.state == .began {
                lastScale = 1.0
            }
            let zoomDelta = Float((lastScale - gesture.scale) * 28.0)
            lastScale = gesture.scale
            renderer?.orbitCamera(dx: 0, dy: 0, zoom: zoomDelta)
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view, view.bounds.width > 1, view.bounds.height > 1 else { return }
            let p = gesture.location(in: view)
            let nx = Double(p.x / view.bounds.width)
            let ny = Double(p.y / view.bounds.height)
            if let hitID = renderer?.hitTestAvatar(normalizedX: nx, normalizedY: ny) {
                renderer?.triggerTalk(characterIndex: hitID)
            }
        }
    }
}
#endif
