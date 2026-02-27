import AVFoundation

@MainActor
final class SoundEngine {
    static let shared = SoundEngine()

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let sampleRate: Double = 44100
    private let format: AVAudioFormat

    private init() {
        format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        engine.attach(playerNode)
        engine.connect(playerNode, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.4
        try? engine.start()
    }

    enum Sound {
        case pickup, place, hopTick, invalid, cpuDone, win, lose, turnEnd
        case introOutline, introTrace, introFill, introWarp, introTap
    }

    func play(_ sound: Sound) {
        if !engine.isRunning { try? engine.start() }
        let buffer = generateBuffer(for: sound)
        playerNode.scheduleBuffer(buffer, at: nil)
        if !playerNode.isPlaying { playerNode.play() }
    }

    // MARK: - Synthesis

    /// Small random variation so repeated sounds feel natural.
    private func vary(_ value: Double, by pct: Double = 0.08) -> Double {
        value * Double.random(in: (1.0 - pct)...(1.0 + pct))
    }

    private func generateBuffer(for sound: Sound) -> AVAudioPCMBuffer {
        switch sound {
        case .pickup:
            return toneSwoop(fromHz: vary(340), toHz: vary(480), duration: vary(0.07), wave: .triangle, volume: 0.4)
        case .place:
            return knock(hz: vary(220), duration: vary(0.09), volume: 0.5)
        case .hopTick:
            return knock(hz: vary(260), duration: vary(0.06), volume: 0.35)
        case .invalid:
            return doubleTone(hz1: 400, hz2: 300, duration: 0.06, gap: 0.03, volume: 0.35)
        case .cpuDone:
            return dyad(hz1: 400, hz2: 500, duration: 0.15, volume: 0.3)
        case .win:
            return arpeggio(frequencies: [523, 659, 784], noteDuration: 0.12, volume: 0.5)
        case .lose:
            return arpeggio(frequencies: [330, 262], noteDuration: 0.20, volume: 0.4)
        case .turnEnd:
            return knock(hz: vary(300), duration: 0.04, volume: 0.3)
        case .introOutline:
            return pencilDraw(centerHz: 5000, duration: 2.0, volume: 0.06)
        case .introTrace:
            return pencilDraw(centerHz: 5200, duration: 2.0, volume: 0.05)
        case .introFill:
            return resonantPulse(hz: 140, duration: 0.5, volume: 0.3)
        case .introWarp:
            return warpDrone(hz: 100, duration: 2.5, volume: 0.18)
        case .introTap:
            return toneSwoop(fromHz: 500, toHz: 650, duration: 0.05, wave: .sine, volume: 0.25)
        }
    }

    private enum Wave { case sine, triangle }

    private func sample(_ wave: Wave, phase: Double) -> Float {
        switch wave {
        case .sine:
            return Float(sin(phase * 2 * .pi))
        case .triangle:
            let t = phase - floor(phase)
            return Float(t < 0.5 ? 4 * t - 1 : 3 - 4 * t)
        }
    }

    private func envelope(_ t: Double, attack: Double = 0.01, release: Double = 0.3) -> Float {
        if t < attack { return Float(t / attack) }
        let decay = (t - attack) / (1.0 - attack)
        return Float(max(0, pow(1.0 - decay, release > 0 ? 1.0 / release : 3.0)))
    }

    /// Percussive "tock" — fast pitch drop with noise, like ceramic on wood.
    private func knock(hz: Double, duration: Double, volume: Float) -> AVAudioPCMBuffer {
        let count = Int(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
        buffer.frameLength = AVAudioFrameCount(count)
        let data = buffer.floatChannelData![0]
        var phase = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(count)
            // Pitch drops quickly from 3x to 1x base — percussive attack
            let pitchMult = 1.0 + 2.0 * pow(1.0 - t, 3.0)
            let freq = hz * pitchMult
            phase += freq / sampleRate
            // Sharp exponential decay envelope
            let env = Float(pow(1.0 - t, 4.0))
            // Mix triangle wave with noise for woody character
            let tone = sample(.triangle, phase: phase)
            let noise = Float.random(in: -1...1) * Float(pow(1.0 - t, 6.0)) * 0.3
            data[i] = (tone + noise) * env * volume
        }
        return buffer
    }

    private func toneSwoop(fromHz: Double, toHz: Double, duration: Double,
                           wave: Wave, volume: Float) -> AVAudioPCMBuffer {
        let count = Int(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
        buffer.frameLength = AVAudioFrameCount(count)
        let data = buffer.floatChannelData![0]
        var phase = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(count)
            let hz = fromHz + (toHz - fromHz) * t
            phase += hz / sampleRate
            let env = envelope(t, attack: 0.005, release: 0.4)
            data[i] = sample(wave, phase: phase) * env * volume
        }
        return buffer
    }

    private func doubleTone(hz1: Double, hz2: Double, duration: Double,
                            gap: Double, volume: Float) -> AVAudioPCMBuffer {
        let noteFrames = Int(sampleRate * duration)
        let gapFrames = Int(sampleRate * gap)
        let total = noteFrames * 2 + gapFrames
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(total))!
        buffer.frameLength = AVAudioFrameCount(total)
        let data = buffer.floatChannelData![0]
        var phase = 0.0
        for i in 0..<noteFrames {
            let t = Double(i) / Double(noteFrames)
            phase += hz1 / sampleRate
            data[i] = sample(.sine, phase: phase) * envelope(t, attack: 0.005, release: 0.3) * volume
        }
        for i in noteFrames..<(noteFrames + gapFrames) {
            data[i] = 0
        }
        phase = 0
        let offset = noteFrames + gapFrames
        for i in 0..<noteFrames {
            let t = Double(i) / Double(noteFrames)
            phase += hz2 / sampleRate
            data[offset + i] = sample(.sine, phase: phase) * envelope(t, attack: 0.005, release: 0.3) * volume
        }
        return buffer
    }

    private func dyad(hz1: Double, hz2: Double, duration: Double,
                      volume: Float) -> AVAudioPCMBuffer {
        let count = Int(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
        buffer.frameLength = AVAudioFrameCount(count)
        let data = buffer.floatChannelData![0]
        var p1 = 0.0, p2 = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(count)
            p1 += hz1 / sampleRate
            p2 += hz2 / sampleRate
            let env = envelope(t, attack: 0.01, release: 0.4)
            data[i] = (sample(.sine, phase: p1) + sample(.sine, phase: p2)) * 0.5 * env * volume
        }
        return buffer
    }

    private func arpeggio(frequencies: [Double], noteDuration: Double,
                          volume: Float) -> AVAudioPCMBuffer {
        let noteFrames = Int(sampleRate * noteDuration)
        let total = noteFrames * frequencies.count
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(total))!
        buffer.frameLength = AVAudioFrameCount(total)
        let data = buffer.floatChannelData![0]
        for (n, hz) in frequencies.enumerated() {
            var phase = 0.0
            for i in 0..<noteFrames {
                let t = Double(i) / Double(noteFrames)
                phase += hz / sampleRate
                let env = envelope(t, attack: 0.008, release: 0.5)
                data[n * noteFrames + i] = sample(.sine, phase: phase) * env * volume
            }
        }
        return buffer
    }

    // MARK: - Intro Synthesis

    /// Band-passed white noise — pencil-on-paper texture.
    /// Simple single-pole bandpass via per-sample IIR.
    private func pencilDraw(centerHz: Double, duration: Double,
                            volume: Float) -> AVAudioPCMBuffer {
        let count = Int(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
        buffer.frameLength = AVAudioFrameCount(count)
        let data = buffer.floatChannelData![0]
        // Resonant bandpass coefficients
        let bw = centerHz * 0.3 // narrow bandwidth for smooth pen texture
        let r = exp(-.pi * bw / sampleRate)
        let cosFreq = cos(2.0 * .pi * centerHz / sampleRate)
        let a1 = -2.0 * r * cosFreq
        let a2 = r * r
        var y1 = 0.0, y2 = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(count)
            let noise = Double.random(in: -1...1)
            // 2-pole bandpass
            let y0 = noise - a1 * y1 - a2 * y2
            y2 = y1
            y1 = y0
            // Gentle fade in/out
            let env = Float(sin(t * .pi)) * volume
            data[i] = Float(y0) * (1.0 - Float(r)) * env
        }
        return buffer
    }

    /// Low resonant pulse — sub-bass thump with fast decay.
    private func resonantPulse(hz: Double, duration: Double,
                               volume: Float) -> AVAudioPCMBuffer {
        let count = Int(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
        buffer.frameLength = AVAudioFrameCount(count)
        let data = buffer.floatChannelData![0]
        var p1 = 0.0, p2 = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(count)
            p1 += hz / sampleRate
            p2 += (hz * 1.5) / sampleRate  // perfect fifth
            let env = Float(pow(1.0 - t, 2.5))
            let tone = Float(sin(p1 * 2 * .pi)) * 0.7
                     + Float(sin(p2 * 2 * .pi)) * 0.3
            data[i] = tone * env * volume
        }
        return buffer
    }

    /// Pulsing low drone with slow amplitude modulation — warp engine feel.
    private func warpDrone(hz: Double, duration: Double,
                           volume: Float) -> AVAudioPCMBuffer {
        let count = Int(sampleRate * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
        buffer.frameLength = AVAudioFrameCount(count)
        let data = buffer.floatChannelData![0]
        var p1 = 0.0, p2 = 0.0, p3 = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(count)
            // Slowly rising pitch
            let freq = hz * (1.0 + t * 0.3)
            p1 += freq / sampleRate
            p2 += (freq * 1.498) / sampleRate // near-fifth for beating
            p3 += (freq * 2.003) / sampleRate // near-octave
            // Amplitude modulation at ~4 Hz for pulsing
            let lfo = Float(0.6 + 0.4 * sin(t * 4.0 * 2.0 * .pi))
            // Fade in then sustain then fade out
            let fadeIn = Float(min(1.0, t * 4.0))
            let fadeOut = Float(min(1.0, (1.0 - t) * 4.0))
            let env = fadeIn * fadeOut * lfo
            let tone = Float(sin(p1 * 2 * .pi)) * 0.5
                     + Float(sin(p2 * 2 * .pi)) * 0.3
                     + Float(sin(p3 * 2 * .pi)) * 0.2
            data[i] = tone * env * volume
        }
        return buffer
    }
}
