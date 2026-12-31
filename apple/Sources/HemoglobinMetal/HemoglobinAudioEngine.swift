import Foundation

#if canImport(AVFoundation)
import AVFoundation
import os

/// Zero-asset procedural meadow soundscape using `AVAudioEngine` + `AVAudioSourceNode`.
/// Synthesizes soft breeze rustle, cursor grass sweep, elastic cloud drag tone, and
/// pentatonic chimes with zero heap allocations on the real-time audio render thread.
@MainActor
public final class HemoglobinAudioEngine {
    private final class DSPState: @unchecked Sendable {
        var enabled = false
        var masterGain: Float = 0.0
        var targetMaster: Float = 0.0
        var windStrength: Float = 1.0
        var cursorSpeed: Float = 0.0
        var dragPull: Float = 0.0

        // Pink-ish noise filter state (Paul Kellet approximation)
        var rngState: UInt32 = 0x51A7_9D23
        var b0: Float = 0.0
        var b1: Float = 0.0
        var b2: Float = 0.0

        // One-pole band/high-pass filter state for wind & grass sweep
        var windLP: Float = 0.0
        var windLP2: Float = 0.0
        var brushLP: Float = 0.0

        // Elastic cloud stretch oscillator
        var pullPhase: Float = 0.0

        // Polyphonic 4-voice chime + pop synthesizer
        struct Voice {
            var active = false
            var phase: Float = 0.0
            var freq: Float = 523.25
            var targetFreq: Float = 523.25
            var env: Float = 0.0
            var decay: Float = 0.9994
            var isPop = false
        }
        var voices = (Voice(), Voice(), Voice(), Voice())
        var noteIndex = 0
        var nextVoice = 0
        let scale: (Float, Float, Float, Float, Float) = (523.25, 587.33, 659.25, 783.99, 880.0)
    }

    private let lock = OSAllocatedUnfairLock<DSPState>(initialState: DSPState())
    private var audioEngine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?

    public init() {}

    public func setEnabled(_ enabled: Bool) -> Bool {
        lock.withLock { state in
            state.enabled = enabled
            state.targetMaster = enabled ? 0.42 : 0.0
        }
        if enabled {
            return startEngineIfNeeded()
        }
        return false
    }

    public func update(windStrength: Float, cursorSpeed: Float, dragPull: Float) {
        lock.withLock { state in
            state.windStrength = min(max(windStrength, 0.6), 1.6)
            state.cursorSpeed = min(max(cursorSpeed, 0.0), 3.5)
            state.dragPull = min(max(dragPull, 0.0), 1.0)
        }
    }

    public func playChime(pitchScale: Float = 1.0) {
        lock.withLock { state in
            guard state.enabled else { return }
            let idx = state.noteIndex % 5
            state.noteIndex += 1
            let base: Float
            switch idx {
            case 0: base = state.scale.0
            case 1: base = state.scale.1
            case 2: base = state.scale.2
            case 3: base = state.scale.3
            default: base = state.scale.4
            }
            let freq = base * pitchScale
            let slot = state.nextVoice & 3
            state.nextVoice += 1
            let v = DSPState.Voice(active: true, phase: 0.0, freq: freq, targetFreq: freq, env: 0.24, decay: 0.99985, isPop: false)
            switch slot {
            case 0: state.voices.0 = v
            case 1: state.voices.1 = v
            case 2: state.voices.2 = v
            default: state.voices.3 = v
            }
        }
    }

    public func playPop() {
        lock.withLock { state in
            guard state.enabled else { return }
            let slot = state.nextVoice & 3
            state.nextVoice += 1
            let pop = DSPState.Voice(active: true, phase: 0.0, freq: 210.0, targetFreq: 640.0, env: 0.22, decay: 0.9993, isPop: true)
            switch slot {
            case 0: state.voices.0 = pop
            case 1: state.voices.1 = pop
            case 2: state.voices.2 = pop
            default: state.voices.3 = pop
            }
        }
        playChime(pitchScale: 1.25)
    }

    public func stop() {
        audioEngine?.stop()
        audioEngine = nil
        sourceNode = nil
    }

    private func startEngineIfNeeded() -> Bool {
        if let eng = audioEngine {
            if !eng.isRunning {
                try? eng.start()
            }
            return eng.isRunning
        }

        let eng = AVAudioEngine()
        let outFormat = eng.outputNode.inputFormat(forBus: 0)
        let sampleRate = Float(max(outFormat.sampleRate, 44_100.0))
        let format = AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 2)
        guard let format else { return false }

        let stateLock = lock
        let twoPiOverSR = (2.0 * Float.pi) / sampleRate
        let srcNode = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard abl.count >= 1,
                  let leftPtr = abl[0].mData?.assumingMemoryBound(to: Float.self) else {
                return noErr
            }
            let rightPtr: UnsafeMutablePointer<Float>? = abl.count >= 2
                ? abl[1].mData?.assumingMemoryBound(to: Float.self)
                : nil

            stateLock.withLock { s in
                let count = Int(frameCount)
                let windAlpha = min(0.35, 0.015 + s.windStrength * 0.018)
                let windTarget = 0.09 + (s.windStrength - 0.7) * 0.11
                let brushTarget = min(0.18, s.cursorSpeed * 0.07)
                let pullTarget: Float = s.dragPull > 0.02 ? 0.065 * min(1.0, s.dragPull * 1.4) : 0.0
                let pullFreq = 125.0 + s.dragPull * 185.0

                for i in 0..<count {
                    s.masterGain += (s.targetMaster - s.masterGain) * 0.0008
                    if s.masterGain < 0.0001 {
                        leftPtr[i] = 0.0
                        rightPtr?[i] = 0.0
                        continue
                    }

                    // Fast xorshift32 white noise -> pink approximation
                    var x = s.rngState
                    x ^= x << 13
                    x ^= x >> 17
                    x ^= x << 5
                    s.rngState = x
                    let w = (Float(x & 0xFFFF) / 32767.5) - 1.0
                    s.b0 = 0.997 * s.b0 + w * 0.029
                    s.b1 = 0.985 * s.b1 + w * 0.032
                    s.b2 = 0.950 * s.b2 + w * 0.048
                    let pink = (s.b0 + s.b1 + s.b2 + w * 0.16) * 0.42

                    // Bandpass wind rustle + highpass grass brush
                    s.windLP += (pink - s.windLP) * windAlpha
                    s.windLP2 += (s.windLP - s.windLP2) * (windAlpha * 0.42)
                    let windSample = (s.windLP - s.windLP2 * 0.55) * windTarget

                    s.brushLP += (w - s.brushLP) * 0.24
                    let brushSample = (w - s.brushLP) * brushTarget

                    // Elastic cloud stretch tone
                    s.pullPhase += pullFreq * twoPiOverSR
                    if s.pullPhase > 2.0 * Float.pi { s.pullPhase -= 2.0 * Float.pi }
                    let pullSample = sinf(s.pullPhase) * pullTarget

                    // Polyphonic chime/pop voices
                    var voiceSum: Float = 0.0
                    if s.voices.0.active { voiceSum += Self.stepVoice(&s.voices.0, twoPiOverSR) }
                    if s.voices.1.active { voiceSum += Self.stepVoice(&s.voices.1, twoPiOverSR) }
                    if s.voices.2.active { voiceSum += Self.stepVoice(&s.voices.2, twoPiOverSR) }
                    if s.voices.3.active { voiceSum += Self.stepVoice(&s.voices.3, twoPiOverSR) }

                    let out = max(-0.92, min(0.92, (windSample + brushSample + pullSample + voiceSum) * s.masterGain))
                    leftPtr[i] = out
                    rightPtr?[i] = out
                }
            }
            return noErr
        }

        eng.attach(srcNode)
        eng.connect(srcNode, to: eng.mainMixerNode, format: format)
        do {
            #if os(iOS)
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            #endif
            try eng.start()
            audioEngine = eng
            sourceNode = srcNode
            return true
        } catch {
            lock.withLock {
                $0.enabled = false
                $0.targetMaster = 0.0
            }
            return false
        }
    }

    @inline(__always)
    private static func stepVoice(_ v: inout DSPState.Voice, _ twoPiOverSR: Float) -> Float {
        if v.isPop {
            v.freq += (v.targetFreq - v.freq) * 0.0028
        }
        v.phase += v.freq * twoPiOverSR
        if v.phase > 2.0 * Float.pi { v.phase -= 2.0 * Float.pi }
        let s = sinf(v.phase) + (v.isPop ? 0.0 : sinf(v.phase * 2.0) * 0.16)
        let out = s * v.env
        v.env *= v.decay
        if v.env < 0.0005 {
            v.active = false
        }
        return out
    }
}

#else

@MainActor
public final class HemoglobinAudioEngine {
    public init() {}
    public func setEnabled(_ enabled: Bool) -> Bool { false }
    public func update(windStrength: Float, cursorSpeed: Float, dragPull: Float) {}
    public func playChime(pitchScale: Float = 1.0) {}
    public func playPop() {}
    public func stop() {}
}

#endif
