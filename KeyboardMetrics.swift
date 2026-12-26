import Foundation

/// A zero preference means UIKit controls the height. Never turn a measured
/// height back into a constraint as part of layout.
struct KeyboardHeight {
    static let presets = [0, 238, 250]
    static let manualRange = 210...270
    let value: Int

    init(saved: Int) {
        value = Self.manualRange.contains(saved) ? saved : 0
    }

    func request(compact: Bool, phone: Bool) -> CGFloat? {
        guard phone, !compact, value != 0 else { return nil }
        return CGFloat(value)
    }
}

/// Work exclusively in extension-local points. The host's extra space above
/// or below the extension is not a safe-area inset to subtract a second time.
struct KeyboardMetrics {
    let header: CGFloat
    let highlight: CGFloat
    let divider: CGFloat
    let center: CGFloat
    let key: CGFloat
    let gap: CGFloat
    var pitch: CGFloat { key + gap }

    init(height: CGFloat, compact: Bool, rounded: Bool) {
        let h = max(100, height)
        let minimum: CGFloat = compact ? 30 : (rounded ? 33 : 42)
        let maximum: CGFloat = compact ? 41 : 53
        let nominalGrid: CGFloat = compact ? 154 : 201
        // When the host provides more room, restore the candidate strip first.
        // Short layouts share the loss across the inter-row gaps and keycaps.
        header = min(h * 0.26, max(minimum, min(maximum, h - nominalGrid)))
        highlight = min(37, header - 3)
        divider = min(34, header - 2)
        // Align the text, chevron and highlight, keeping the whole area hittable.
        center = rounded && !compact ? max(divider / 2, highlight / 2, header - 26.5) : header / 2
        let grid = h - header
        let preferredGap: CGFloat = compact ? 5 : 11
        let preferredKey: CGFloat = compact ? 35 : 43
        let minimumGap: CGFloat = compact ? 4 : 8
        gap = min(grid * 0.055, preferredGap, max(minimumGap, (grid - 4 * preferredKey) / 3))
        key = (grid - 3 * gap) / 4
    }

    func row(_ index: Int, scale: CGFloat) -> (y: CGFloat, height: CGFloat) {
        let y = header + CGFloat(index) * pitch
        let start = (y * scale).rounded()
        return (start / scale, ((y + key) * scale).rounded() / scale - start / scale)
    }
}
