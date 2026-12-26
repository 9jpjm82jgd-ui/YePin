import UIKit
import JavaScriptCore

private final class LeafInputView: UIInputView {
    var requestedHeight: CGFloat = 238 {
        didSet {
            guard oldValue != requestedHeight else { return }
            invalidateIntrinsicContentSize()
            setNeedsLayout()
        }
    }
    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: requestedHeight)
    }
    override func systemLayoutSizeFitting(_ targetSize: CGSize) -> CGSize {
        let size = super.systemLayoutSizeFitting(targetSize)
        return CGSize(width: size.width, height: requestedHeight)
    }
    override func systemLayoutSizeFitting(_ targetSize: CGSize,
        withHorizontalFittingPriority horizontal: UILayoutPriority,
        verticalFittingPriority vertical: UILayoutPriority) -> CGSize {
        let size = super.systemLayoutSizeFitting(targetSize, withHorizontalFittingPriority: horizontal,
                                                verticalFittingPriority: vertical)
        return CGSize(width: size.width, height: requestedHeight)
    }
}

final class KeyboardViewController: UIInputViewController {
    override func loadView() {
        let surface = LeafInputView(frame: .zero, inputViewStyle: .default)
        surface.allowsSelfSizing = true
        surface.backgroundColor = .clear
        surface.isOpaque = false
        self.inputView = surface
    }

    // The enclosing system keyboard supplies the rounded top strip on recent iPhones.
    private var headerHeight: CGFloat {
        if traitCollection.verticalSizeClass == .compact { return 36 }
        if #available(iOS 26.0, *), traitCollection.userInterfaceIdiom == .phone { return 36 }
        return 53
    }
    private var wantedHeight: CGFloat {
        if traitCollection.verticalSizeClass == .compact { return 190 }
        return headerHeight + 202
    }
    private let feedback = UIImpactFeedbackGenerator(style: .light)
    private let touchSwitch = UISwitch()
    private let touchLabel = UILabel()
    private let preference = "leaf.keyHaptics.v1"

    @objc private func tapFeedback() {
        guard touchSwitch.isOn, hasFullAccess else { return }
        feedback.impactOccurred(intensity: 0.65)
        feedback.prepare()
    }
    @objc private func changeFeedback() {
        UserDefaults.standard.set(touchSwitch.isOn, forKey: preference)
        updateTouchLabel()
        tapFeedback()
    }
    private func updateTouchLabel() {
        touchLabel.text = touchSwitch.isOn && !hasFullAccess ? "按键震动 · 需允许完全访问" : "按键震动"
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Install the height constraint after the host attaches the extension.
        height.constant = wantedHeight
        height.isActive = true
        preferredContentSize = CGSize(width: view.bounds.width, height: wantedHeight)
        view.invalidateIntrinsicContentSize()
        updateTouchLabel()
        if touchSwitch.isOn && hasFullAccess { feedback.prepare() }
        view.setNeedsLayout()
    }

    private let js = JSContext()!
    private let dimensions = UILabel()
    private let firstBackground = UIView()
    private var markedDocument: UUID?
    private var markedPreview = ""
    private let bar = UIScrollView()
    private let more = UIButton(type: .system)
    private let divider = UIView()
    private let badge = UILabel()
    private var expanded = false
    private var choices = [UIButton]()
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
        (view as? LeafInputView)?.requestedHeight = wantedHeight
        height = view.heightAnchor.constraint(equalToConstant: wantedHeight)
        height.priority = .required
        height.identifier = "YePin.inputHeight"
        dimensions.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        dimensions.textColor = .secondaryLabel
        dimensions.textAlignment = .center
        dimensions.isHidden = true
        firstBackground.layer.cornerRadius = 9
        firstBackground.layer.cornerCurve = .continuous
        firstBackground.isUserInteractionEnabled = false
        firstBackground.isHidden = true
        bar.addSubview(firstBackground)
        bar.showsHorizontalScrollIndicator = false
        bar.isDirectionalLockEnabled = true
        bar.alwaysBounceHorizontal = true
        touchSwitch.isOn = UserDefaults.standard.object(forKey: preference) as? Bool ?? true
        touchSwitch.accessibilityLabel = "按键震动"
        touchSwitch.addTarget(self, action: #selector(changeFeedback), for: .valueChanged)
        touchLabel.font = .systemFont(ofSize: 15)
        touchLabel.adjustsFontSizeToFitWidth = true
        touchLabel.textColor = .label
        touchSwitch.isHidden = true
        touchLabel.isHidden = true
        view.addSubview(touchLabel)
        view.addSubview(touchSwitch)
        more.addTarget(self, action: #selector(tapFeedback), for: .touchDown)
        more.addTarget(self, action: #selector(toggleChoices), for: .touchUpInside)
        more.tintColor = .label
        divider.backgroundColor = .separator
        badge.font = .systemFont(ofSize: 13)
        badge.text = "拼"
        badge.textColor = .tertiaryLabel
        badge.isUserInteractionEnabled = false
        view.addSubview(divider)
        view.addSubview(more)
        view.addSubview(dimensions)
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
        let letters = page == 0 ? ["qwrxymteuo","fshnglkia","czjdbpv"]
                                : ["1234567890","@#$%&*-+=","！？；：（）/"]
        var rows = letters.map { $0.map { String($0) } }
        rows[2] = ["⇧"] + rows[2] + ["⌫"]
        var bottom = [page == 0 ? "123" : "abc","空格","，","↵"]
        if needsInputModeSwitchKey { bottom.insert("地球", at: 1) }
        rows.append(bottom)

        keys = rows.map { row in row.map { k in
            let b = UIButton(type: .system)
            b.accessibilityIdentifier = k
            b.layer.cornerRadius = 9
            b.layer.cornerCurve = .continuous
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.titleLabel?.font = .systemFont(ofSize: k.count > 1 ? 17 : 25)
            b.isExclusiveTouch = false
            if k != "⌫" {
                b.addTarget(self, action: #selector(tapFeedback), for: .touchDown)
            } else {
                b.addTarget(self, action: #selector(cancel(_:)), for: .touchDragExit)
            }
            b.tintColor = .label
            if k == "空格" { b.addSubview(badge) }
            if k == "地球" {
                b.accessibilityHint = "长按或上滑选择其他键盘"
                b.addTarget(self, action: #selector(confirmBeforeSwitch), for: .touchDown)
                b.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
            } else {
                b.addTarget(self, action: #selector(down(_:)), for: .touchDown)
                b.addTarget(self, action: #selector(up(_:)), for: [.touchUpInside,.touchUpOutside])
                b.addTarget(self, action: #selector(cancel(_:)), for: .touchCancel)
            }
            view.addSubview(b)
            return b
        }}
        refresh()
        view.setNeedsLayout()
    }
    @objc private func confirmBeforeSwitch() {
        if !raw.isEmpty { commit(); refresh() }
    }

    @objc private func toggleChoices() {
        expanded.toggle()
        updateTouchLabel()
        bar.contentOffset = .zero
        view.setNeedsLayout()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let target = wantedHeight
        if height != nil && height.constant != target {
            (view as? LeafInputView)?.requestedHeight = target
            height.constant = target
            preferredContentSize = CGSize(width: view.bounds.width, height: target)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let w = view.bounds.width
        let h = view.bounds.height
        guard w > 0, h > 100, keys.count == 4 else { return }
        let compact = traitCollection.verticalSizeClass == .compact
        let scale = min(1.08, w / 402)
        let pixels = max(1, traitCollection.displayScale)
        func snap(_ p: CGFloat) -> CGFloat { (p * pixels).rounded() / pixels }
        // Measured on a 402 pt portrait phone. Keep the candidate strip stationary.
        let shortage = max(0, wantedHeight - h)
        let top = min(max(27, headerHeight - shortage * 0.75), h * 0.22)
        let available = h - top
        let step = min(compact ? 40 : 54, available * 54 / 205)
        let keyHeight = min(compact ? 35 : 43, available - 3 * step)
        let centerY: CGFloat = compact || top > 40 ? top/2 : 11
        let lift = top/2 - centerY
        more.frame = CGRect(x: w-45, y: -lift, width: 45, height: top)
        more.setImage(UIImage(systemName: expanded ? "chevron.up" : "chevron.down",
                              withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)), for: .normal)
        more.accessibilityLabel = expanded ? "收起候选" : "展开候选"
        divider.frame = CGRect(x: w-46, y: 0, width: 1, height: min(34, top-3))
        dimensions.isHidden = !expanded
        dimensions.frame = CGRect(x: 0, y: h-66, width: w, height: 18)
        dimensions.text = "键盘区域  " + String(Int(w.rounded())) + " × " + String(Int(h.rounded())) + " pt"
        touchLabel.isHidden = !expanded
        touchSwitch.isHidden = !expanded
        touchLabel.frame = CGRect(x: 14, y: h-46, width: w-96, height: 44)
        touchSwitch.frame = CGRect(x: w-66, y: h-40, width: 51, height: 31)
        bar.frame = CGRect(x: 0, y: 0, width: w-46, height: expanded ? h-68 : top)
        bar.alwaysBounceHorizontal = !expanded
        bar.alwaysBounceVertical = expanded
        bar.showsVerticalScrollIndicator = expanded
        let cellH = expanded ? min(44, step) : top
        firstBackground.isHidden = true
        var cx: CGFloat = 0
        var cy: CGFloat = 0
        for (index,b) in choices.enumerated() {
            b.titleLabel?.font = .systemFont(ofSize: 19)
            b.titleEdgeInsets = UIEdgeInsets(top: expanded ? 0 : -lift, left: 0, bottom: expanded ? 0 : lift, right: 0)
            let title = (b.currentTitle ?? "") as NSString
            let ink = title.size(withAttributes: [.font: b.titleLabel?.font ?? UIFont.systemFont(ofSize: 19)]).width
            let cw = min(bar.bounds.width, max(41 * scale, ink + 18 * scale))
            if expanded && cx + cw > bar.bounds.width && cx > 0 { cx = 0; cy += cellH }
            b.frame = CGRect(x: cx, y: cy, width: cw, height: cellH)
            if index == 0 && !raw.isEmpty {
                firstBackground.isHidden = false
                firstBackground.backgroundColor = traitCollection.userInterfaceStyle == .dark
                    ? UIColor.white.withAlphaComponent(0.16) : UIColor.white.withAlphaComponent(0.76)
                firstBackground.frame = CGRect(x: cx+6.5, y: expanded ? 3 : 0,
                    width: max(1, cw-13), height: expanded ? cellH-6 : max(22,top-6))
            }
            cx += cw
        }
        bar.contentSize = CGSize(width: expanded ? bar.bounds.width : cx, height: cy + cellH)
        let inset = 6.67 * scale
        let gutter = 6 * scale
        let pitch = (w - 2 * inset + gutter) / 10
        let cap = pitch - gutter
        // Match the system space and return widths, moving the spare narrow key to the right.
        let bottom: [CGFloat] = keys[3].count == 4
            ? [0, 49.33, 246.67, 296, 402]
            : [0, 49.33, 98.67, 246.67, 296, 402]
        for (r,row) in keys.enumerated() {
            for (j,b) in row.enumerated() {
                b.isHidden = expanded
                var x = inset + (CGFloat(j) + (r == 1 ? 0.5 : 0)) * pitch
                var width = cap
                if r == 2 {
                    let side = pitch * 1.30 - gutter
                    if j == 0 || j == 8 {
                        width = side
                        x = j == 0 ? inset : w - inset - side
                    } else { x += 0.5 * pitch }
                } else if r == 3 {
                    x = inset + bottom[j] / 402 * w
                    width = j == row.count - 1 ? w - inset - x : (bottom[j+1]-bottom[j]) / 402 * w - gutter
                }
                let y = top + CGFloat(r)*step
                b.frame = CGRect(x: snap(x), y: snap(y), width: snap(x+width)-snap(x),
                                 height: snap(y+keyHeight)-snap(y))
                b.layer.cornerRadius = min(8 * scale, b.bounds.height * 0.215)
                b.titleLabel?.font = .systemFont(ofSize: r == 3 ? 18 : min(24, step * 0.57))
                if b.accessibilityIdentifier == "空格" {
                    badge.frame = CGRect(x: width-19, y: b.bounds.height-19, width: 17, height: 17)
                }
            }
        }
    }

    private func paint() {
        let dark = traitCollection.userInterfaceStyle == .dark
        // The host supplies the continuous material above and below the keys.
        let icons = ["地球":"globe", "⇧": mode == 2 ? "capslock.fill" : (combo ? "shift.fill" : "shift"),
                     "⌫":"delete.left", "↵": textDocumentProxy.returnKeyType == .send ? "arrow.up" : "return"]
        let names = ["地球":"切换键盘","⇧":"组合","⌫":"删除","↵":"回车"]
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
            if let icon = icons[k] {
                let config = UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)
                b.setImage(UIImage(systemName: icon, withConfiguration: config), for: .normal)
                b.setTitle(nil, for: .normal)
                if k == "↵" && textDocumentProxy.returnKeyType == .send {
                    let activeSend = textDocumentProxy.hasText || !raw.isEmpty
                    b.backgroundColor = activeSend ? UIColor(red: 0.21, green: 0.47, blue: 0.97, alpha: 1) : UIColor.label.withAlphaComponent(0.14)
                    b.tintColor = activeSend ? .white : .tertiaryLabel
                } else { b.tintColor = .label }
            } else {
                let printed = k == "，" && !combo ? "," : label
                b.setTitle(k == "空格" ? "" : printed, for: .normal)
            }
            b.accessibilityLabel = names[k] ?? label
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
    private func updateMarkedPreview() {
        let proxy = textDocumentProxy
        if raw.isEmpty {
            if let id = markedDocument {
                markedDocument = nil
                markedPreview = ""
                if id == proxy.documentIdentifier && (proxy.selectedText ?? "").isEmpty {
                    proxy.setMarkedText("", selectedRange: NSRange(location: 0, length: 0))
                    proxy.unmarkText()
                }
            }
            return
        }
        let preview = call("display")?.toString() ?? raw.lowercased()
        let id = proxy.documentIdentifier
        guard markedDocument != id || markedPreview != preview else { return }
        markedDocument = id
        markedPreview = preview
        proxy.setMarkedText(preview, selectedRange: NSRange(location: preview.utf16.count, length: 0))
    }

    private func accept(_ word: String) {
        let proxy = textDocumentProxy
        let id = markedDocument
        markedDocument = nil
        markedPreview = ""
        guard id == nil || id == proxy.documentIdentifier else { raw = ""; return }
        // insertText replaces an active marked range and also works in plain fields.
        proxy.insertText(word)
        if id != nil { proxy.unmarkText() }
    }

    private func refresh() {
        updateMarkedPreview()
        expanded = false
        choices.forEach { $0.removeFromSuperview() }
        choices.removeAll(keepingCapacity: true)
        paint()
        var list = call("candidates")?.toArray() as? [[Any]] ?? []
        if list.isEmpty && !raw.isEmpty { list = [[raw.lowercased(),raw.count]] }
        for entry in list {
            guard let word = entry.first as? String, let n = entry.last as? Int else { continue }
            let b = UIButton(type:.system)
            b.setTitle(word,for:.normal)
            b.setTitleColor(n == -1 ? .systemGreen : .label,for:.normal)
            b.titleLabel?.font = .systemFont(ofSize:20)
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.addAction(UIAction { [weak self] _ in
                guard let self, n <= self.raw.count else { return }
                self.tapFeedback()
                if n == -1 {
                    if let json = self.call("persistAction")?.toString() {
                        UserDefaults.standard.set(json,forKey:"leaf.manual.v1")
                    }
                    self.refresh()
                    return
                }
                _ = self.js.objectForKeyedSubscript("recordPick")?.call(withArguments:[self.raw,word,n])
                self.raw.removeFirst(n)
                self.accept(word)
                self.refresh()
            },for:.touchUpInside)
            bar.addSubview(b)
            choices.append(b)
        }
        view.setNeedsLayout()
        bar.contentOffset = .zero
    }
    private func commit() {
        guard !raw.isEmpty else { return }
        let word = call("first")?.toString() ?? raw.lowercased()
        _ = js.objectForKeyedSubscript("recordPick")?.call(withArguments:[raw,word,raw.count])
        raw = ""
        accept(word)
    }
    @discardableResult
    private func erase() -> Bool {
        if raw.isEmpty {
            let proxy = textDocumentProxy
            let selected = !(proxy.selectedText ?? "").isEmpty
            // Some host apps omit context. Fall back to hasText only if it is unavailable.
            let before = proxy.documentContextBeforeInput
            guard selected || (before.map { !$0.isEmpty } ?? proxy.hasText) else {
                _ = call("cancelLearning")
                refresh()
                return false
            }
            tapFeedback()
            _ = call("cancelLearning")
            proxy.deleteBackward()
        } else {
            tapFeedback()
            _ = call("cancelLearning")
            raw.removeLast()
        }
        refresh()
        return true
    }
    @objc private func down(_ b: UIButton) {
        guard let k = b.accessibilityIdentifier else { return }
        if k == "⇧" { held = true; used = false; paint(); return }
        if held { used = true }
        last = 0
        switch k {
        case "⌫":
            timer?.invalidate()
            timer = nil
            guard erase() else { return }
            let t = Timer(timeInterval: 0.085, repeats: true) { [weak self] tick in
                guard let self, self.erase() else {
                    tick.invalidate()
                    return
                }
            }
            t.fireDate = Date(timeIntervalSinceNow:0.42)
            RunLoop.main.add(t,forMode:.common)
            timer = t
        case "123","abc":
            page = k == "123" ? 1 : 0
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
        if mode == 1 { mode = 0 }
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
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        if let id = markedDocument, id != textDocumentProxy.documentIdentifier {
            markedDocument = nil
            markedPreview = ""
            raw = ""
            _ = call("cancelLearning")
            refresh()
        } else if isViewLoaded { paint() }
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate()
        timer = nil
        held = false
        if let id = markedDocument, id == textDocumentProxy.documentIdentifier {
            textDocumentProxy.unmarkText()
        }
        markedDocument = nil
        markedPreview = ""
        _ = call("cancelLearning")
        raw = ""
        mode = 0
        page = 0
        rebuild()
    }
}
