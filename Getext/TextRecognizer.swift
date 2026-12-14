import CoreGraphics
import Foundation
import Vision

/// On-device OCR built on Apple's Vision framework. Nothing leaves the Mac.
enum TextRecognizer {
    /// A recognized fragment and its box in Vision's normalized space (origin bottom-left, 0...1).
    struct Fragment: Equatable {
        var text: String
        var box: CGRect
    }

    static let defaultLanguages = ["en-US", "pt-BR"]

    static func recognize(_ image: CGImage, languages: [String] = defaultLanguages) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.automaticallyDetectsLanguage = true
            let supported = (try? request.supportedRecognitionLanguages()) ?? []
            let wanted = languages.filter { supported.contains($0) }
            if !wanted.isEmpty { request.recognitionLanguages = wanted }

            try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])

            let fragments = (request.results ?? []).compactMap { obs -> Fragment? in
                guard let candidate = obs.topCandidates(1).first else { return nil }
                return Fragment(text: candidate.string, box: obs.boundingBox)
            }
            return layout(fragments)
        }.value
    }

    /// Orders fragments top-to-bottom, merges fragments that sit on the same visual line
    /// (left-to-right, space separated) and joins lines with newlines.
    static func layout(_ fragments: [Fragment]) -> String {
        let sorted = fragments
            .filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
            .sorted { $0.box.midY > $1.box.midY }

        var lines: [[Fragment]] = []
        for fragment in sorted {
            if let index = lines.lastIndex(where: { sameLine($0, fragment) }) {
                lines[index].append(fragment)
            } else {
                lines.append([fragment])
            }
        }

        return lines
            .map { $0.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: " ") }
            .joined(separator: "\n")
    }

    private static func sameLine(_ line: [Fragment], _ fragment: Fragment) -> Bool {
        guard let reference = line.first else { return false }
        let a = reference.box, b = fragment.box
        let overlap = min(a.maxY, b.maxY) - max(a.minY, b.minY)
        guard overlap > 0 else { return false }
        // Must overlap vertically by at least half of the shorter box, and not collide horizontally.
        let enoughOverlap = overlap >= 0.5 * min(a.height, b.height)
        let collides = line.contains { $0.box.minX < b.maxX && b.minX < $0.box.maxX }
        return enoughOverlap && !collides
    }
}
