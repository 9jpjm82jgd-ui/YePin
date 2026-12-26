import Foundation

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
        let small = KeyboardMetrics(height: 226, compact: false, rounded: true)
        precondition(small.highlight == 30 && small.divider == 31 && small.key >= 42)
        // Reference screenshot: keyboard extension ends at pixel 2397.
        for height in [CGFloat(237), 238, 250] {
            let phone = KeyboardMetrics(height: height, compact: false, rounded: true)
            precondition(2397 - 3 * height + 3 * phone.row(0, scale: 3).y == 1794)
            precondition(phone.key == 43 && phone.divider == 34)
        }
        let tall = KeyboardMetrics(height: 250, compact: false, rounded: true)
        precondition(tall.highlight == 37 && tall.center == 22.5)
        var count = 0
        for compact in [false, true] {
            for rounded in [false, true] {
                for px in 420...900 {
                    let h = CGFloat(px) / 3
                    let m = KeyboardMetrics(height: h, compact: compact, rounded: rounded)
                    let extent = max(m.highlight, m.divider) / 2
                    precondition(m.center >= extent && m.center + extent <= m.header)
                    for scale in [CGFloat(2), CGFloat(3)] {
                        var end = ((m.center - extent) * scale).rounded() / scale + 2 * extent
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
}
