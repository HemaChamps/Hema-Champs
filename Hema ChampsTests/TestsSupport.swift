import Foundation

enum TestsSupport {
    static func withTempDB(_ body: (String) throws -> Void) rethrows {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let url = dir.appendingPathComponent("hema_champs_tests_\(UUID().uuidString).db")
        defer {
            try? FileManager.default.removeItem(at: url)
        }
        try body(url.path)
    }
}
