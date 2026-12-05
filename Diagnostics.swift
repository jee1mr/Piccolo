import Foundation
import os

final class Diagnostics {
    static let directory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/Piccolo", isDirectory: true)
    static let shared = Diagnostics(directory: directory)
    private let folder: URL
    private let limit: Int
    private let writer = DispatchQueue(label: "Piccolo.log", qos: .utility)
    private let formatter = ISO8601DateFormatter()
    private var handle: FileHandle?
    private var bytes = 0
    private let fallback = Logger(subsystem: "local.flickerview.viewer", category: "diagnostics")

    init(directory: URL, limit: Int = 512 * 1024) {
        folder = directory
        self.limit = limit
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    }

    static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    static func ms(since start: TimeInterval) -> Int { Int((now - start) * 1000) }

    static func residentMiB() -> Int {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.stride)
        let status = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return status == KERN_SUCCESS ? Int(info.resident_size / 1048576) : -1
    }

    func record(_ event: String) {
        let date = Date()
        writer.async {
            let data = Data("\(self.formatter.string(from: date)) pid=\(ProcessInfo.processInfo.processIdentifier) \(event)\n".utf8)
            let file = self.folder.appendingPathComponent("Piccolo.log")
            do {
                if self.handle == nil {
                    try FileManager.default.createDirectory(at: self.folder, withIntermediateDirectories: true)
                    self.bytes = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                }
                if self.bytes + data.count > self.limit {
                    try self.handle?.close()
                    self.handle = nil
                    let old = self.folder.appendingPathComponent("Piccolo.previous.log")
                    if FileManager.default.fileExists(atPath: old.path) { try FileManager.default.removeItem(at: old) }
                    try FileManager.default.moveItem(at: file, to: old)
                    self.bytes = 0
                }
                if self.handle == nil {
                    if !FileManager.default.fileExists(atPath: file.path) { FileManager.default.createFile(atPath: file.path, contents: nil) }
                    self.handle = try FileHandle(forWritingTo: file)
                    try self.handle?.seekToEnd()
                }
                try self.handle?.write(contentsOf: data)
                self.bytes += data.count
            } catch {
                self.handle = nil
                self.fallback.error("Log write failed. Event: \(event, privacy: .public)")
            }
        }
    }

    func flush() { writer.sync {} }
}

// One outstanding ping at a time, including while the main queue is blocked.
final class MainThreadMonitor {
    private let queue = DispatchQueue(label: "Piccolo.responsiveness", qos: .utility)
    private var timer: DispatchSourceTimer?
    private var pending: TimeInterval?
    private var reported = false

    func setActive(_ active: Bool) {
        queue.async {
            if active && self.timer == nil {
                let timer = DispatchSource.makeTimerSource(queue: self.queue)
                timer.schedule(deadline: .now(), repeating: .seconds(1), leeway: .milliseconds(150))
                timer.setEventHandler { [weak self] in self?.tick() }
                self.timer = timer
                timer.resume()
            } else if !active {
                self.timer?.cancel()
                self.timer = nil
                self.pending = nil
                self.reported = false
            }
        }
    }

    private func tick() {
        if let start = pending {
            if !reported && Diagnostics.ms(since: start) >= 1000 {
                reported = true
                Diagnostics.shared.record("main.stall pending_ms=\(Diagnostics.ms(since: start))")
            }
            return
        }
        let start = Diagnostics.now
        pending = start
        DispatchQueue.main.async {
            let delay = Diagnostics.ms(since: start)
            self.queue.async {
                guard self.pending == start else { return }
                if self.reported || delay >= 1000 { Diagnostics.shared.record("main.responsive delay_ms=\(delay)") }
                self.reported = false
                self.pending = nil
            }
        }
    }
}
