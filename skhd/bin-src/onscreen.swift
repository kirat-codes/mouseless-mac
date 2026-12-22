// onscreen: print the ids of normal windows macOS is showing right now, one per line.
// heal.sh compares this with yabai's list to spot windows yabai has lost.
// onscreen --answers <pid>: exit 0 if that app answers accessibility calls. If it is
// frozen, restarting yabai would not help.
import ApplicationServices
let args = CommandLine.arguments
if args.count == 3, args[1] == "--answers", let pid = Int32(args[2]) {
  let app = AXUIElementCreateApplication(pid); var v: CFTypeRef?
  AXUIElementSetMessagingTimeout(app, 0.4)
  let ok = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &v) == .success
  exit(ok && !((v as? [AXUIElement]) ?? []).isEmpty ? 0 : 1)
}
let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
for w in all where (w[kCGWindowLayer as String] as? Int) == 0 {
  let b = w[kCGWindowBounds as String] as? [String: Double] ?? [:]
  if (b["Width"] ?? 0) > 100, (b["Height"] ?? 0) > 100, let id = w[kCGWindowNumber as String] as? Int { print(id) }
}
