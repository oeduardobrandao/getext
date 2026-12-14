import Foundation

/// Where the result widget goes: just below-right of the cursor, flipped left/up when it would
/// run off the screen, and always kept inside the screen's visible area (AppKit coordinates).
enum WidgetPlacement {
    static let gap: CGFloat = 10

    static func frame(size: CGSize, cursor: CGPoint, visible: CGRect) -> CGRect {
        var x = cursor.x + gap
        if x + size.width > visible.maxX { x = cursor.x - gap - size.width }
        x = min(max(x, visible.minX), visible.maxX - size.width)

        var y = cursor.y - gap - size.height
        if y < visible.minY { y = cursor.y + gap }
        y = min(max(y, visible.minY), visible.maxY - size.height)

        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }
}
