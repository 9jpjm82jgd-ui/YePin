import UIKit
import JavaScriptCore

/// The entire reserved column responds on contact, including the clear
/// margins around the glyph. Keep accessibility activation on the same path.
private final class DisclosureButton: UIButton {
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.contains(point)
    }

    override func accessibilityActivate() -> Bool {
        guard isEnabled else { return false }
        sendActions(for: .touchDown)
        return true
    }
}

// Start tracking immediately so a delayed touch cannot pick the next list
// after the user types another letter. Keep horizontal and vertical scrolling.
private final class CandidateBar: UIScrollView {
    override func touchesShouldCancel(in view: UIView) -> Bool {
        view is CandidateButton || super.touchesShouldCancel(in: view)
    }
}

private final class CandidateButton: UIButton {
    var lift: CGFloat = 0 {
        didSet { if lift != oldValue { setNeedsLayout() } }
    }
    override func titleRect(forContentRect contentRect: CGRect) -> CGRect {
        super.titleRect(forContentRect: contentRect).offsetBy(dx: 0, dy: -lift)
    }
}

private class KeyCap: UIButton {
    override func accessibilityActivate() -> Bool {
        guard accessibilityIdentifier != "地球" else { return super.accessibilityActivate() }
        guard isEnabled, !isHidden else { return false }
        sendActions(for: .touchDown)
        sendActions(for: .touchUpInside)
        return true
    }

    // The UIButton fills its entire cell. Only the drawn cap is inset.
    var capFrame = CGRect.zero
    private var face: CGRect { capFrame.offsetBy(dx: -frame.minX, dy: -frame.minY) }
    // Keep functional symbols above the cap layers regardless of UIButton's
    // internal subview order. The icon never intercepts the touch.
    private var glyph: UIImageView?
    func showGlyph(_ name: String, fallback: String) {
        let symbol = UIImage(systemName: name, withConfiguration:
            UIImage.SymbolConfiguration(pointSize: 15, weight: .regular))
        guard let symbol else {
            glyph?.isHidden = true
            setTitle(fallback, for: .normal)
            return
        }
        setTitle(nil, for: .normal)
        let image = glyph ?? UIImageView()
        if glyph == nil {
            image.contentMode = .center
            image.isUserInteractionEnabled = false
            image.isAccessibilityElement = false
            addSubview(image)
            glyph = image
        }
        image.image = symbol.withRenderingMode(.alwaysTemplate)
        image.tintColor = tintColor
        image.isHidden = false
        image.frame = face
        bringSubviewToFront(image)
    }

    private lazy var fill: CALayer = {
        let layer = CALayer()
        layer.cornerCurve = .continuous
        self.layer.insertSublayer(layer, at: 0)
        return layer
    }()
    var capColor: UIColor = .clear {
        didSet {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            fill.backgroundColor = capColor.resolvedColor(with: traitCollection).cgColor
            CATransaction.commit()
        }
    }

    func place(in cell: CGRect, radius: CGFloat) {
        frame = cell
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fill.frame = face
        glyph?.frame = face
        fill.cornerRadius = radius
        shade.frame = fill.bounds
        shade.cornerRadius = radius
        shade.cornerCurve = .continuous
        CATransaction.commit()
        setNeedsLayout()
    }

    override func contentRect(forBounds bounds: CGRect) -> CGRect {
        capFrame.isEmpty ? bounds : face
    }

    // A separate background layer stays below the title, icon and space badge.
    private lazy var shade: CALayer = {
        let overlay = CALayer()
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.23).cgColor
        overlay.isHidden = true
        fill.addSublayer(overlay)
        return overlay
    }()

    override var isHighlighted: Bool {
        didSet {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            shade.isHidden = !isHighlighted
            CATransaction.commit()
        }
    }
}

/// Route only direct touches on letters and gaps. Other controls, VoiceOver
/// and the expanded candidate list retain their normal UIKit event handling.
private final class LetterKey: KeyCap {}

private final class KeyboardSurface: UIView {
    var cells = [[KeyCap]]() {
        didSet { frames = cells.map { $0.map { $0.frame } } }
    }
    private var frames = [[CGRect]]()

    private func key(at point: CGPoint) -> KeyCap? {
        guard bounds.contains(point),
              let index = KeyboardMetrics.hitIndex(point, in: frames) else { return nil }
        let key = cells[index.row][index.column]
        return key.isHidden ? nil : key
    }

    var onTap: ((CGPoint, TimeInterval) -> LetterKey?)?
    private var heldKeys = [ObjectIdentifier: LetterKey]()

    func releaseLetters() {
        for key in heldKeys.values { key.isHighlighted = false }
        heldKeys.removeAll(keepingCapacity: true)
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard isUserInteractionEnabled, !isHidden, alpha > 0.01,
              let target = key(at: point) else { return super.hitTest(point, with: event) }
        if target is LetterKey, !UIAccessibility.isVoiceOverRunning { return self }
        return target
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            let point = touch.location(in: self)
            guard let fallback = self.key(at: point) as? LetterKey else { continue }
            let key = onTap?(point, touch.timestamp) ?? fallback
            heldKeys[ObjectIdentifier(touch)] = key
            key.isHighlighted = true
            key.sendActions(for: .touchDown)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if let key = heldKeys.removeValue(forKey: ObjectIdentifier(touch)), !heldKeys.values.contains(key) {
                key.isHighlighted = false
            }
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        touchesEnded(touches, with: event)
    }
}

class KeyboardViewController: UIInputViewController, UIGestureRecognizerDelegate, UIScrollViewDelegate {
    private let surface = KeyboardSurface()
    private var model: JSValue?
    private let adaptive = UISwitch()
    private let adaptiveLabel = UILabel()
    private let resetTouch = UIButton(type: .system)
    private let profileKey = "leaf.touchProfile.v1"
    private let enabledKey = "leaf.adaptiveTouch.v1"

    private func configureTouch() {
        surface.onTap = nil
        if adaptive.isOn, model != nil, !expanded, page == .pinyin {
            surface.onTap = { [weak self] point, time in self?.letter(at: point, time: time) }
        }
    }

    @objc private func toggleTouch() {
        UserDefaults.standard.set(adaptive.isOn, forKey: enabledKey)
        model?.invokeMethod("clear", withArguments: [])
        configureTouch()
    }

    @objc private func resetProfile() {
        UserDefaults.standard.removeObject(forKey: profileKey)
        model?.invokeMethod("restore", withArguments: ["[]"])
        resetTouch.isEnabled = false
    }

    private func confirmTouches(_ count: Int) {
        guard adaptive.isOn, count > 0,
              let result = model?.invokeMethod("confirm", withArguments: [raw, count]),
              result.isString, let json = result.toString(), !json.isEmpty else { return }
        UserDefaults.standard.set(json, forKey: profileKey)
        resetTouch.isEnabled = true
    }

    private func letter(at point: CGPoint, time: TimeInterval) -> LetterKey? {
        syncDocument()
        guard !expanded, page == .pinyin, !UIAccessibility.isVoiceOverRunning,
              let first = keys.first, first.count == 10, keys.count == 4,
              point.y >= first[0].frame.minY, point.y < keys[3][0].frame.minY else { return nil }
        let dx = first[1].capFrame.midX - first[0].capFrame.midX
        let dy = keys[1][0].capFrame.midY - first[0].capFrame.midY
        guard dx > 0, dy > 0 else { return nil }
        var nearby = [[Any]]()
        var fallback: LetterKey?
        for row in keys.prefix(3) {
            for case let key as LetterKey in row {
                guard !key.isHidden, let name = key.accessibilityIdentifier else { continue }
                let x = (point.x - key.capFrame.midX) / dx
                let y = (point.y - key.capFrame.midY) / dy
                if key.frame.contains(point) { fallback = key }
                if abs(x) <= 0.68 && abs(y) <= 0.68 {
                    nearby.append([name, Double(x), Double(y)])
                }
            }
        }
        guard !nearby.isEmpty else { return fallback }
        if raw.count >= 36 { commit() }
        let args: [Any] = [nearby, raw, combo, compact, time]
        guard let name = model?.invokeMethod("pick", withArguments: args)?.toString() else { return fallback }
        return keys.joined().first { $0.accessibilityIdentifier == name } as? LetterKey ?? fallback
    }

    private let stepper = UIStepper()
    private let presets = UISegmentedControl(items: ["系统", "238 pt", "250 pt"])
    private let heightKey = "leaf.portraitHeight.v2"
    private var sizing = KeyboardHeight(saved: 0)
    private var manualHeight: NSLayoutConstraint?
    private var compact: Bool { traitCollection.verticalSizeClass == .compact }
    private var phone: Bool { traitCollection.userInterfaceIdiom == .phone }
    private var rounded: Bool {
        if #available(iOS 26.0, *) { return phone }
        return false
    }

    private func applyHeight() {
        guard let target = sizing.request(compact: compact, phone: phone) else {
            manualHeight?.isActive = false
            manualHeight = nil
            return
        }
        if let constraint = manualHeight {
            if constraint.constant != target { constraint.constant = target }
            if !constraint.isActive { constraint.isActive = true }
            return
        }
        let constraint = view.heightAnchor.constraint(equalToConstant: target)
        constraint.priority = UILayoutPriority(999)
        constraint.identifier = "YePin.manualHeight"
        manualHeight = constraint
        constraint.isActive = true
    }
    @objc private func changeHeight(_ sender: UIControl) {
        let requested: Int
        if sender === presets {
            guard KeyboardHeight.presets.indices.contains(presets.selectedSegmentIndex) else { return }
            requested = KeyboardHeight.presets[presets.selectedSegmentIndex]
        } else {
            requested = Int(stepper.value)
        }
        sizing = KeyboardHeight(saved: requested)
        UserDefaults.standard.set(sizing.value, forKey: heightKey)
        applyHeight()
        view.setNeedsLayout()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        syncDocument()
        let saved = UserDefaults.standard.object(forKey: heightKey) as? Int
        sizing = KeyboardHeight(saved: saved, rounded: rounded)
        applyHeight()
        view.setNeedsLayout()
    }
    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        viewIfLoaded?.setNeedsLayout()
    }

    private var feedback: UIImpactFeedbackGenerator?
    private let touchSwitch = UISwitch()
    private let touchLabel = UILabel()
    private let testFeedback = UIButton(type: .system)
    private let preference = "leaf.keyHaptics.v1"

    private func prepareFeedback() {
        guard touchSwitch.isOn, surface.window != nil else { feedback = nil; return }
        if #available(iOS 18.0, *) {
            feedback = UIImpactFeedbackGenerator(style: .light, view: surface)
        } else {
            feedback = UIImpactFeedbackGenerator(style: .light)
        }
        feedback?.prepare()
    }
    @objc private func tapFeedback() {
        guard touchSwitch.isOn else { return }
        // Full access is reported for diagnostics. Let UIKit determine
        // whether the current extension session can deliver an impact.
        if feedback == nil { prepareFeedback() }
        feedback?.impactOccurred()
        feedback?.prepare()
    }
    @objc private func changeFeedback() {
        UserDefaults.standard.set(touchSwitch.isOn, forKey: preference)
        updateTouchLabel()
        prepareFeedback()
        tapFeedback()
    }
    private func updateTouchLabel() {
        touchLabel.text = hasFullAccess ? "按键震动 · 完全访问已开" : "按键震动 · 完全访问已关"
        testFeedback.isEnabled = touchSwitch.isOn
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        updateTouchLabel()
        prepareFeedback()
        view.setNeedsLayout()
    }

    private let js = JSContext()!
    private let dimensions = UILabel()
    private let firstBackground = UIView()
    private var markedDocument: UUID?
    private var markedPreview = ""
    private var activeDocument: UUID?
    private let bar = CandidateBar()
    private let more = DisclosureButton(type: .custom)
    private let chevron = UIImageView()
    private lazy var pullDown = UISwipeGestureRecognizer(target: self, action: #selector(expandBySwipe))
    private let divider = UIView()
    private let badge = UILabel()
    private var expanded = false
    private var choices = [CandidateButton]()
    private var candidates = [(word: String, count: Int)]()
    private var choicePool = [CandidateButton]()
    private let initialChoices = 24
    private var keys = [[KeyCap]]()
    private var raw = ""
    private var mode = 0
    private var held = false
    private var used = false
    private var last: TimeInterval = 0
    private var page: KeyboardPage = .pinyin
    private var timer: Timer?
    private var ready = false
    private var combo: Bool { held || mode > 0 }
    private let groups = ["z":"zh","c":"ch","s":"sh","n":"ng"]
    private let vowels = "aeiouv"

    override func viewDidLoad() {
        super.viewDidLoad()
        view.isMultipleTouchEnabled = true
        // Keep UIKit's input view and let Auto Layout measure a real pinned content view.
        view.backgroundColor = .clear
        surface.isMultipleTouchEnabled = true
        surface.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(surface)
        NSLayoutConstraint.activate([
            surface.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            surface.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            surface.topAnchor.constraint(equalTo: view.topAnchor),
            surface.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        stepper.minimumValue = Double(KeyboardHeight.manualRange.lowerBound)
        stepper.maximumValue = Double(KeyboardHeight.manualRange.upperBound)
        stepper.stepValue = 1
        stepper.accessibilityLabel = "竖屏高度微调"
        for control: UIControl in [presets, stepper] {
            control.addTarget(self, action: #selector(changeHeight(_:)), for: .valueChanged)
            control.isHidden = true
            surface.addSubview(control)
        }
        dimensions.numberOfLines = 2
        dimensions.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        dimensions.textColor = .secondaryLabel
        dimensions.textAlignment = .left
        dimensions.adjustsFontSizeToFitWidth = true
        dimensions.isHidden = true
        firstBackground.layer.cornerRadius = 9
        firstBackground.layer.cornerCurve = .continuous
        firstBackground.isUserInteractionEnabled = false
        firstBackground.isHidden = true
        bar.addSubview(firstBackground)
        bar.delegate = self
        bar.delaysContentTouches = false
        bar.contentInsetAdjustmentBehavior = .never
        bar.showsHorizontalScrollIndicator = false
        bar.isDirectionalLockEnabled = true
        bar.alwaysBounceHorizontal = true
        pullDown.direction = .down
        pullDown.delegate = self
        pullDown.cancelsTouchesInView = true
        bar.addGestureRecognizer(pullDown)
        touchSwitch.isOn = UserDefaults.standard.object(forKey: preference) as? Bool ?? true
        touchSwitch.accessibilityLabel = "按键震动"
        touchSwitch.addTarget(self, action: #selector(changeFeedback), for: .valueChanged)
        touchLabel.font = .systemFont(ofSize: 15)
        touchLabel.adjustsFontSizeToFitWidth = true
        touchLabel.textColor = .label
        touchSwitch.isHidden = true
        touchLabel.isHidden = true
        surface.addSubview(touchLabel)
        surface.addSubview(touchSwitch)
        testFeedback.setTitle("试震", for: .normal)
        testFeedback.accessibilityLabel = "测试按键震动"
        testFeedback.addTarget(self, action: #selector(tapFeedback), for: .touchDown)
        testFeedback.isHidden = true
        surface.addSubview(testFeedback)
        more.addTarget(self, action: #selector(toggleChoices), for: .touchDown)
        chevron.tintColor = .label
        chevron.contentMode = .center
        chevron.isUserInteractionEnabled = false
        more.addSubview(chevron)
        more.accessibilityIdentifier = "candidateDisclosure"
        more.accessibilityHint = "显示或隐藏候选词和键盘设置"
        divider.isUserInteractionEnabled = false
        divider.backgroundColor = UIColor.label.withAlphaComponent(0.22)
        badge.font = .systemFont(ofSize: 13)
        badge.text = "拼"
        badge.textColor = .tertiaryLabel
        badge.isUserInteractionEnabled = false
        surface.addSubview(divider)
        surface.addSubview(dimensions)
        surface.addSubview(bar)
        surface.addSubview(more)
        ready = ["lex","engine"].allSatisfy { name in
            guard let url = Bundle.main.url(forResource: name, withExtension: "js"),
                  let code = try? String(contentsOf: url, encoding: .utf8) else { return false }
            js.evaluateScript(code)
            return js.exception == nil
        }
        if ready, let saved = UserDefaults.standard.string(forKey:"leaf.manual.v1") {
            _ = js.objectForKeyedSubscript("restorePersonal")?.call(withArguments:[saved])
        }
        if ready, let url = Bundle.main.url(forResource: "touch", withExtension: "js"),
           let code = try? String(contentsOf: url, encoding: .utf8) {
            js.evaluateScript(code)
            if js.exception == nil, let value = js.objectForKeyedSubscript("touchModel"), value.isObject {
                model = value
            }
            js.exception = nil
        }
        let profile = UserDefaults.standard.string(forKey: profileKey)
        model?.invokeMethod("restore", withArguments: [profile ?? "[]"])
        adaptive.isEnabled = model != nil
        adaptive.isOn = model != nil && (UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true)
        adaptive.accessibilityLabel = "自适应触控"
        adaptive.addTarget(self, action: #selector(toggleTouch), for: .valueChanged)
        adaptiveLabel.text = "自适应触控"
        adaptiveLabel.font = .systemFont(ofSize: 15)
        adaptiveLabel.adjustsFontSizeToFitWidth = true
        resetTouch.setTitle("重置", for: .normal)
        resetTouch.accessibilityLabel = "重置触控学习"
        resetTouch.isEnabled = profile != nil
        resetTouch.addTarget(self, action: #selector(resetProfile), for: .touchUpInside)
        for control: UIView in [adaptiveLabel, adaptive, resetTouch] {
            control.isHidden = true
            surface.addSubview(control)
        }
        rebuild()
    }
    private func rebuild() {
        surface.releaseLetters()
        lastPaint = nil
        surface.cells = []
        keys.flatMap { $0 }.forEach { $0.removeFromSuperview() }
        let rows = page.rows(globe: needsInputModeSwitchKey)
        keys = rows.map { row in row.map { k in
            let letter = page == .pinyin && k.count == 1 && k.first?.isLetter == true
            let b: KeyCap = letter ? LetterKey(type: .custom) : KeyCap(type: .custom)
            b.accessibilityIdentifier = k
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
            surface.addSubview(b)
            return b
        }}
        refresh()
        view.setNeedsLayout()
    }
    @objc private func confirmBeforeSwitch() {
        stopDeleting()
        syncDocument()
        if !raw.isEmpty { commit(); refresh() }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        gestureRecognizer === pullDown && other === bar.panGestureRecognizer
    }

    @objc private func expandBySwipe() {
        guard !expanded else { return }
        toggleChoices()
    }
    @objc private func toggleChoices() {
        syncDocument()
        tapFeedback()
        expanded.toggle()
        if expanded {
            showChoices(upTo: candidates.count)
            surface.releaseLetters()
            held = false
            paint()
            stopDeleting()
        }
        configureTouch()
        updateTouchLabel()
        bar.contentOffset = .zero
        view.setNeedsLayout()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        applyHeight()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let w = surface.bounds.width
        let h = surface.bounds.height
        guard w > 0, h > 100, keys.count == 4 else { return }
        let scale = min(1.08, w / 402)
        let pixels = max(1, traitCollection.displayScale)
        func snap(_ p: CGFloat) -> CGFloat { (p * pixels).rounded() / pixels }
        let layout = KeyboardMetrics(height: h, compact: compact, rounded: rounded)
        let top = layout.header
        let center = layout.center
        let controls = expanded && phone && !compact && h >= 178 && w >= 300
        let diagnostics = expanded && h >= (controls ? 214 : 170)
        let footer: CGFloat = (controls ? 44 : 0) + (diagnostics ? 36 : 0) + 90
        let available = expanded ? max(1, h-footer) : top
        more.frame = layout.actionFrame(width: w, expanded: expanded, available: available)
        surface.bringSubviewToFront(more)
        // Keep the chevron in place when the candidates expand.
        let arrowY = min(center, more.bounds.midY)
        chevron.frame = CGRect(x: 0, y: snap(arrowY-11), width: more.bounds.width, height: 22)
        chevron.image = UIImage(systemName: expanded ? "chevron.up" : "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium))
        more.accessibilityLabel = expanded ? "收起候选" : "展开候选"
        divider.frame = CGRect(x: more.frame.minX, y: snap(expanded ? max(0, arrowY-17) : layout.dividerY),
                               width: 1, height: expanded ? min(34, available) : layout.divider)
        pullDown.isEnabled = !expanded
        stepper.isHidden = !controls
        presets.isHidden = !controls
        dimensions.isHidden = !diagnostics
        if expanded {
            let start = h - footer
            if controls {
                presets.frame = CGRect(x: 10, y: start+3, width: w-124, height: 32)
                presets.selectedSegmentIndex = KeyboardHeight.presets.firstIndex(of: sizing.value)
                    ?? UISegmentedControl.noSegment
                stepper.frame = CGRect(x: w-104, y: start+3, width: 94, height: 32)
                let current = sizing.value == 0 ? Int(h.rounded()) : sizing.value
                if stepper.value != Double(current) { stepper.value = Double(current) }
                stepper.accessibilityValue = "\(Int(stepper.value)) 点"
            }
            let area = view.safeAreaInsets
            let root = view.bounds
            let source = manualHeight.map { "请求 \(Int($0.constant))" } ?? "系统自动"
            let rootSize = "\(Int(root.width.rounded())) × \(Int(root.height.rounded()))"
            let content = "\(Int(w.rounded())) × \(Int(h.rounded()))"
            let safe = "安全区 上 \(Int(area.top.rounded())) / 下 \(Int(area.bottom.rounded()))"
            dimensions.frame = CGRect(x: 14, y: h-126, width: w-28, height: 35)
            dimensions.text = "\(source)　根视图 \(rootSize)　内容 \(content) pt\n\(safe) pt"
        }
        adaptiveLabel.isHidden = !expanded
        adaptive.isHidden = !expanded
        resetTouch.isHidden = !expanded
        adaptiveLabel.frame = CGRect(x: 14, y: h-90, width: max(1, w-146), height: 44)
        resetTouch.frame = CGRect(x: w-128, y: h-90, width: 56, height: 44)
        adaptive.frame = CGRect(x: w-66, y: h-84, width: 51, height: 31)
        touchLabel.isHidden = !expanded
        touchSwitch.isHidden = !expanded
        testFeedback.isHidden = !expanded
        touchLabel.frame = CGRect(x: 14, y: h-46, width: max(1, w-146), height: 44)
        testFeedback.frame = CGRect(x: w-128, y: h-46, width: 56, height: 44)
        touchSwitch.frame = CGRect(x: w-66, y: h-40, width: 51, height: 31)
        layoutCandidates(layout, available: available)
        for (r,row) in keys.enumerated() {
            for (j,b) in row.enumerated() {
                b.isHidden = expanded
                let (x, width) = page.column(j, row: r, count: row.count, width: w)
                let rowFrame = layout.row(r, scale: pixels)
                b.capFrame = CGRect(x: snap(x), y: rowFrame.y, width: snap(x+width)-snap(x), height: rowFrame.height)
                let k = b.accessibilityIdentifier
                let size: CGFloat
                if k == "拼音" { size = 14 }
                else if k == "#+=" || (r == 2 && k == "123") { size = 16 }
                else if r == 3 { size = 18 }
                else { size = min(page == .pinyin ? 24 : 22, layout.pitch * 0.57) }
                b.titleLabel?.font = .systemFont(ofSize: size)
            }
        }
        let hits = KeyboardMetrics.hitFrames(keys.map { $0.map { $0.capFrame } }, width: w, height: h)
        for (r, row) in keys.enumerated() {
            for (j, key) in row.enumerated() {
                key.place(in: hits[r][j], radius: min(7 * scale, key.capFrame.height * 0.20))
                if key.accessibilityIdentifier == "空格" {
                    let face = key.convert(key.capFrame, from: surface)
                    badge.frame = CGRect(x: face.maxX-21, y: face.maxY-19, width: 17, height: 17)
                }
            }
        }
        surface.cells = expanded ? [] : keys
    }

    private func layoutCandidates(_ layout: KeyboardMetrics, available: CGFloat) {
        let top = layout.header
        let scale = min(1.08, surface.bounds.width / 402)
        let pixels = max(1, traitCollection.displayScale)
        func snap(_ p: CGFloat) -> CGFloat { (p * pixels).rounded() / pixels }
        UIView.performWithoutAnimation { [self] in
            bar.frame = CGRect(x: 0, y: 0, width: more.frame.minX, height: available)
            bar.alwaysBounceHorizontal = !expanded
            bar.alwaysBounceVertical = expanded
            bar.showsVerticalScrollIndicator = expanded
            let cellH = expanded ? min(44, layout.pitch) : top
            firstBackground.isHidden = raw.isEmpty || choices.isEmpty
            var cx: CGFloat = 0
            var cy: CGFloat = 0
            for (index,b) in choices.enumerated() {
                b.lift = expanded ? 0 : top / 2 - layout.center
                let title = (b.currentTitle ?? "") as NSString
                let ink = title.size(withAttributes: [.font: b.titleLabel?.font ?? UIFont.systemFont(ofSize: 19)]).width
                let slot = min(41 * scale, bar.bounds.width / 8)
                let cw = min(bar.bounds.width, max(slot, ink + 18 * scale))
                if expanded && cx + cw > bar.bounds.width && cx > 0 { cx = 0; cy += cellH }
                b.frame = CGRect(x: cx, y: cy, width: cw, height: cellH)
                b.layoutIfNeeded()
                if index == 0 && !raw.isEmpty {
                    firstBackground.backgroundColor = traitCollection.userInterfaceStyle == .dark
                        ? UIColor.white.withAlphaComponent(0.16) : UIColor.white.withAlphaComponent(0.76)
                    firstBackground.frame = CGRect(x: cx+6, y: expanded ? 3 : snap(layout.highlightY),
                        width: max(1, cw-12), height: expanded ? cellH-6 : layout.highlight)
                }
                cx += cw
            }
            bar.contentSize = CGSize(width: expanded ? bar.bounds.width : cx, height: cy + cellH)
            bar.layoutIfNeeded()
        }
    }

    private struct KeyAppearance: Equatable {
        let dark, combo, locked, send, activeSend: Bool
    }
    private var lastPaint: KeyAppearance?

    private func paint() {
        let dark = traitCollection.userInterfaceStyle == .dark
        let send = textDocumentProxy.returnKeyType == .send
        let activeSend = send && (!raw.isEmpty || textDocumentProxy.hasText)
        let state = KeyAppearance(dark: dark, combo: combo, locked: mode == 2,
                                  send: send, activeSend: activeSend)
        guard state != lastPaint else { return }
        lastPaint = state
        // The host supplies the continuous material above and below the keys.
        let icons = ["地球":"globe", "⇧": mode == 2 ? "capslock.fill" : (combo ? "shift.fill" : "shift"),
                     "⌫":"delete.left", "↵": send ? "arrow.up" : "return"]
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
            b.capColor = active ? .systemGreen : green
                ? (dark ? UIColor(red:0.19,green:0.34,blue:0.26,alpha:1) : UIColor(red:0.83,green:0.93,blue:0.85,alpha:1))
                : (dark ? UIColor(white:0.31,alpha:1) : .white)
            b.setTitleColor(.label,for:.normal)
            b.setTitleColor(.label,for:.highlighted)
            if k == "↵" { b.isEnabled = !send || activeSend }
            if let icon = icons[k] {
                if k == "↵" && send {
                    b.capColor = activeSend ? UIColor(displayP3Red: 52/255, green: 120/255, blue: 246/255, alpha: 1)
                        : UIColor.label.withAlphaComponent(0.15)
                    b.tintColor = activeSend ? .white : .tertiaryLabel
                } else { b.tintColor = .label }
                b.showGlyph(icon, fallback: label)
            } else {
                let printed: String
                switch label {
                case "，": printed = ","
                case "：": printed = ":"
                case "；": printed = ";"
                case "（": printed = "("
                case "）": printed = ")"
                case "？": printed = "?"
                case "！": printed = "!"
                default: printed = label
                }
                b.setTitle(k == "空格" ? "" : printed, for: .normal)
            }
            b.accessibilityLabel = names[k] ?? label
        }
    }
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        lastPaint = nil
        if isViewLoaded { paint() }
    }
    private func call(_ name: String) -> JSValue? {
        guard ready else { return nil }
        guard let function = js.objectForKeyedSubscript(name), function.isObject,
              let value = function.call(withArguments: [raw]), !value.isUndefined, !value.isNull else { return nil }
        return value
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

    // Reuse the first screens of candidates. A keystroke must not allocate
    // and lay out every single-character match in a large syllable bucket.
    private func refresh() {
        updateMarkedPreview()
        let wasExpanded = expanded
        expanded = false
        configureTouch()
        paint()
        let list = call("candidates")?.toArray() as? [[Any]] ?? []
        candidates = list.compactMap { entry in
            guard let word = entry.first as? String, let n = entry.last as? Int else { return nil }
            return (word, n)
        }
        // Partial matches are selectable, but space commits the entire input.
        // Always show that exact action first, including undecodable suffixes.
        if !raw.isEmpty, candidates.first?.count != raw.count {
            candidates.insert((fullConversion(), raw.count), at: 0)
        }
        let count = min(candidates.count, UIAccessibility.isVoiceOverRunning ? candidates.count : initialChoices)
        UIView.performWithoutAnimation {
            for button in choices where button.isTracking { button.cancelTracking(with: nil) }
            while choices.count > count {
                let button = choices.removeLast()
                button.isHidden = true
                if choicePool.count < initialChoices { choicePool.append(button) }
                else { button.removeFromSuperview() }
            }
            showChoices(upTo: count)
            bar.setContentOffset(.zero, animated: false)
        }
        // Typing changes candidate widths only. Avoid relaying out the whole
        // key grid and resetting its touch frames for every letter.
        if wasExpanded || more.frame.minX <= 0 || surface.cells.isEmpty {
            view.setNeedsLayout()
        } else {
            let layout = KeyboardMetrics(height: surface.bounds.height, compact: compact, rounded: rounded)
            layoutCandidates(layout, available: layout.header)
        }
    }

    // Keep each visible slot in place. System buttons crossfade titles on reuse.
    private func showChoices(upTo limit: Int) {
        for i in 0..<min(limit, candidates.count) {
            let item = candidates[i]
            let b: CandidateButton
            if i < choices.count {
                b = choices[i]
            } else {
                if let reused = choicePool.popLast() {
                    b = reused
                } else {
                    b = CandidateButton(type: .custom)
                    b.titleLabel?.font = .systemFont(ofSize: 19)
                    b.titleLabel?.adjustsFontSizeToFitWidth = true
                    b.addTarget(self, action: #selector(pickCandidate(_:)), for: .touchUpInside)
                    bar.addSubview(b)
                }
                b.tag = i
                choices.append(b)
            }
            if b.currentTitle != item.word { b.setTitle(item.word, for: .normal) }
            b.setTitleColor(item.count == -1 ? .systemGreen : .label, for: .normal)
            b.isHidden = false
        }
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        guard scrollView === bar, choices.count < candidates.count else { return }
        showChoices(upTo: candidates.count)
        view.setNeedsLayout()
    }

    @objc private func pickCandidate(_ button: UIButton) {
        stopDeleting()
        guard !syncDocument() else { return }
        let i = button.tag
        guard choices.indices.contains(i), choices[i] === button, candidates.indices.contains(i) else { return }
        let (word, n) = candidates[i]
        guard n >= -1, n <= raw.count else { return }
        tapFeedback()
        if n == -1 {
            if let json = call("persistAction")?.toString() {
                UserDefaults.standard.set(json, forKey: "leaf.manual.v1")
            }
        } else {
            _ = js.objectForKeyedSubscript("recordPick")?.call(withArguments: [raw, word, n])
            confirmTouches(n)
            raw.removeFirst(n)
            accept(word)
        }
        refresh()
    }

    private func fullConversion() -> String {
        call("first")?.toString() ?? raw.lowercased()
    }

    private func commit() {
        guard !raw.isEmpty else { return }
        // A full-length character can also come from the supplementary
        // character list even if the main decoder has no complete path.
        let word = candidates.first.flatMap { $0.count == raw.count ? $0.word : nil } ?? fullConversion()
        _ = js.objectForKeyedSubscript("recordPick")?.call(withArguments:[raw,word,raw.count])
        confirmTouches(raw.count)
        raw = ""
        accept(word)
    }
    @discardableResult
    private func erase() -> Bool {
        if raw.isEmpty {
            model?.invokeMethod("clear", withArguments: [])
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
            if adaptive.isOn {
                model?.invokeMethod("erase", withArguments: [raw.count, ProcessInfo.processInfo.systemUptime])
            }
            raw.removeLast()
        }
        refresh()
        return true
    }
    private func stopDeleting() {
        timer?.invalidate()
        timer = nil
    }

    @objc private func down(_ b: UIButton) {
        guard let k = b.accessibilityIdentifier, b.isEnabled, !expanded else { return }
        syncDocument()
        // A new keystroke ends any overlapping deletion before it can
        // remove the new letter, even if the previous finger is still down.
        stopDeleting()
        if k == "⇧" { held = true; used = false; paint(); return }
        if held { used = true }
        last = 0
        if let next = page.destination(k) {
            model?.invokeMethod("clear", withArguments: [])
            page = next
            mode = 0
            held = false
            rebuild()
            return
        }
        switch k {
        case "⌫":
            if mode == 1 { mode = 0 }
            let document = textDocumentProxy.documentIdentifier
            guard erase(), document == textDocumentProxy.documentIdentifier else { return }
            let t = Timer(timeInterval: 0.085, repeats: true) { [weak self] tick in
                guard let self, self.timer === tick, !self.expanded,
                      document == self.textDocumentProxy.documentIdentifier, self.erase() else {
                    tick.invalidate()
                    return
                }
            }
            t.fireDate = Date(timeIntervalSinceNow:0.42)
            RunLoop.main.add(t,forMode:.common)
            timer = t
            return // erase() has already refreshed the preview and candidates.
        case "空格":
            if raw.isEmpty { textDocumentProxy.insertText(" ") } else { commit() }
        case "，","↵":
            commit()
            textDocumentProxy.insertText(k == "↵" ? "\n" : (combo ? "。" : "，"))
        default:
            if page == .pinyin {
                if raw.count >= 36 { commit() }
                _ = call("cancelLearning")
                raw += combo && (groups[k] != nil || vowels.contains(k)) ? k.uppercased() : k
            } else { commit(); textDocumentProxy.insertText(k) }
        }
        if mode == 1 { mode = 0 }
        refresh()
    }
    @objc private func up(_ b: UIButton) {
        if b.accessibilityIdentifier == "⇧" && held && !used {
            let now = ProcessInfo.processInfo.systemUptime
            mode = mode == 2 ? 0 : mode == 1 ? (now-last < 0.36 ? 2 : 0) : 1
            last = mode == 1 ? now : 0
        }
        cancel(b)
    }
    @objc private func cancel(_ b: UIButton) {
        if b.accessibilityIdentifier == "⇧" { held = false; paint() }
        if b.accessibilityIdentifier == "⌫" { stopDeleting() }
    }
    // Document changes also matter with an empty preedit. A repeat timer,
    // a pending correction or a manual word proposal can outlive marked text.
    @discardableResult
    private func syncDocument() -> Bool {
        let id = textDocumentProxy.documentIdentifier
        let previous = activeDocument
        activeDocument = id
        guard let previous, previous != id else { return false }
        resetInput()
        refresh()
        return true
    }

    private func resetInput() {
        surface.releaseLetters()
        stopDeleting()
        held = false
        used = false
        mode = 0
        last = 0
        markedDocument = nil
        markedPreview = ""
        raw = ""
        model?.invokeMethod("clear", withArguments: [])
        _ = call("cancelLearning")
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        if isViewLoaded, !syncDocument() { paint() }
    }

    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        if isViewLoaded { syncDocument() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        feedback = nil
        let ownsMark = markedDocument == textDocumentProxy.documentIdentifier
        resetInput()
        activeDocument = nil
        if ownsMark { textDocumentProxy.unmarkText() }
        page = .pinyin
        rebuild()
    }
}
