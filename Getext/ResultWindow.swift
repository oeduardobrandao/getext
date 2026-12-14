import AppKit
import SwiftUI

/// A small floating card next to the cursor with the recognized text.
/// It doesn't activate Getext, so the app you were in keeps focus. Click elsewhere or press Esc to dismiss.
@MainActor
final class ResultWidget: NSObject, NSWindowDelegate {
    private static var current: ResultWidget?

    private let panel: WidgetPanel
    private let model: CardModel

    static func show(text: String, copied: Bool, at point: NSPoint? = nil) {
        current?.panel.close()
        current = ResultWidget(text: text, copied: copied, cursor: point ?? NSEvent.mouseLocation)
    }

    private init(text: String, copied: Bool, cursor: NSPoint) {
        let size = Metrics.panelSize(for: text)
        let screen = NSScreen.screens.first { NSMouseInRect(cursor, $0.frame, false) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? CGRect(origin: .zero, size: CGSize(width: 1440, height: 900))

        model = CardModel(text: text, copied: copied)
        panel = WidgetPanel(
            contentRect: WidgetPlacement.frame(size: size, cursor: cursor, visible: visible),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        super.init()

        panel.isFloatingPanel = true
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.delegate = self
        panel.onCopyAndClose = { [weak model, weak panel] in
            model?.copyAll()
            panel?.close()
        }

        let hosting = NSHostingView(rootView: WidgetView(model: model, isEmpty: text.isEmpty) { [weak panel] in
            panel?.close()
        })
        hosting.frame = CGRect(origin: .zero, size: size)
        panel.contentView = hosting

        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 1
        }

        if text.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak panel] in panel?.close() }
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        panel.close()
    }

    func windowWillClose(_ notification: Notification) {
        if ResultWidget.current === self { ResultWidget.current = nil }
    }
}

@MainActor
private final class CardModel: ObservableObject {
    @Published var text: String
    @Published var copied: Bool

    init(text: String, copied: Bool) {
        self.text = text
        self.copied = copied
    }

    func copyAll() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        withAnimation { copied = true }
    }
}

private final class WidgetPanel: NSPanel {
    var onCopyAndClose: (() -> Void)?

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) { close() }

    /// Esc closes the card. (Inside a text view Esc would otherwise open the autocomplete list.)
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 53 {
            close()
            return
        }
        super.sendEvent(event)
    }

    /// Getext isn't the active app and has no visible menu, so edit shortcuts are routed here.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let key = event.charactersIgnoringModifiers?.lowercased()
        if flags == .command {
            switch key {
            case "c": return NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: self)
            case "x": return NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: self)
            case "v": return NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: self)
            case "a": return NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: self)
            case "z": return NSApp.sendAction(Selector(("undo:")), to: nil, from: self)
            case "w": close(); return true
            case "\r": onCopyAndClose?(); return true
            default: break
            }
        }
        if flags == [.command, .shift], key == "z" {
            return NSApp.sendAction(Selector(("redo:")), to: nil, from: self)
        }
        return super.performKeyEquivalent(with: event)
    }
}

private enum Metrics {
    static let font = NSFont.systemFont(ofSize: 13)
    static let padding: CGFloat = 12
    static let footerHeight: CGFloat = 26
    static let minTextWidth: CGFloat = 150
    static let maxTextWidth: CGFloat = 340
    static let maxTextHeight: CGFloat = 240

    static func textSize(for text: String) -> CGSize {
        let storage = NSTextStorage(string: text, attributes: [.font: font])
        let container = NSTextContainer(size: CGSize(width: maxTextWidth, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        let layout = NSLayoutManager()
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
        layout.ensureLayout(for: container)
        let used = layout.usedRect(for: container)
        return CGSize(width: min(max(ceil(used.width) + 2, minTextWidth), maxTextWidth),
                      height: min(ceil(used.height) + 2, maxTextHeight))
    }

    static func panelSize(for text: String) -> CGSize {
        guard !text.isEmpty else { return CGSize(width: 170, height: 40) }
        let textSize = textSize(for: text)
        return CGSize(width: textSize.width + padding * 2,
                      height: textSize.height + padding + footerHeight)
    }
}

private struct WidgetView: View {
    @ObservedObject var model: CardModel
    let isEmpty: Bool
    let onClose: () -> Void

    var body: some View {
        Group {
            if isEmpty {
                Label("No text found", systemImage: "text.magnifyingglass")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 0) {
                    EditableText(text: $model.text)
                        .padding([.top, .horizontal], Metrics.padding)
                    HStack(spacing: 10) {
                        if model.copied {
                            Label("Copied", systemImage: "checkmark")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .transition(.opacity)
                        }
                        Spacer()
                        HoverIconButton(systemName: "doc.on.doc", help: "Copy all (⌘↩ copies and closes)") {
                            model.copyAll()
                        }
                        .disabled(model.text.isEmpty)
                        HoverIconButton(systemName: "xmark", help: "Close (Esc)", action: onClose)
                    }
                    .foregroundStyle(.secondary)
                    .font(.system(size: 11, weight: .medium))
                    .padding(.horizontal, Metrics.padding)
                    .frame(height: Metrics.footerHeight)
                }
                .onChange(of: model.text) { withAnimation { model.copied = false } }
            }
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.separator, lineWidth: 0.5))
    }
}

/// Icon button that lifts on hover (soft background, full-strength icon, slight grow) and dips when pressed.
private struct HoverIconButton: View {
    let systemName: String
    let help: String
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .frame(width: 24, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(HoverIconStyle(hovering: hovering))
        .onHover { hovering = $0 }
        .help(help)
    }
}

private struct HoverIconStyle: ButtonStyle {
    let hovering: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(hovering ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(.primary.opacity(configuration.isPressed ? 0.16 : hovering ? 0.08 : 0))
            )
            .scaleEffect(configuration.isPressed ? 0.9 : hovering ? 1.08 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: hovering)
            .animation(.spring(response: 0.15, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Plain-text NSTextView: click to edit, drag to select, ⌘Z to undo, right-click for Look Up / Translate.
private struct EditableText: NSViewRepresentable {
    @Binding var text: String

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.borderType = .noBorder

        let textView = scroll.documentView as! NSTextView
        textView.string = text
        textView.font = Metrics.font
        textView.textColor = .labelColor
        textView.isEditable = true
        textView.isSelectable = true
        textView.isRichText = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.insertionPointColor = .controlAccentColor
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        // Keep the recognized text as-is; no autocorrect or smart punctuation rewriting it.
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.delegate = context.coordinator
        return scroll
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        guard let textView = nsView.documentView as? NSTextView, textView.string != text else { return }
        textView.string = text
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        private let text: Binding<String>
        init(text: Binding<String>) { self.text = text }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
        }
    }
}
