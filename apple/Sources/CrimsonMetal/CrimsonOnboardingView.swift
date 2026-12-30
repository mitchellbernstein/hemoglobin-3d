import SwiftUI
import MetalKit
import Combine

#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif

/// Cross-platform SwiftUI onboarding showcase backed by Blood + Metal 3.x (`CrimsonMetalRenderer`).
///
/// Features:
/// - Drag-to-orbit camera rig & scroll/pinch zoom (spring-damped in Blood).
/// - Subtle hover pointer parallax on macOS.
/// - Tap/click any character to trigger bounce + talk glow.
/// - Floating speech bubbles anchored directly to Blood's projected `ScreenAnchor` coordinates.
/// - Onboarding step indicator (0..3) with Continue control & "Randomize Avatars" button.
/// - Compact collapsible telemetry pill (FPS, Blood step µs, visible grass/flowers, draw calls).
public struct CrimsonOnboardingView: View {
    @StateObject private var coordinator = CrimsonViewHost()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showTelemetryDetails = false

    private let steps: [OnboardingStepCopy] = [
        .init(
            title: "Meet your meadow",
            subtitle: "Three glowing companions rendered live from Blood into Metal 3.",
            cta: "Continue",
            bubbles: [
                0: "Hey! Drag to look around",
                1: "Welcome to Crimson3D!",
                2: "Tap any of us to chat",
            ]
        ),
        .init(
            title: "Sprout leads the way",
            subtitle: "Dynamic point lights wash colored glow across rolling turf and daisies.",
            cta: "Continue",
            bubbles: [
                1: "Every blade sways with live wind!",
            ]
        ),
        .init(
            title: "Lime brings energy",
            subtitle: "Squash-and-stretch springs and Fresnel rim aura run zero-alloc each frame.",
            cta: "Continue",
            bubbles: [
                0: "Boing! Try Randomize Avatars",
            ]
        ),
        .init(
            title: "Drop brings calm",
            subtitle: "Eye-safe MRT bloom keeps glossy obsidian eyes crisp beside soft halos.",
            cta: "Start Over",
            bubbles: [
                2: "Ready when you are ✨",
            ]
        ),
    ]

    public init() {}

    public var body: some View {
        GeometryReader { geo in
            ZStack {
                CrimsonMetalCanvas(host: coordinator)
                    .ignoresSafeArea()

                if let errorMessage = coordinator.initializationError {
                    errorBanner(errorMessage)
                }

                // Projected floating speech bubbles anchored to Blood's ScreenAnchor stream.
                speechBubbleLayer(in: geo.size)
                    .allowsHitTesting(false)

                // Top HUD bar: collapsible telemetry pill (left) + Randomize Avatars (right).
                VStack {
                    HStack(alignment: .top, spacing: 12) {
                        telemetryPill
                        Spacer()
                        randomizeButton
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 16)

                    Spacer()

                    // Bottom onboarding card: step dots + headline + Continue button.
                    onboardingFooter
                        .padding(.horizontal, 20)
                        .padding(.bottom, 22)
                }
            }
        }
        .background(Color(red: 0.11, green: 0.24, blue: 0.56))
    }

    // MARK: - Subviews

    @ViewBuilder
    private func speechBubbleLayer(in size: CGSize) -> some View {
        let stepCopy = steps[Int(coordinator.onboardingStep) % steps.count]
        ForEach(coordinator.anchors) { anchor in
            if anchor.visible {
                let text = stepCopy.bubbles[anchor.id]
                let activeTalking = anchor.talkingWeight > 0.35
                let bubbleText = text ?? (activeTalking ? talkingQuip(for: anchor.id) : nil)
                if let bubbleText {
                    let accent = Color(red: anchor.red, green: anchor.green, blue: anchor.blue)
                    let clampedX = min(max(anchor.normalizedX * size.width, 108), max(size.width - 108, 108))
                    let clampedY = min(max(anchor.normalizedY * size.height - 34, 68), max(size.height - 150, 68))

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

    private var randomizeButton: some View {
        Button {
            coordinator.randomizeAvatars()
        } label: {
            Label("Randomize Avatars", systemImage: "sparkles")
                .font(.system(size: 13, weight: .semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.75)
                )
        }
        .buttonStyle(.plain)
        .shadow(color: Color.black.opacity(0.16), radius: 12, y: 4)
        .accessibilityHint("Deterministically randomizes avatar shapes, colors, and scales in Blood")
    }

    private var onboardingFooter: some View {
        let current = Int(coordinator.onboardingStep) % steps.count
        let step = steps[current]

        return HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    ForEach(0..<steps.count, id: \.self) { idx in
                        Button {
                            withAnimation(reduceMotion ? .none : .spring(response: 0.35, dampingFraction: 0.85)) {
                                coordinator.setOnboardingStep(UInt32(idx))
                            }
                        } label: {
                            Capsule()
                                .fill(idx == current ? Color.white : Color.white.opacity(0.35))
                                .frame(width: idx == current ? 22 : 7, height: 7)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Onboarding step \(idx + 1)")
                    }
                }
                .padding(.bottom, 2)

                Text(step.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(step.subtitle)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            Button {
                let next = (coordinator.onboardingStep + 1) % UInt32(steps.count)
                withAnimation(reduceMotion ? .none : .spring(response: 0.35, dampingFraction: 0.85)) {
                    coordinator.setOnboardingStep(next)
                }
            } label: {
                HStack(spacing: 6) {
                    Text(step.cta)
                    Image(systemName: current == steps.count - 1 ? "arrow.counterclockwise" : "arrow.right")
                }
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(Color(red: 0.06, green: 0.14, blue: 0.24))
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.94), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: 640)
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.26), lineWidth: 0.85)
        )
        .shadow(color: Color.black.opacity(0.22), radius: 18, y: 8)
    }

    private func errorBanner(_ message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(.yellow)
            Text("Crimson3D Engine Unavailable")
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

// MARK: - View Host Coordinating Renderer & Observation

@MainActor
private final class CrimsonViewHost: ObservableObject {
    @Published var telemetry = EngineTelemetry()
    @Published var anchors: [ProjectedAnchor] = []
    @Published var onboardingStep: UInt32 = 0
    @Published var initializationError: String?

    private(set) var renderer: CrimsonMetalRenderer?
    private var cancellables = Set<AnyCancellable>()

    func attach(to mtkView: MTKView) {
        if renderer != nil { return }
        guard let newRenderer = CrimsonMetalRenderer(mtkView: mtkView) else {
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
    }

    func setOnboardingStep(_ step: UInt32) {
        renderer?.setOnboardingStep(step)
    }

    func randomizeAvatars() {
        renderer?.randomizeAvatars()
    }
}

// MARK: - Platform MTKView Representable

#if os(macOS)
private struct CrimsonMetalCanvas: NSViewRepresentable {
    let host: CrimsonViewHost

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
    weak var renderer: CrimsonMetalRenderer?
    private var lastDragPoint: NSPoint?
    private var totalDragDistance: CGFloat = 0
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

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        guard bounds.width > 1, bounds.height > 1 else { return }
        let nx = Float((p.x / bounds.width) * 2.0 - 1.0)
        // Flip Y so top-left maps consistently with Blood's pointer space.
        let ny = Float(((bounds.height - p.y) / bounds.height) * 2.0 - 1.0)
        renderer?.setPointer(normalizedX: nx, normalizedY: ny, isDown: false)
    }

    override func mouseDown(with event: NSEvent) {
        lastDragPoint = convert(event.locationInWindow, from: nil)
        totalDragDistance = 0
    }

    override func mouseDragged(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if let prev = lastDragPoint {
            let dx = Float(p.x - prev.x)
            let dy = Float(-(p.y - prev.y))
            totalDragDistance += hypot(p.x - prev.x, p.y - prev.y)
            renderer?.orbitCamera(dx: dx, dy: dy, zoom: 0)
        }
        lastDragPoint = p
    }

    override func mouseUp(with event: NSEvent) {
        if totalDragDistance < 6.0 {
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
private struct CrimsonMetalCanvas: UIViewRepresentable {
    let host: CrimsonViewHost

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
        weak var renderer: CrimsonMetalRenderer?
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
