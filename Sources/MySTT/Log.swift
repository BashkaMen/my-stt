import Foundation

enum Log {
    private static let queue = DispatchQueue(label: "mystt.log")
    private static let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("MySTT/logs")
    private static let timeFormatter = formatter("HH:mm:ss.SSS")
    private static let dayFormatter = formatter("yyyy-MM-dd")

    static func write(_ message: String) {
        let now = Date()
        let line = Data((timeFormatter.string(from: now) + " " + message.replacingOccurrences(of: "\n", with: " ⏎ ") + "\n").utf8)
        let url = file(for: now)
        queue.async {
            guard let handle = try? FileHandle(forWritingTo: url) else {
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                FileManager.default.createFile(atPath: url.path, contents: line)
                return
            }
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: line)
        }
    }

    static func removeOld(in folders: [URL]) {
        let now = Date()
        let oldest = dayFormatter.string(from: Calendar.current.date(byAdding: .day, value: -30, to: now) ?? now)
        queue.async {
            let files = folders.flatMap { (try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil)) ?? [] }
            for file in files where file.lastPathComponent < oldest {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }

    static func milliseconds(since start: Date) -> Int {
        Int(Date().timeIntervalSince(start) * 1000)
    }

    private static func file(for date: Date) -> URL {
        folder.appendingPathComponent(dayFormatter.string(from: date) + ".log")
    }

    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = format
        return formatter
    }
}
