import Foundation

/// Thread-safe accumulator for 16-bit signed linear PCM audio (24 kHz mono by default).
public final class PCMBufferAccumulator: @unchecked Sendable {
    private let lock = NSLock()
    private var storage = Data()
    public private(set) var sampleRate: Double = 24_000
    public private(set) var channels: Int = 1

    public init() {}

    public func reset(sampleRate: Double = 24_000, channels: Int = 1) {
        lock.lock()
        defer { lock.unlock() }
        storage.removeAll(keepingCapacity: false)
        self.sampleRate = sampleRate
        self.channels = channels
    }

    public func append(_ chunk: PCMChunk) {
        lock.lock()
        defer { lock.unlock() }
        if storage.isEmpty {
            self.sampleRate = chunk.sampleRate
            self.channels = chunk.channels
        }
        storage.append(chunk.data)
    }

    public var isEmpty: Bool {
        lock.lock()
        defer { lock.unlock() }
        return storage.isEmpty
    }

    public var byteCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return storage.count
    }

    public var totalDuration: TimeInterval {
        lock.lock()
        defer { lock.unlock() }
        let bytesPerSecond = sampleRate * Double(channels) * 2.0
        guard bytesPerSecond > 0 else { return 0 }
        return Double(storage.count) / bytesPerSecond
    }

    public func snapshot() -> (data: Data, sampleRate: Double, channels: Int) {
        lock.lock()
        defer { lock.unlock() }
        return (storage, sampleRate, channels)
    }

    public func slice(fromTime seconds: TimeInterval) -> (data: Data, sampleRate: Double, channels: Int) {
        lock.lock()
        defer { lock.unlock() }
        let frameSize = max(1, channels * 2)
        let clamped = max(0, seconds)
        let targetFrame = Int(clamped * sampleRate)
        let byteOffset = min(storage.count, targetFrame * frameSize)
        let alignedOffset = byteOffset - (byteOffset % frameSize)
        return (storage.subdata(in: alignedOffset..<storage.count), sampleRate, channels)
    }
}
