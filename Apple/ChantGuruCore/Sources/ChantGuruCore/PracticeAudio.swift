#if canImport(AVFoundation)
import AVFoundation
import Foundation

/// Build one bounded practice clip in memory. AVAudioPlayer reaches natural
/// EOF at the boundary, independent of how frequently SwiftUI polls progress.
public enum PracticeAudio {
    public static func wave(source: URL, startMs: Int, endMs: Int) throws -> Data {
        let file = try AVAudioFile(forReading: source, commonFormat: .pcmFormatInt16, interleaved: true)
        let format = file.processingFormat
        guard (format.sampleRate == 44100 && format.channelCount == 2) || (format.sampleRate == 24000 && format.channelCount == 1),
              startMs >= 0, endMs > startMs, endMs - startMs <= 90000 else {
            throw CandidateError.invalid("Unexpected practice recording format or interval")
        }
        let first = AVAudioFramePosition((Double(startMs) * format.sampleRate / 1000).rounded())
        let last = AVAudioFramePosition((Double(endMs) * format.sampleRate / 1000).rounded())
        let count = AVAudioFrameCount(last - first)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count) else {
            throw CandidateError.invalid("Cannot allocate the practice clip")
        }
        file.framePosition = first
        try file.read(into: buffer, frameCount: count)
        guard buffer.frameLength > 0, let samples = buffer.int16ChannelData,
              count - buffer.frameLength <= AVAudioFrameCount(ceil(format.sampleRate / 1000)) else {
            throw CandidateError.invalid("Recording ended before the expected phrase")
        }
        let channels = UInt16(format.channelCount)
        let rate = UInt32(format.sampleRate)
        let stride = channels * 2
        let bytes = Int(buffer.frameLength) * Int(stride)
        var data = Data(capacity: 44 + bytes)
        func put<T: FixedWidthInteger>(_ value: T) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }
        data.append(Data("RIFF".utf8))
        put(UInt32(bytes + 36))
        data.append(Data("WAVEfmt ".utf8))
        put(UInt32(16))
        put(UInt16(1))
        put(channels)
        put(rate)
        put(rate * UInt32(stride))
        put(stride)
        put(UInt16(16))
        data.append(Data("data".utf8))
        put(UInt32(bytes))
        data.append(Data(bytes: samples[0], count: bytes))
        return data
    }
}
#endif
