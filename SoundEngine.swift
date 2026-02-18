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
}
