import SwiftUI
import UIKit

@main
struct LeafApp: App {
    @State private var text = ""
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                Form {
                    Section("添加键盘") {
                        Text("设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → 叶拼")
                        Text("离线拼音无需完全访问。点下方输入框，长按地球键选择叶拼。")
                    }
                    Section("试打") {
                        TextField("在这里输入", text: $text, axis: .vertical).lineLimit(3...6)
                        KeyboardComparison()
                        Text("你好　n i h ⇧ a 空格\n上海　双击 ⇧ 后按 s a h a 空格，再点 ⇧ 解锁\n欢迎　h ⇧ u y ⇧ i 空格")
                    }
                    Section("键盘设置") {
                        Text("轻点候选栏最右侧或在候选栏向下轻扫，展开键盘设置。iOS 26 及以上的 iPhone 竖屏首次使用默认 238 pt。可选「系统」自动调节，或用 − / + 微调。")
                        Text("自适应触控会根据拼音和落点微调字母边缘的判定。展开候选栏可关闭或重置，重置不影响手动记词。")
                        Text("按键震动默认开启。展开后点「试震」测试，也可以关闭震动。长按退格时，每次删除都会请求轻震。")
                        Button("测试主应用震动") {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                        Text("用上面的按钮与键盘内的「试震」对比。面板中显示的「完全访问」是键盘权限状态，无法检测手机是否实际震动。")
                        Label("长按地球键，选择系统「表情符号」。", systemImage: "globe")
                    }
                    Section("组合输入") {
                        Text("绿色键是元音。拼音在输入框内实时显示，按空格确认首选。点 ⇧ 组合一次，按住可连续组合，双击锁定。‹a› 等标记代表多个可能的韵母。横滑候选栏查看更多结果。")
                        Text("普通模式点 ，输入逗号。组合模式同一位置输入句号。长按退格可连续删除。")
                    }
                    Section("关于") {
                        Text("1.0.18 Alpha · 使用雾凇拼音、清华大学开放中文词库等数据。")
                        Text((try? String(contentsOf: Bundle.main.url(forResource: "Notices", withExtension: "txt") ?? URL(fileURLWithPath: "/"), encoding: .utf8)) ?? "").font(.caption)
                    }
                }.navigationTitle("叶拼")
            }
        }
    }
}

/// This runs only in the host app. The extension cannot reliably measure
/// system-owned space outside its own view.
private struct KeyboardComparison: View {
    @State private var current: CGSize = .zero
    @State private var reference: CGSize?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if current.height > 0 {
                HStack {
                    Text("键盘总高 \(Int(current.height)) pt").monospacedDigit()
                    Spacer()
                    Button("记为对照") { reference = current }
                        .buttonStyle(.borderless)
                }
                if let reference, current.width == reference.width {
                    let delta = Int(current.height - reference.height)
                    Text("对照 \(Int(reference.height)) pt　差值 \(delta > 0 ? "+" : "")\(delta) pt")
                        .monospacedDigit().foregroundStyle(.secondary)
                } else {
                    Text("含系统底栏。先用原生键盘记为对照，再切换到叶拼。")
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("点试打框可对比系统键盘和叶拼的总高度。").foregroundStyle(.secondary)
            }
        }
        .font(.footnote)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidChangeFrameNotification)) { note in
            guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            let screen = (note.object as? UIScreen) ?? UIScreen.main
            let visible = frame.intersection(screen.bounds)
            guard !visible.isNull && !visible.isEmpty else { current = .zero; return }
            current = CGSize(width: visible.width.rounded(), height: visible.height.rounded())
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in
            current = .zero
        }
    }
}
