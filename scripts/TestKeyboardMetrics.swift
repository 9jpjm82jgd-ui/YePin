import Foundation

@main
enum GeometryChecks {
    static func main() {
        precondition(KeyboardMetrics.request(compact: false, rounded: true, adjustment: 0) == 237)
        let oldHost = KeyboardMetrics(height: 226, compact: false, rounded: true)
        precondition(oldHost.highlight == 30 && oldHost.divider == 31)
        let phone = KeyboardMetrics(height: 237, compact: false, rounded: true)
        precondition(phone.header == 36 && phone.highlight == 33 && phone.divider == 34)
        precondition(1686 + 3 * phone.row(0, scale: 3).y == 1794)
        var count = 0
        for compact in [false, true] {
            for rounded in [false, true] {
                for px in 420...900 {
                    let h = CGFloat(px) / 3
                    let m = KeyboardMetrics(height: h, compact: compact, rounded: rounded)
                    precondition(m.highlight + 3 <= m.header && m.divider < m.header)
                    for scale in [CGFloat(2), CGFloat(3)] {
                        var end: CGFloat = 0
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
