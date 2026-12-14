import AppKit
import XCTest

final class TextRecognizerTests: XCTestCase {
    private typealias F = TextRecognizer.Fragment

    func testLayoutOrdersTopToBottomAndMergesSameLine() {
        let fragments = [
            F(text: "bottom", box: CGRect(x: 0.1, y: 0.1, width: 0.3, height: 0.1)),
            F(text: "right", box: CGRect(x: 0.6, y: 0.71, width: 0.3, height: 0.1)),
            F(text: "left", box: CGRect(x: 0.1, y: 0.7, width: 0.3, height: 0.1)),
        ]
        XCTAssertEqual(TextRecognizer.layout(fragments), "left right\nbottom")
    }

    func testLayoutKeepsHorizontallyOverlappingFragmentsOnSeparateLines() {
        let fragments = [
            F(text: "one", box: CGRect(x: 0.1, y: 0.50, width: 0.5, height: 0.1)),
            F(text: "two", box: CGRect(x: 0.2, y: 0.46, width: 0.5, height: 0.1)),
        ]
        XCTAssertEqual(TextRecognizer.layout(fragments), "one\ntwo")
    }

    func testRecognizesRenderedText() async throws {
        let image = try XCTUnwrap(render(["Getext reads 2048 words", "Olá, coração!"]))
        let text = try await TextRecognizer.recognize(image)
        let lines = text.components(separatedBy: "\n")
        XCTAssertEqual(lines.count, 2, "got: \(text)")
        XCTAssertTrue(lines[0].contains("Getext reads 2048 words"), "got: \(text)")
        XCTAssertTrue(lines[1].contains("Olá, coração"), "got: \(text)")
    }

    func testBlankImageYieldsEmptyText() async throws {
        let image = try XCTUnwrap(render([]))
        let text = try await TextRecognizer.recognize(image)
        XCTAssertEqual(text, "")
    }

    private func render(_ lines: [String]) -> CGImage? {
        let size = CGSize(width: 900, height: 240)
        guard let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.setFillColor(.white)
        ctx.fill(CGRect(origin: .zero, size: size))
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 44), .foregroundColor: NSColor.black]
        for (i, line) in lines.enumerated() {
            (line as NSString).draw(at: CGPoint(x: 30, y: size.height - 90 - CGFloat(i) * 90), withAttributes: attrs)
        }
        NSGraphicsContext.current = nil
        return ctx.makeImage()
    }
}

final class ScreenCaptureLoadTests: XCTestCase {
    func testImageSurvivesDeletingTheFileBeforeOCR() async throws {
        let size = CGSize(width: 700, height: 120)
        let ctx = try XCTUnwrap(CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                          bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.setFillColor(.white); ctx.fill(CGRect(origin: .zero, size: size))
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        ("Temporary file text" as NSString).draw(at: CGPoint(x: 30, y: 35),
            withAttributes: [.font: NSFont.systemFont(ofSize: 44), .foregroundColor: NSColor.black])
        NSGraphicsContext.current = nil
        let png = try XCTUnwrap(NSBitmapImageRep(cgImage: try XCTUnwrap(ctx.makeImage())).representation(using: .png, properties: [:]))

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("getext-test-\(UUID()).png")
        try png.write(to: url)
        let image = try XCTUnwrap(ScreenCapture.loadImage(at: url))
        try FileManager.default.removeItem(at: url)

        let text = try await TextRecognizer.recognize(image)
        XCTAssertTrue(text.contains("Temporary file text"), "got: \(text)")
    }
}

final class WidgetPlacementTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
    private let size = CGSize(width: 300, height: 200)

    func testBelowRightOfCursorByDefault() {
        let f = WidgetPlacement.frame(size: size, cursor: CGPoint(x: 100, y: 500), visible: screen)
        XCTAssertEqual(f.origin, CGPoint(x: 110, y: 290))
    }

    func testFlipsLeftNearRightEdge() {
        let f = WidgetPlacement.frame(size: size, cursor: CGPoint(x: 900, y: 500), visible: screen)
        XCTAssertEqual(f.maxX, 890)
    }

    func testFlipsAboveNearBottomEdge() {
        let f = WidgetPlacement.frame(size: size, cursor: CGPoint(x: 100, y: 50), visible: screen)
        XCTAssertEqual(f.minY, 60)
    }

    func testStaysOnSecondaryScreenWithNegativeOrigin() {
        let left = CGRect(x: -1200, y: 100, width: 1200, height: 700)
        let f = WidgetPlacement.frame(size: size, cursor: CGPoint(x: -5, y: 790), visible: left)
        XCTAssertTrue(left.contains(f), "\(f)")
    }
}
