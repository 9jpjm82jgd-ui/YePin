import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// A zero preference means UIKit controls the height. Never turn a measured
/// height back into a constraint as part of layout.
struct KeyboardHeight {
    static let presets = [0, 238, 250]
    static let manualRange = 210...270
    let value: Int

    init(saved: Int?, rounded: Bool = false) {
        let choice = saved ?? (rounded ? 238 : 0)
        value = Self.manualRange.contains(choice) ? choice : 0
    }

    func request(compact: Bool, phone: Bool) -> CGFloat? {
        guard phone, !compact, value != 0 else { return nil }
        return CGFloat(value)
    }
}

enum KeyboardPage {
    case pinyin, numbers, symbols

    func destination(_ key: String) -> KeyboardPage? {
        switch key {
        case "123": return .numbers
        case "#+=": return .symbols
        case "拼音": return .pinyin
        default: return nil
        }
    }

    func rows(globe: Bool) -> [[String]] {
        let lines: [String]
        let left: String
        switch self {
        case .pinyin:
            lines = ["qwrxymteuo", "fshnglkia", "czjdbpv"]
            left = "⇧"
        case .numbers:
            lines = ["1234567890", "-/：；（）¥@“”", "。，、？！."]
            left = "#+="
        case .symbols:
            lines = ["[]{}#%^*+=", "_\\|~<>$&·…", "。，、？！."]
            left = "123"
        }
        var keys = lines.map { $0.map { String($0) } }
        keys[2] = [left] + keys[2] + ["⌫"]
        var bottom = [self == .pinyin ? "123" : "拼音", "空格", "，", "↵"]
        if globe { bottom.insert("地球", at: 1) }
        return keys + [bottom]
    }

    func column(_ j: Int, row: Int, count: Int, width w: CGFloat) -> (x: CGFloat, width: CGFloat) {
        let scale = min(1.08, w / 402)
        let inset = 6.67 * scale
        let gutter = 6 * scale
        let pitch = (w - 2 * inset + gutter) / 10
        if row == 3 {
            let stops: [CGFloat] = count == 4
                ? [0, 49.33, 246.67, 296, 402]
                : [0, 49.33, 98.67, 246.67, 296, 402]
            let x = inset + stops[j] / 402 * w
            return (x, j == count-1 ? w-inset-x : (stops[j+1]-stops[j]) / 402 * w - gutter)
        }
        if row == 2 {
            let side = pitch * 1.30 - gutter
            if j == 0 || j == count-1 {
                return (j == 0 ? inset : w-inset-side, side)
            }
            let step = self == .pinyin ? pitch : 1.2 * pitch
            let start = (w - (CGFloat(count-2) * step - gutter)) / 2
            return (start + CGFloat(j-1) * step, step - gutter)
        }
        let offset = CGFloat(10-count) / 2
        return (inset + (CGFloat(j) + offset) * pitch, pitch - gutter)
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
    private let bottomAdjustment: CGFloat
    var highlightY: CGFloat { max(0, center - highlight / 2) }
    var dividerY: CGFloat { max(0, center - divider / 2) }

    init(height: CGFloat, compact: Bool, rounded: Bool) {
        let h = max(100, height)
        let minimum: CGFloat = compact ? 34 : (rounded ? 33 : 42)
        let maximum: CGFloat = compact ? 41 : 53
        let nominalGrid: CGFloat = compact ? 154 : 201
        header = min(h * 0.26, max(minimum, min(maximum, h - nominalGrid)))
        // The host owns the top margin. Keep the label fully visible and
        // clamp the decoration separately so it cannot push the text down.
        center = rounded && !compact ? max(12, header - 26.5) : header / 2
        highlight = min(37, header - 3, center + 17)
        divider = min(34, header - 2, center + 17)

        let grid = h - header
        let preferredGap: CGFloat = compact ? 5 : 11
        let preferredKey: CGFloat = compact ? 35 : 43
        let minimumGap: CGFloat = compact ? 4 : 8
        let normalGap = min(grid * 0.055, preferredGap, max(minimumGap, (grid - 4 * preferredKey) / 3))
        key = (grid - 3 * normalGap) / 4
        // At a grid height of 201 pt the last key ends 4 pt above the reference edge.
        // Keep the first three rows at 54 pt pitch. Share the remaining
        // shortfall between the last gap and last cap, within our own bounds.
        let deficit = rounded && !compact ? max(0, min(205-grid, grid-197)) : 0
        bottomAdjustment = deficit / 2
        gap = normalGap + deficit / 3
    }

    func row(_ index: Int, scale: CGFloat) -> (y: CGFloat, height: CGFloat) {
        let adjustment = index == 3 ? bottomAdjustment : 0
        let y = header + CGFloat(index) * pitch - adjustment
        let start = (y * scale).rounded()
        return (start / scale, ((y + key - adjustment) * scale).rounded() / scale - start / scale)
    }

    // Neighbours share one boundary at the middle of the visible gap.
    // Use snapped cap frames so no rounding error leaves a dead strip.
    static func hitFrames(_ caps: [[CGRect]], width: CGFloat, height: CGFloat) -> [[CGRect]] {
        return caps.enumerated().map { i, row in
            let top = i == 0 ? row[0].minY : (caps[i-1][0].maxY + row[0].minY) / 2
            let bottom = i+1 == caps.count ? height : (row[0].maxY + caps[i+1][0].minY) / 2
            return row.enumerated().map { j, cap in
                let left = j == 0 ? 0 : (row[j-1].maxX + cap.minX) / 2
                let right = j+1 == row.count ? width : (cap.maxX + row[j+1].minX) / 2
                return CGRect(x: left, y: top, width: right-left, height: bottom-top)
            }
        }
    }

    // Choose by upper boundaries only. Adjacent fractional frames can differ
    // by an ulp after conversion to local coordinates.
    static func hitIndex(_ point: CGPoint, in cells: [[CGRect]]) -> (row: Int, column: Int)? {
        guard let first = cells.first?.first, let last = cells.last?.last,
              point.x >= 0, point.y >= first.minY,
              point.y < last.maxY else { return nil }
        guard let r = cells.firstIndex(where: { point.y < ($0.first?.maxY ?? 0) }),
              let c = cells[r].firstIndex(where: { point.x < $0.maxX }) else { return nil }
        return (r, c)
    }

    func actionFrame(width: CGFloat, expanded: Bool, available: CGFloat) -> CGRect {
        let target = min(width / 3, 46)
        return CGRect(x: width-target, y: 0, width: target,
                      height: expanded ? available : header)
    }
}
