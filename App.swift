import SwiftUI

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
                        Text("你好　n i h ⇧ a 空格\n上海　双击 ⇧ 后按 s a h a 空格，再点 ⇧ 解锁\n欢迎　h ⇧ u y ⇧ i 空格")
                    }
                    Section("键盘设置") {
                        Text("点候选栏右侧箭头查看实际高度和目标高度。竖屏下用 − / + 每次调节 1 pt，点「复原」恢复默认高度。")
                        Text("按键震动默认开启，可在同一面板关闭。长按退格时，每次删除都会请求轻震。")
                        Text("如需震动，请在设置 → 通用 → 键盘 → 键盘 → 叶拼中开启允许完全访问。此权限允许网络访问，叶拼仍在本机处理输入。")
                        Label("长按地球键，选择系统「表情符号」。", systemImage: "globe")
                    }
                    Section("组合输入") {
                        Text("绿色键是元音。点 ⇧ 组合一次，按住可连续组合，双击锁定。‹a› 等标记代表多个可能的韵母。横滑候选栏查看更多结果。")
                        Text("普通模式点 ，输入逗号。组合模式同一位置输入句号。长按退格可连续删除。")
                    }
                    Section("关于") {
                        Text("1.0.14 Alpha · 使用雾凇拼音、清华大学开放中文词库等数据。")
                        Text((try? String(contentsOf: Bundle.main.url(forResource: "Notices", withExtension: "txt") ?? URL(fileURLWithPath: "/"), encoding: .utf8)) ?? "").font(.caption)
                    }
                }.navigationTitle("叶拼")
            }
        }
    }
}
