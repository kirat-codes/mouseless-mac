// unfullscreen <pid>: take that app's fullscreen window out of native (green button)
// fullscreen (only its focused window) through accessibility. Runs in its own process, so a slow app can't
// freeze yabai.
import ApplicationServices
guard CommandLine.arguments.count == 2, let pid = Int32(CommandLine.arguments[1]) else { print("usage: unfullscreen <pid>"); exit(1) }
let app = AXUIElementCreateApplication(pid)
func get(_ e: AXUIElement, _ k: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, k as CFString, &v) == .success ? v : nil }
var targets: [AXUIElement] = []
if let w = get(app, kAXFocusedWindowAttribute) { targets.append(w as! AXUIElement) }
for w in targets where (get(w, "AXFullScreen") as? Bool) == true {
  let r = AXUIElementSetAttributeValue(w, "AXFullScreen" as CFString, kCFBooleanFalse)
  exit(r == .success ? 0 : 2)
}
exit(3)   // no fullscreen window found
