import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

@main
enum GeometryChecks {
    static func main() {
        // A nil request must remove the constraint, including after a manual
        // setting, an orientation change or an invalid stored preference.
        for saved in [-1, 0, 209, 271, 999] {
            precondition(KeyboardHeight(saved: saved).request(compact: false, phone: true) == nil)
        }
        for saved in KeyboardHeight.manualRange {
            let mode = KeyboardHeight(saved: saved)
            precondition(mode.request(compact: false, phone: true) == CGFloat(saved))
            precondition(mode.request(compact: true, phone: true) == nil)
            precondition(mode.request(compact: false, phone: false) == nil)
        }
        precondition(KeyboardHeight.presets == [0, 238, 250])
        precondition(KeyboardHeight(saved: nil, rounded: true).value == 238)
        precondition(KeyboardHeight(saved: 0, rounded: true).value == 0)
        precondition(KeyboardHeight(saved: nil).value == 0)
        checkPages()
        let small = KeyboardMetrics(height: 226, compact: false, rounded: true)
        precondition(small.header == 33 && small.key >= 42)
        // The arrow reserves a full row without intercepting first-row letters.
        for height in [CGFloat(237), 238, 250] {
            let phone = KeyboardMetrics(height: height, compact: false, rounded: true)
            precondition(phone.header == height - 201 && phone.key == 43)
        }
        let reference = KeyboardMetrics(height: 238, compact: false, rounded: true)
        let action = reference.actionFrame(width: 402, expanded: false, available: reference.header)
        precondition(action == CGRect(x: 356, y: 0, width: 46, height: 37))
        precondition(action.contains(CGPoint(x: 357, y: 1)))
        precondition(action.contains(CGPoint(x: 401, y: 36)))
        precondition(!action.contains(CGPoint(x: 355, y: 20)))
        precondition(!action.contains(CGPoint(x: 380, y: 37)))
        for width in [CGFloat(320), 375, 390, 402, 430, 852] {
            let button = reference.actionFrame(width: width, expanded: false, available: reference.header)
            precondition(button.maxX == width && button.width == 46)
            for scale in [CGFloat(2), CGFloat(3)] {
                precondition(button.maxY == reference.row(0, scale: scale).y)
            }
        }
        // The full blank area to the right of the divider is tappable.
        for x in 356..<402 {
            for y in 0..<37 {
                precondition(action.contains(CGPoint(x: x, y: y)))
            }
        }
        // 1206 px wide at 3x. The host ends the extension at y = 2397 px.
        let origin = CGFloat(2397 - 238 * 3)
        precondition(action.midX * 3 == 1137)
        precondition(origin + reference.center * 3 == 1719)
        for (i, target) in [1794, 1956, 2118, 2274].enumerated() {
            let frame = reference.row(i, scale: 3)
            precondition(origin + frame.y * 3 == CGFloat(target))
            precondition(frame.height == (i == 3 ? 41 : 43))
        }
        let tall = KeyboardMetrics(height: 250, compact: false, rounded: true)
        precondition(tall.highlight == 37 && tall.center == 22.5)
        for (i, expected) in [49, 103, 157, 209].enumerated() {
            let row = tall.row(i, scale: 3)
            precondition(row.y == CGFloat(expected))
            precondition(row.height == (i == 3 ? 41 : 43))
        }
        var count = 0
        for compact in [false, true] {
            for rounded in [false, true] {
                for px in 420...900 {
                    let h = CGFloat(px) / 3
                    let m = KeyboardMetrics(height: h, compact: compact, rounded: rounded)
                    precondition(m.highlightY >= 0 && m.highlightY + m.highlight <= m.header)
                    precondition(m.dividerY >= 0 && m.dividerY + m.divider <= m.header)
                    precondition(m.center >= 11 && m.center <= m.header - 11)
                    let action = m.actionFrame(width: 402, expanded: false, available: m.header)
                    precondition(action.maxX == 402 && action.maxY == m.header)
                    let room = max(1, h - 126)
                    let close = m.actionFrame(width: 402, expanded: true, available: room)
                    precondition(close.height == room && close.minX == action.minX)
                    precondition(close.contains(CGPoint(x: 401, y: room - 0.5)))
                    precondition(!close.contains(CGPoint(x: 401, y: room)))
                    for scale in [CGFloat(2), CGFloat(3)] {
                        var end = (action.maxY * scale).rounded() / scale
                        for i in 0..<4 {
                            let row = m.row(i, scale: scale)
                            precondition(row.y >= end && row.height > 0)
                            end = row.y + row.height
                        }
                        precondition(abs(end - h) < 0.26)
                        count += 1
                    }
                }
            }
        }
        print("Layout checks passed:", count)
    }

    static func checkPages() {
        precondition(KeyboardPage.pinyin.destination("123") == .numbers)
        precondition(KeyboardPage.numbers.destination("#+=") == .symbols)
        precondition(KeyboardPage.symbols.destination("123") == .numbers)
        precondition(KeyboardPage.symbols.destination("拼音") == .pinyin)
        let numbers = KeyboardPage.numbers.rows(globe: false)
        let symbols = KeyboardPage.symbols.rows(globe: false)
        precondition(numbers[1].joined() == "-/：；（）¥@“”")
        precondition(numbers[2] == ["#+=", "。", "，", "、", "？", "！", ".", "⌫"])
        for character in "1234567890@#$%&*-+=！？；：（）/" {
            precondition((numbers + symbols).joined().contains(String(character)))
        }
        for page in [KeyboardPage.pinyin, .numbers, .symbols] {
            for globe in [false, true] {
                let rows = page.rows(globe: globe)
                let sizes = page == .pinyin ? [10, 9, 9] : [10, 10, 8]
                precondition(rows.map { $0.count } == sizes + [globe ? 5 : 4])
                for width in [CGFloat(320), 375, 390, 402, 430, 852] {
                    for scale in [CGFloat(2), CGFloat(3)] {
                        for height in [CGFloat(156), 238, 250] {
                            let m = KeyboardMetrics(height: height, compact: height < 200, rounded: true)
                            var caps = [[CGRect]]()
                            for (r, row) in rows.enumerated() {
                                let frame = m.row(r, scale: scale)
                                let line: [CGRect] = row.indices.map { j in
                                    let key = page.column(j, row: r, count: row.count, width: width)
                                    let left = (key.x * scale).rounded() / scale
                                    let right = ((key.x + key.width) * scale).rounded() / scale
                                    return CGRect(x: left, y: frame.y, width: right-left, height: frame.height)
                                }
                                caps.append(line)
                            }
                            let hits = KeyboardMetrics.hitFrames(caps, width: width, height: height)
                            // Exercise the same resolver as KeyboardSurface, including
                            // exact seams, both sides, and intersections between rows.
                            let top = caps[0][0].minY
                            precondition(KeyboardMetrics.hitIndex(CGPoint(x: 1, y: top-1), in: hits) == nil)
                            for (r, line) in hits.enumerated() {
                                for (j, cell) in line.enumerated() {
                                    let mid = CGPoint(x: cell.midX, y: cell.midY)
                                    let index = KeyboardMetrics.hitIndex(mid, in: hits)
                                    precondition(index?.row == r && index?.column == j)
                                    if j+1 < line.count {
                                        let edge = CGPoint(x: cell.maxX, y: cell.midY)
                                        precondition(KeyboardMetrics.hitIndex(edge, in: hits)?.column == j+1)
                                    }
                                    for x in [cell.maxX-0.01, cell.maxX, cell.maxX+0.01] where x < width {
                                        for y in [cell.maxY-0.01, cell.maxY, cell.maxY+0.01] where y < height {
                                            precondition(KeyboardMetrics.hitIndex(CGPoint(x: x, y: y), in: hits) != nil)
                                        }
                                    }
                                }
                            }
                            var y = caps[0][0].minY
                            for (r, row) in hits.enumerated() {
                                var x: CGFloat = 0
                                for (j, rect) in row.enumerated() {
                                    precondition(abs(rect.minX-x) < 0.001 && abs(rect.minY-y) < 0.001)
                                    precondition(rect.maxY == row[0].maxY)
                                    let cap = caps[r][j]
                                    precondition(rect.contains(CGPoint(x: cap.midX, y: cap.midY)))
                                    x = rect.maxX
                                }
                                precondition(abs(x-width) < 0.001)
                                y = row[0].maxY
                            }
                            precondition(abs(y-height) < 0.001)
                        }
                    }
                    for (r, row) in rows.enumerated() {
                        var end: CGFloat = 0
                        for j in row.indices {
                            let key = page.column(j, row: r, count: row.count, width: width)
                            precondition(key.x > end && key.width > 20)
                            end = key.x + key.width
                            precondition(end < width)
                        }
                    }
                }
            }
        }
        print("Keyboard page and column checks passed")
    }
}
