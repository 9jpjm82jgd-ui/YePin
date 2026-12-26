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
        precondition(small.highlight == 29 && small.divider == 29 && small.key >= 42)
        // Reference screenshot: keyboard extension ends at pixel 2397.
        for height in [CGFloat(237), 238, 250] {
            let phone = KeyboardMetrics(height: height, compact: false, rounded: true)
            precondition(2397 - 3 * height + 3 * phone.row(0, scale: 3).y == 1794)
            precondition(phone.key == 43 && phone.divider >= 29)
        }
        let reference = KeyboardMetrics(height: 238, compact: false, rounded: true)
        let action = reference.actionFrame(width: 402, expanded: false, available: reference.header)
        precondition(action == CGRect(x: 348, y: 0, width: 54, height: 37))
        precondition(action.contains(CGPoint(x: 349, y: 1)))
        precondition(action.contains(CGPoint(x: 401, y: 36)))
        precondition(!action.contains(CGPoint(x: 347, y: 20)))
        precondition(!action.contains(CGPoint(x: 380, y: 38)))
        precondition(1683 + 3 * reference.center == 1719)
        for (i, expected) in [1794, 1956, 2118, 2274].enumerated() {
            let row = reference.row(i, scale: 3)
            precondition(1683 + row.y * 3 == CGFloat(expected))
            precondition(row.height == (i == 3 ? 41 : 43))
        }
        let tall = KeyboardMetrics(height: 250, compact: false, rounded: true)
        precondition(tall.highlight == 37 && tall.center == 22.5)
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
                    precondition(close.height <= room && close.height >= min(64, room))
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
