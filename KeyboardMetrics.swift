import Foundation

/// Heights in points inside the keyboard extension. The host draws the system footer.
struct KeyboardMetrics {
    static func request(compact: Bool, rounded: Bool, adjustment: Int) -> CGFloat {
        if compact { return 190 }
        // On the reference phone the host draws a 17 pt strip above this view.
        // A 33 px difference at 3x is 11 pt, so 226 + 11 = 237.
        return (rounded ? 237 : 254) + CGFloat(min(12, max(-12, adjustment)))
    }

    let header: CGFloat
    let highlight: CGFloat
    let divider: CGFloat
    let key: CGFloat
    let gap: CGFloat
    var pitch: CGFloat { key + gap }

    init(height: CGFloat, compact: Bool, rounded: Bool) {
        // Use actual bounds, never the requested height, to place controls.
        let h = max(100, height)
        let target: CGFloat = compact ? 36 : (rounded ? 36 : 53)
        let minimum: CGFloat = compact ? 30 : (rounded ? 33 : 42)
        let nominalGrid: CGFloat = compact ? 154 : 201
        let room = h - nominalGrid
        let desired = room < target ? max(minimum, room) : min(target+5, room)
        header = min(desired, h * 0.26)
        highlight = min(37, header - 3)
        divider = min(34, header - 2)
        let grid = h - header
        let preferredGap: CGFloat = compact ? 5 : 11
        gap = min(preferredGap, grid * (compact ? 0.033 : 0.052))
        key = (grid - 3 * gap) / 4
    }

    func row(_ index: Int, scale: CGFloat) -> (y: CGFloat, height: CGFloat) {
        let y = header + CGFloat(index) * pitch
        let start = (y * scale).rounded()
        return (start / scale, ((y + key) * scale).rounded() / scale - start / scale)
    }
}
