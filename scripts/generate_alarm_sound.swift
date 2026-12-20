import Foundation

let sampleRate = 44_100
let duration = 7.2
let frameCount = Int(Double(sampleRate) * duration)
let frequencies = [523.25, 659.25, 783.99]
let strikes = [0.0, 1.55, 3.1, 4.8]

func appendUInt16(_ value: UInt16, to data: inout Data) {
    var little = value.littleEndian
    withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
}

func appendUInt32(_ value: UInt32, to data: inout Data) {
    var little = value.littleEndian
    withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
}

var samples = Data(capacity: frameCount * 2)
for frame in 0..<frameCount {
    let time = Double(frame) / Double(sampleRate)
    var value = 0.0
    for (strikeIndex, strike) in strikes.enumerated() {
        let elapsed = time - strike
        guard elapsed >= 0, elapsed < 2.15 else { continue }
        let attack = min(1, elapsed / 0.045)
        let release = exp(-2.25 * elapsed)
        let shimmer = 0.72 + 0.28 * exp(-1.3 * elapsed)
        for (toneIndex, frequency) in frequencies.enumerated() {
            let emphasis = toneIndex == strikeIndex % frequencies.count ? 1.0 : 0.5
            value += sin(2 * .pi * frequency * elapsed) * attack * release * shimmer * emphasis
        }
    }
    // Deliberately mastered below full scale: firm, clear, and not startling.
    let clipped = max(-1, min(1, value * 0.105))
    var pcm = Int16(clipped * Double(Int16.max)).littleEndian
    withUnsafeBytes(of: &pcm) { samples.append(contentsOf: $0) }
}

var wav = Data()
wav.append("RIFF".data(using: .ascii)!)
appendUInt32(UInt32(36 + samples.count), to: &wav)
wav.append("WAVE".data(using: .ascii)!)
wav.append("fmt ".data(using: .ascii)!)
appendUInt32(16, to: &wav)
appendUInt16(1, to: &wav)
appendUInt16(1, to: &wav)
appendUInt32(UInt32(sampleRate), to: &wav)
appendUInt32(UInt32(sampleRate * 2), to: &wav)
appendUInt16(2, to: &wav)
appendUInt16(16, to: &wav)
wav.append("data".data(using: .ascii)!)
appendUInt32(UInt32(samples.count), to: &wav)
wav.append(samples)

let destination = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    .appendingPathComponent("DAlly/Resources/DallyAlarm.wav")
try FileManager.default.createDirectory(
    at: destination.deletingLastPathComponent(),
    withIntermediateDirectories: true
)
try wav.write(to: destination, options: .atomic)
print(destination.path)
