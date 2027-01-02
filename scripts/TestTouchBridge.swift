import Foundation
import JavaScriptCore

// Check the actual NSArray / NSNumber bridge used by the keyboard against
// the bundled decoder. Node-only tests cannot verify this conversion.
let js = JSContext()!
for name in ["lex", "engine", "touch"] {
    js.evaluateScript(try String(contentsOfFile: name + ".js", encoding: .utf8))
    precondition(js.exception == nil, "Could not evaluate " + name)
}
let model = js.objectForKeyedSubscript("touchModel")!
func pick(_ x: Double, _ raw: String = "") -> String {
    let nearby: [[Any]] = [["k", x, 0.0], ["i", x - 1, 0.0]]
    let args: [Any] = [nearby, raw, false, false, 1.0]
    let result = model.invokeMethod("pick", withArguments: args)
    precondition(js.exception == nil, "Letter scoring threw an exception")
    return result?.toString() ?? ""
}
precondition(pick(0.47, "q") == "i")
model.invokeMethod("clear", withArguments: [])
precondition(pick(0.54) == "i")
var saved = ""
for _ in 0..<16 {
    precondition(pick(0.20) == "k")
    saved = model.invokeMethod("confirm", withArguments: ["k", 1]).toString()
}
precondition(!saved.isEmpty && pick(0.54) == "k")
model.invokeMethod("restore", withArguments: ["[]"])
precondition(pick(0.54) == "i")
model.invokeMethod("restore", withArguments: [saved])
precondition(pick(0.54) == "k")
print("Swift / JavaScriptCore touch checks passed")
