import AppIntents
import AppKit
import ServiceManagement
import SwiftUI

@main
struct GetextApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var controller = CaptureController.shared
    @AppStorage(CaptureShortcut.storageKey) private var shortcut: CaptureShortcut = .default

    var body: some Scene {
        MenuBarExtra("Getext", systemImage: "text.viewfinder") {
            Button("Capture Text (\(shortcut.label))") {
                Task { await controller.capture() }
            }
            .disabled(controller.isCapturing)
            Button("Show Last Result") { controller.showLastResult() }
                .disabled(!controller.hasLastResult)
            Divider()
            SettingsButton()
            Button("Quit Getext") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }

        Settings {
            SettingsView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Synchronous, so a capture queued by a launch URL can't delay registration behind its permission alert.
        MainActor.assumeIsolated { CaptureController.shared.registerHotKey() }

        #if DEBUG
        // README screenshots: `Getext --demo-image crop.png --demo-at x,y` runs real OCR on an image
        // and shows the card at a fixed point (AppKit screen coordinates).
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--demo-image"), i + 1 < args.count,
           let image = ScreenCapture.loadImage(at: URL(fileURLWithPath: args[i + 1])) {
            var point: NSPoint?
            if let j = args.firstIndex(of: "--demo-at"), j + 1 < args.count {
                let xy = args[j + 1].split(separator: ",").compactMap { Double($0) }
                if xy.count == 2 { point = NSPoint(x: xy[0], y: xy[1]) }
            }
            Task { @MainActor in
                let text = (try? await TextRecognizer.recognize(image)) ?? ""
                ResultWidget.show(text: text, copied: true, at: point)
            }
        }
        #endif

        // `open -a Getext --args --enable-login-item` turns on "Open at login" without opening Settings.
        if CommandLine.arguments.contains("--enable-login-item") {
            do {
                try SMAppService.mainApp.register()
                NSLog("Getext login item status: \(SMAppService.mainApp.status.rawValue)")
            } catch {
                NSLog("Getext login item registration failed: \(error)")
            }
        }
    }

    /// getext://capture — handy for Raycast, Alfred, Stream Deck, etc.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard urls.contains(where: { $0.host == "capture" }) else { return }
        Task { @MainActor in await CaptureController.shared.capture() }
    }
}

private struct SettingsButton: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("Settings…") {
            NSApp.activate(ignoringOtherApps: true)
            openSettings()
        }
        .keyboardShortcut(",")
    }
}

struct SettingsView: View {
    @ObservedObject private var controller = CaptureController.shared
    @AppStorage(CaptureShortcut.storageKey) private var shortcut: CaptureShortcut = .default
    @AppStorage(CaptureController.autoCopyKey) private var autoCopy = true
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var hasPermission = ScreenCapture.hasPermission

    var body: some View {
        Form {
            Section {
                Picker("Capture shortcut", selection: $shortcut) {
                    ForEach(CaptureShortcut.allCases) { Text($0.label).tag($0) }
                }
                .onChange(of: shortcut) { controller.registerHotKey() }
                if !controller.hotKeyRegistered {
                    Text("That shortcut is taken by another app. Pick a different one.")
                        .foregroundStyle(.red)
                        .font(.caption)
                }
                Toggle("Copy recognized text to the clipboard automatically", isOn: $autoCopy)
                Toggle("Open at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { setLaunchAtLogin(launchAtLogin) }
            }
            Section("Permissions") {
                LabeledContent("Screen Recording") {
                    if hasPermission {
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Open System Settings") {
                            ScreenCapture.requestPermission()
                            ScreenCapture.openPrivacySettings()
                        }
                    }
                }
                Text("Text recognition runs entirely on this Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            hasPermission = ScreenCapture.hasPermission
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Getext launch-at-login change failed: \(error)")
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

/// Exposed to the Shortcuts app: run it from a shortcut and get the recognized text back.
struct CaptureTextIntent: AppIntent {
    static var title: LocalizedStringResource = "Capture Text from Screen"
    static var description = IntentDescription("Select an area of the screen and return the text in it, recognized on-device.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let text = await CaptureController.shared.capture() ?? ""
        return .result(value: text)
    }
}

struct GetextShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CaptureTextIntent(),
                    phrases: ["Capture text with \(.applicationName)"],
                    shortTitle: "Capture Text",
                    systemImageName: "text.viewfinder")
    }
}
