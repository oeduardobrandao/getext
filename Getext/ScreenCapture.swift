import AppKit
import ImageIO

/// Area selection uses macOS's own `screencapture -i`: the native crosshair, works across
/// displays and Retina scales, Esc cancels, Space toggles window picking.
enum ScreenCapture {
    static var hasPermission: Bool { CGPreflightScreenCaptureAccess() }

    @discardableResult
    static func requestPermission() -> Bool { CGRequestScreenCaptureAccess() }

    static func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Lets the user drag out a region. Returns nil if they cancel.
    static func selectArea() async -> CGImage? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("getext-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: url) }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        // -i interactive selection, -x no shutter sound, -o no window shadow when picking a window.
        process.arguments = ["-i", "-x", "-o", url.path]

        let launched: Bool = await withCheckedContinuation { continuation in
            process.terminationHandler = { _ in continuation.resume(returning: true) }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(returning: false)
            }
        }
        guard launched else { return nil }
        return loadImage(at: url)
    }

    /// Reads the file fully into memory first, so the image stays valid after the temp file is deleted.
    static func loadImage(at url: URL) -> CGImage? {
        guard let data = try? Data(contentsOf: url),
              let source = CGImageSourceCreateWithData(data as CFData, nil)
        else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }
}
