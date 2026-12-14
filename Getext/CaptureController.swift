import AppKit
import SwiftUI

@MainActor
final class CaptureController: ObservableObject {
    static let shared = CaptureController()

    @Published private(set) var isCapturing = false
    @Published private(set) var hotKeyRegistered = false
    @Published private(set) var hasLastResult = false

    private var hotKey: HotKey?
    private var lastText: String?

    static let autoCopyKey = "autoCopy"

    func registerHotKey() {
        hotKey = nil
        let shortcut = CaptureShortcut.current
        hotKey = HotKey(keyCode: shortcut.keyCode, modifiers: shortcut.carbonModifiers) {
            Task { @MainActor in await CaptureController.shared.capture() }
        }
        hotKeyRegistered = hotKey != nil
        NSLog("Getext hotkey \(shortcut.label) registered: \(hotKeyRegistered)")
    }

    /// Select an area, OCR it, show the result. Returns the recognized text (nil if cancelled).
    @discardableResult
    func capture() async -> String? {
        guard !isCapturing else { return nil }
        guard ScreenCapture.hasPermission else {
            askForPermission()
            return nil
        }

        isCapturing = true
        defer { isCapturing = false }

        guard let image = await ScreenCapture.selectArea() else { return nil }

        let text: String
        do {
            text = try await TextRecognizer.recognize(image)
        } catch {
            NSLog("Getext OCR failed: \(error)")
            text = ""
        }

        let autoCopy = UserDefaults.standard.object(forKey: Self.autoCopyKey) as? Bool ?? true
        if autoCopy && !text.isEmpty {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        }

        lastText = text
        hasLastResult = true
        ResultWidget.show(text: text, copied: autoCopy && !text.isEmpty)
        return text
    }

    func showLastResult() {
        guard let lastText else { return }
        ResultWidget.show(text: lastText, copied: false)
    }

    private func askForPermission() {
        ScreenCapture.requestPermission() // adds Getext to the list in System Settings
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Getext needs Screen Recording access"
        alert.informativeText = """
        Turn on Getext in System Settings › Privacy & Security › Screen & System Audio Recording, \
        then quit and reopen Getext. Captured images are read on this Mac and never uploaded.
        """
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn {
            ScreenCapture.openPrivacySettings()
        }
    }
}
