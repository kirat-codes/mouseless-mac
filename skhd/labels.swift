// labels: hands Neru a better list of things to label.
//   labels click     the focused window; in Electron apps also the icons the app never tells macOS about
//   labels notify    only notification banners and their buttons, or Notification Center when there are none
//   add --dry to print the targets
import AppKit

struct Hints: Codable { var hints: [Target] }
struct Target: Codable { var x, y, width, height: Double; var role: String?, title: String?, description: String?
  var r: CGRect { CGRect(x: x, y: y, width: width, height: height) } }

@discardableResult func neru(_ a: [String], _ input: Data? = nil) -> Data {
  let p = Process(), out = Pipe(), into = Pipe()
  p.executableURL = URL(fileURLWithPath: ["/opt/homebrew/bin/neru", "/usr/local/bin/neru"].first { FileManager.default.isExecutableFile(atPath: $0) } ?? "/usr/bin/false")
  p.arguments = a; p.standardOutput = out; p.standardError = FileHandle.nullDevice; p.standardInput = into
  guard (try? p.run()) != nil else { return Data() }
  if let input { into.fileHandleForWriting.write(input) }
  try? into.fileHandleForWriting.close()
  let d = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit(); return d
}
func scan(_ strategy: String) -> [Target] {
  (try? JSONDecoder().decode(Hints.self, from: neru(["query", "hints", "--json", "--strategy", strategy])))?.hints ?? []
}
let dry = CommandLine.arguments.contains("--dry")
func label(_ t: [Target]) {
  let d = try! JSONEncoder().encode(Hints(hints: t))
  if dry { print(String(decoding: d, as: UTF8.self)) } else { neru(["hints", "--targets", "-", "--action", "left_click"], d) }
}
func point(_ p: CGPoint) { if !dry { CGWarpMouseCursorPosition(p); CGAssociateMouseAndMouseCursorPosition(1) } }

// MARK: click
func click() {
  // pressed again while labels are up: pixel mode
  let pixels = ["hints", "--action", "left_click", "--strategy", "segment"]
  if !dry, String(decoding: neru(["status"]), as: UTF8.self).range(of: #"Mode:\s*hints"#, options: .regularExpression) != nil { neru(pixels); return }
  neru(["action", "move_mouse", "--window"])
  let app = NSWorkspace.shared.frontmostApplication?.bundleURL?.appendingPathComponent("Contents/Frameworks/Electron Framework.framework")
  guard let app, FileManager.default.fileExists(atPath: app.path) else { neru(["hints", "--action", "left_click", "--strategy", "axtree"]); return }
  var named: [Target] = [], seen: [Target] = []
  DispatchQueue.concurrentPerform(iterations: 2) { if $0 == 0 { named = scan("axtree") } else { seen = scan("contour") } }
  if named.isEmpty { neru(pixels); return }
  // An icon on screen that has no label of its own: a cross inside a tab, say
  let icons = seen.filter { s in
    let r = s.r, c = CGPoint(x: r.midX, y: r.midY)
    return (9...32).contains(r.width) && (9...32).contains(r.height) && (0.6...1.7).contains(r.width / r.height)
      && !named.contains { $0.width <= 60 && $0.height <= 60 && $0.r.insetBy(dx: -2, dy: -2).contains(c) }
  }
  label(named + icons)
}

// MARK: notify
func ax(_ e: AXUIElement, _ k: String) -> CFTypeRef? {
  var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, k as CFString, &v) == .success ? v : nil
}
func frame(_ e: AXUIElement) -> CGRect {
  var r = CGRect.zero
  if let p = ax(e, "AXPosition") { AXValueGetValue(p as! AXValue, .cgPoint, &r.origin) }
  if let s = ax(e, "AXSize") { AXValueGetValue(s as! AXValue, .cgSize, &r.size) }
  return r
}
func banners() -> [Target] {
  var out: [Target] = []
  func walk(_ e: AXUIElement, _ depth: Int, _ inside: Bool) {
    if depth > 16 { return }
    let role = ax(e, "AXRole") as? String ?? "", sub = ax(e, "AXSubrole") as? String ?? ""
    let banner = sub.hasPrefix("AXNotificationCenter"), r = frame(e)
    if r.width > 8, r.height > 8, banner || inside && ["AXButton", "AXMenuButton", "AXPopUpButton", "AXTextField"].contains(role) {
      out.append(Target(x: r.minX, y: r.minY, width: r.width, height: r.height, role: "ax:" + role, title: ax(e, "AXTitle") as? String, description: ax(e, "AXDescription") as? String))
    }
    for k in ax(e, "AXChildren") as? [AXUIElement] ?? [] { walk(k, depth + 1, inside || banner) }
  }
  for a in NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.notificationcenterui") {
    let app = AXUIElementCreateApplication(a.processIdentifier); AXUIElementSetMessagingTimeout(app, 0.5)
    // widgets on the desktop are windows of the same app; banners sit in the system dialog
    for w in ax(app, "AXWindows") as? [AXUIElement] ?? [] where ax(w, "AXSubrole") as? String == "AXSystemDialog" { walk(w, 0, false) }
  }
  return out
}
/// Notification Center opens from the clock in the menu bar.
func openCenter() {
  for a in NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.controlcenter") {
    guard let bar = ax(AXUIElementCreateApplication(a.processIdentifier), "AXExtrasMenuBar") else { continue }
    for i in ax(bar as! AXUIElement, "AXChildren") as? [AXUIElement] ?? [] where ax(i, "AXIdentifier") as? String == "com.apple.menuextra.clock" {
      AXUIElementPerformAction(i, "AXPress" as CFString)
    }
  }
}
func notify() {
  var b = banners()
  if b.isEmpty {                                        // nothing popped up: show the older ones
    openCenter()
    for _ in 0..<10 where b.isEmpty { usleep(100_000); b = banners() }
    if !b.isEmpty { usleep(250_000); b = banners() }    // it slides in, so read the final spots
  }
  guard let first = b.first else { return }
  point(CGPoint(x: first.r.midX, y: first.r.midY))      // Neru labels the screen the pointer is on
  label(b)
}

switch CommandLine.arguments.dropFirst().first {
case "click": click()
case "notify": notify()
default: print("usage: labels click|notify [--dry]"); exit(1)
}
