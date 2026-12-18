import CSttCore
import Foundation

struct EngineError: Error, CustomStringConvertible {
    let description: String
}

final class Engine {
    private let handle: OpaquePointer

    init(asr: URL, vad: URL) throws {
        var error: UnsafeMutablePointer<CChar>?
        guard let handle = init_engine(asr.path, vad.path, Self.performanceCores(), &error) else {
            defer { free_string(error) }
            throw EngineError(description: error.map { String(cString: $0) } ?? "unknown error")
        }
        self.handle = handle
    }

    deinit {
        free_engine(handle)
    }

    func transcribe(_ samples: [Float], languages: String) -> String {
        guard let text = samples.withUnsafeBufferPointer({ transcribe_audio(handle, $0.baseAddress, $0.count, languages) }) else { return "" }
        defer { free_string(text) }
        return String(cString: text)
    }

    private static func performanceCores() -> UInt32 {
        var cores: UInt32 = 1
        var size = MemoryLayout<UInt32>.size
        sysctlbyname("hw.perflevel0.physicalcpu", &cores, &size, nil, 0)
        return cores
    }
}
