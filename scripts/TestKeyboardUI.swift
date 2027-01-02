import UIKit

// Simulate a host editor without reading a real user's document. The keyboard
// itself uses its normal UIKit controls, embedded dictionary and JSContext.
@MainActor
private final class Editor: NSObject, UITextDocumentProxy {
    var documentIdentifier = UUID()
    var documentInputMode: UITextInputMode? { nil }
    var documentContextBeforeInput: String? { text + marked }
    var documentContextAfterInput: String? { "" }
    var selectedText: String? { nil }
    var returnKeyType: UIReturnKeyType = .default
    var text = ""
    var marked = ""
    var hasText: Bool { !text.isEmpty || !marked.isEmpty }
    func adjustTextPosition(byCharacterOffset offset: Int) {}
    func insertText(_ value: String) { marked = ""; text += value }
    func deleteBackward() { if !text.isEmpty { text.removeLast() } }
    func setMarkedText(_ value: String, selectedRange: NSRange) {
        precondition(selectedRange == NSRange(location: value.utf16.count, length: 0))
        marked = value
    }
    func unmarkText() { text += marked; marked = "" }
    func focus(_ value: String) { documentIdentifier = UUID(); text = value; marked = "" }
}

private final class TestController: KeyboardViewController {
    let editor = Editor()
    override var textDocumentProxy: UITextDocumentProxy { editor }
}

@main
final class TestApp: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options:
                     [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        DispatchQueue.main.async { self.runChecks() }
        return true
    }

    private func runChecks() {
        UserDefaults.standard.set(false, forKey: "leaf.keyHaptics.v1")
        let controller = TestController()
        let editor = controller.editor
        let view = controller.view!
        view.frame = CGRect(x: 0, y: 0, width: 402, height: 238)
        view.setNeedsLayout()
        view.layoutIfNeeded()
        func key(_ name: String) -> UIButton {
            for surface in view.subviews {
                for case let button as UIButton in surface.subviews where button.accessibilityIdentifier == name {
                    return button
                }
            }
            fatalError("Missing key " + name)
        }
        func tap(_ name: String) {
            let button = key(name)
            precondition(!button.isHidden && button.isEnabled, "Unavailable " + name)
            button.sendActions(for: .touchDown)
            button.sendActions(for: .touchUpInside)
            view.layoutIfNeeded()
        }
        let surface = key("q").superview!
        let bar = surface.subviews.compactMap { $0 as? UIScrollView }.first!
        func first() -> UIButton {
            bar.subviews.compactMap { $0 as? UIButton }.first { $0.tag == 0 && !$0.isHidden }!
        }
        for k in ["⇧", "⌫", "↵"] {
            let images = key(k).subviews.compactMap { $0 as? UIImageView }
            precondition(images.contains { !$0.isHidden && $0.image != nil && !$0.bounds.isEmpty }, "Blank " + k)
        }
        let arrow = key("candidateDisclosure")
        precondition(surface.hitTest(CGPoint(x: arrow.frame.minX+1, y: 1), with: nil) === arrow)
        let slot = first()
        for c in "nihao" {
            tap(String(c))
            precondition(first() === slot && !editor.marked.isEmpty && editor.text.isEmpty)
            precondition(slot.layer.animationKeys()?.isEmpty ?? true)
        }
        precondition(editor.marked == "ni’hao" && first().currentTitle == "你好")
        precondition(key("空格").subviews.compactMap { $0 as? UILabel }.contains { $0.text == "拼" && !$0.isHidden })
        tap("空格")
        precondition(editor.text == "你好" && editor.marked.isEmpty)
        for c in "nihao" { tap(String(c)) }
        let partial = bar.subviews.compactMap { $0 as? UIButton }.first { !$0.isHidden && $0.currentTitle == "你" }
        precondition(partial != nil)
        partial?.sendActions(for: .touchUpInside)
        precondition(editor.text == "你好你" && editor.marked == "hao")
        tap("空格")
        precondition(editor.text == "你好你好" && editor.marked.isEmpty)
        editor.text = "你好"
        for c in "niv" { tap(String(c)) }
        let shown = first().currentTitle!
        tap("空格")
        precondition(editor.text == "你好" + shown && editor.marked.isEmpty)
        for _ in 0..<10 { tap("n") }
        for _ in 0..<10 { tap("⌫") }
        precondition(editor.text == "你好" + shown && editor.marked.isEmpty)
        key("⇧").sendActions(for: .touchDown)
        tap("z")
        key("⇧").sendActions(for: .touchUpInside)
        precondition(editor.marked == "zh")
        tap("⌫")
        tap("a")
        precondition(editor.marked == "a")
        tap("⌫")
        tap("123"); tap("1"); tap("#+="); tap("#"); tap("拼音")
        precondition(editor.text.hasSuffix("1#"))
        tap("candidateDisclosure")
        precondition(key("q").isHidden && arrow.frame.height > 44)
        tap("candidateDisclosure")
        precondition(!key("q").isHidden)
        for c in "nih" { tap(String(c)) }
        tap("⇧"); tap("a")
        precondition(editor.marked == "ni’h‹a›")
        first().sendActions(for: .touchUpInside)
        precondition(editor.marked.isEmpty && editor.text.hasSuffix("你好"))
        editor.focus("")
        editor.returnKeyType = .send
        controller.textDidChange(nil)
        precondition(!key("↵").isEnabled)
        precondition(key("n").accessibilityActivate())
        precondition(key("↵").isEnabled && editor.marked == "n")
        let previous = first()
        editor.focus("fresh")
        previous.sendActions(for: .touchUpInside)
        precondition(editor.text == "fresh" && editor.marked.isEmpty)
        tap("n")
        precondition(editor.marked == "n")
        tap("⌫")
        key("⌫").sendActions(for: .touchDown)
        precondition(editor.text == "fres")
        // Change document without a delegate callback to exercise the timer's own check.
        editor.focus("protected")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
            precondition(editor.text == "protected")
            controller.selectionDidChange(nil)
            print("YePin keyboard UI checks passed")
            fflush(stdout)
            exit(0)
        }
    }
}
