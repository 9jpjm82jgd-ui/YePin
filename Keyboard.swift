import UIKit
import JavaScriptCore

final class KeyboardViewController: UIInputViewController {
    private let js = JSContext()!
    private let pre = UILabel()
    private let bar = UIScrollView()
    private var keys = [[UIButton]]()
    private var height: NSLayoutConstraint!
    private var raw = ""
    private var mode = 0
    private var held = false
    private var used = false
    private var last: TimeInterval = 0
    private var page = 0
    private var timer: Timer?
    private var ready = false
    private var combo: Bool { held || mode > 0 }
    private let groups = ["z":"zh","c":"ch","s":"sh","n":"ng"]
    private let vowels = "aeiouv"

    override func viewDidLoad() {
        super.viewDidLoad()
        view.isMultipleTouchEnabled = true
        height = view.heightAnchor.constraint(equalToConstant: 288)
        height.priority = .init(999)
        height.isActive = true
        pre.font = .systemFont(ofSize: 14)
        pre.lineBreakMode = .byTruncatingHead
        bar.showsHorizontalScrollIndicator = false
        bar.isDirectionalLockEnabled = true
        bar.alwaysBounceHorizontal = true
        view.addSubview(pre)
        view.addSubview(bar)
        ready = ["lex","engine"].allSatisfy { name in
            guard let url = Bundle.main.url(forResource: name, withExtension: "js"),
                  let code = try? String(contentsOf: url, encoding: .utf8) else { return false }
            js.evaluateScript(code)
            return js.exception == nil
        }
        if ready, let saved = UserDefaults.standard.string(forKey:"leaf.manual.v1") {
            _ = js.objectForKeyedSubscript("restorePersonal")?.call(withArguments:[saved])
        }
        rebuild()
    }
    private func rebuild() {
        keys.flatMap { $0 }.forEach { $0.removeFromSuperview() }
        let letters = [["qwrxymteuo","fshnglkia","czjdbpv"],
                       ["1234567890","@#$%&*-+=","！？；：（）/"],
                       ["😀😁😂🤣😊😅🥲😍🥰😎","👍👏🙏🤝💪🎉✨❤🔥","🌿🌟🌸😴😳🤔😭"]][page]
        var rows = letters.map { $0.map { String($0) } }
        rows[2] = ["⇧"] + rows[2] + ["⌫"]
        rows.append([page == 0 ? "123" : "abc","☺","空格","，","↵"])
        if needsInputModeSwitchKey { rows[3].insert("🌐", at: 0) }
        keys = rows.map { row in row.map { k in
            let b = UIButton(type: .system)
            b.accessibilityIdentifier = k
            b.layer.cornerRadius = 9
            b.layer.cornerCurve = .continuous
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.titleLabel?.font = .systemFont(ofSize: k.count > 1 ? 17 : 25)
            b.isExclusiveTouch = false
            if k == "🌐" {
                b.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
            } else {
                b.addTarget(self, action: #selector(down(_:)), for: .touchDown)
                b.addTarget(self, action: #selector(up(_:)), for: [.touchUpInside,.touchUpOutside])
                b.addTarget(self, action: #selector(cancel(_:)), for: .touchCancel)
            }
            view.addSubview(b)
            return b
        }}
        paint()
        refresh()
        view.setNeedsLayout()
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let w = view.bounds.width
        guard w > 0, keys.count == 4 else { return }
        let compact = traitCollection.verticalSizeClass == .compact
        height.constant = compact ? 216 : 288
        let gap: CGFloat = compact ? 5 : 10
        let pitch = w / 10
        let rowH = max(25,(view.bounds.height - 64)/4)
        pre.frame = CGRect(x: 12,y: 0,width: max(0,w-24),height: 20)
        bar.frame = CGRect(x: 0,y: 20,width: w,height: 40)
        for (r,row) in keys.enumerated() {
            var x: CGFloat = r == 1 ? pitch/2 : 0
            for (j,b) in row.enumerated() {
                var width = pitch
                if r == 2 && (j == 0 || j == 8) { width *= 1.5 }
                if r == 3 {
                    let ratios: [CGFloat] = row.count == 6 ? [1.1,1.2,1.1,3.6,1.2,1.8] : [1.2,1.2,4.5,1.2,1.9]
                    width *= ratios[j]
                }
                b.frame = CGRect(x: x+3, y: 62+CGFloat(r)*rowH, width: max(1,width-6), height: rowH-gap)
                x += width
            }
        }
    }
    private func paint() {
        let dark = traitCollection.userInterfaceStyle == .dark
        view.backgroundColor = dark ? UIColor(white:0.14,alpha:1) : UIColor(red:0.88,green:0.89,blue:0.91,alpha:1)
        for b in keys.flatMap({$0}) {
            guard let k = b.accessibilityIdentifier else { continue }
            let green = vowels.contains(k)
            var label = k
            if combo {
                label = groups[k] ?? (green ? k+"⁺" : k)
                if k == "，" { label = "。" }
                if k == "⇧" && mode == 2 { label = "⇪" }
            }
            let active = k == "⇧" && combo
            b.backgroundColor = active ? .systemGreen : green
                ? (dark ? UIColor(red:0.19,green:0.34,blue:0.26,alpha:1) : UIColor(red:0.83,green:0.93,blue:0.85,alpha:1))
                : (dark ? UIColor(white:0.31,alpha:1) : .white)
            b.setTitleColor(.label,for:.normal)
            b.setTitle(label,for:.normal)
            b.accessibilityLabel = k == "⇧" ? "组合" : label
        }
    }
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if isViewLoaded { paint() }
    }
    private func call(_ name: String) -> JSValue? {
        guard ready else { return nil }
        return js.objectForKeyedSubscript(name)?.call(withArguments:[raw])
    }
    private func refresh() {
        pre.text = ready ? call("display")?.toString() : "词库未加载 · "+raw
        bar.subviews.forEach { $0.removeFromSuperview() }
        var list = call("candidates")?.toArray() as? [[Any]] ?? []
        if list.isEmpty && !raw.isEmpty { list = [[raw.lowercased(),raw.count]] }
        var x: CGFloat = 0
        for entry in list {
            guard let word = entry.first as? String, let n = entry.last as? Int else { continue }
            let b = UIButton(type:.system)
            b.setTitle(word,for:.normal)
            b.setTitleColor(n == -1 ? .systemGreen : .label,for:.normal)
            b.titleLabel?.font = .systemFont(ofSize:20)
            b.sizeToFit()
            b.frame = CGRect(x:x,y:0,width:b.bounds.width+19,height:40)
            b.addAction(UIAction { [weak self] _ in
                guard let self, n <= self.raw.count else { return }
                if n == -1 {
                    if let json = self.call("persistAction")?.toString() {
                        UserDefaults.standard.set(json,forKey:"leaf.manual.v1")
                    }
                    self.refresh()
                    return
                }
                _ = self.js.objectForKeyedSubscript("recordPick")?.call(withArguments:[self.raw,word,n])
                self.raw.removeFirst(n)
                self.textDocumentProxy.insertText(word)
                self.refresh()
            },for:.touchUpInside)
            bar.addSubview(b)
            x += b.bounds.width
        }
        bar.contentSize = CGSize(width:x,height:40)
        bar.contentOffset = .zero
    }
    private func commit() {
        guard !raw.isEmpty else { return }
        let word = call("first")?.toString() ?? raw.lowercased()
        _ = js.objectForKeyedSubscript("recordPick")?.call(withArguments:[raw,word,raw.count])
        raw = ""
        textDocumentProxy.insertText(word)
    }
    private func erase() {
        _ = call("cancelLearning")
        if raw.isEmpty { textDocumentProxy.deleteBackward() } else { raw.removeLast() }
        refresh()
    }
    @objc private func down(_ b: UIButton) {
        guard let k = b.accessibilityIdentifier else { return }
        if k == "⇧" { held = true; used = false; paint(); return }
        if held { used = true }
        last = 0
        switch k {
        case "⌫":
            erase()
            timer?.invalidate()
            let t = Timer(timeInterval:0.085,repeats:true) { [weak self] _ in self?.erase() }
            t.fireDate = Date(timeIntervalSinceNow:0.42)
            RunLoop.main.add(t,forMode:.common)
            timer = t
        case "123","abc","☺":
            page = k == "123" ? 1 : k == "abc" ? 0 : 2
            mode = 0
            rebuild()
            return
        case "空格":
            if raw.isEmpty { textDocumentProxy.insertText(" ") } else { commit() }
        case "，","↵":
            commit()
            textDocumentProxy.insertText(k == "↵" ? "\n" : (combo ? "。" : "，"))
        default:
            if page == 0 {
                if raw.count >= 36 { commit() }
                _ = call("cancelLearning")
                raw += combo && (groups[k] != nil || vowels.contains(k)) ? k.uppercased() : k
            } else { commit(); textDocumentProxy.insertText(k) }
        }
        if mode == 1 { mode = 0; paint() }
        refresh()
    }
    @objc private func up(_ b: UIButton) {
        if b.accessibilityIdentifier == "⇧" && !used {
            let now = ProcessInfo.processInfo.systemUptime
            mode = mode == 2 ? 0 : now-last < 0.36 ? 2 : mode == 1 ? 0 : 1
            last = now
        }
        cancel(b)
    }
    @objc private func cancel(_ b: UIButton) {
        if b.accessibilityIdentifier == "⇧" { held = false; paint() }
        if b.accessibilityIdentifier == "⌫" { timer?.invalidate(); timer = nil }
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate()
        held = false
        _ = call("cancelLearning")
        raw = ""
        mode = 0
        page = 0
        rebuild()
    }
}
