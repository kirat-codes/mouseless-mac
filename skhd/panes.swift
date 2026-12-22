// panes: finds what can scroll in the focused window and puts the pointer in it, because
// Neru scrolls whatever is under the pointer.
//   panes start | next | prev | 1-9      panes list [pid]  (print only)
import AppKit

struct Pane { var r: CGRect, at: CGPoint, why: String }
struct Node { var role = "", r = CGRect.zero, kids: [AXUIElement] = [], classes: [String] = [] }

func ax(_ e: AXUIElement, _ k: String) -> CFTypeRef? {
  var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, k as CFString, &v) == .success ? v : nil
}
let keys = ["AXRole", "AXPosition", "AXSize", "AXChildren", "AXDOMClassList"] as CFArray
func read(_ e: AXUIElement) -> Node {     // one round trip per element
  var out: CFArray?, n = Node()
  guard AXUIElementCopyMultipleAttributeValues(e, keys, [], &out) == .success, let a = out as? [AnyObject] else { return n }
  n.role = a[0] as? String ?? ""; n.kids = a[3] as? [AXUIElement] ?? []; n.classes = a[4] as? [String] ?? []
  if CFGetTypeID(a[1]) == AXValueGetTypeID() { AXValueGetValue(a[1] as! AXValue, .cgPoint, &n.r.origin) }
  if CFGetTypeID(a[2]) == AXValueGetTypeID() { AXValueGetValue(a[2] as! AXValue, .cgSize, &n.r.size) }
  return n
}
func big(_ r: CGRect) -> Bool { r.width >= 120 && r.height >= 90 }

/// Web apps don't say what scrolls, but their class names usually do.
func scrollClass(_ c: [String]) -> Bool {
  if c.contains(where: { $0.hasSuffix("overflow-visible") && !$0.contains(":") }) { return false }
  return c.contains { $0.range(of: #"^overflow(-y)?-(auto|scroll)$|(^|[-_])scroll(er|able|area|view|container)?$|scrollable-element|scrollbar__hider"#,
                               options: [.regularExpression, .caseInsensitive]) != nil }
}

var found: [(r: CGRect, why: String)] = [], left = 4000
let deadline = Date().addingTimeInterval(0.6)      // a huge page must not hold up the key
/// iPad-style apps (WhatsApp) have no scroll areas, but whatever scrolls offers "scroll by page".
func pages(_ e: AXUIElement) -> Bool {
  var a: CFArray?; AXUIElementCopyActionNames(e, &a)
  return (a as? [String] ?? []).contains { $0 == "AXScrollDownByPage" || $0 == "AXScrollUpByPage" }
}
func walk(_ n: Node, _ clip: CGRect, _ above: [CGRect], _ web: Bool = false) {
  let web = web || n.role == "AXWebArea"
  if above.count > 60 || left < 0 || Date() > deadline { return }
  let r = n.r.intersection(clip)
  if n.role == "AXScrollArea" { found.append((r, "native")) } else if scrollClass(n.classes) { found.append((r, "class")) }
  var past = 0, kids: [Node] = []
  let native = !web && n.role != "AXScrollArea"
  for k in n.kids.prefix(80) {
    left -= 1; let c = read(k)
    if c.r.height > 0, c.r.minY >= n.r.maxY + 4 { past += 1 }
    if !big(c.r.intersection(clip)) { continue }
    if native, c.role == "AXGroup", pages(k) { found.append((c.r.intersection(clip), "pages")); continue }   // its children inherit the action
    kids.append(c)
  }
  // Children below my own bottom edge: something clips me. It is the outermost box ending on that same edge.
  if web, past > 1 {
    let box = above.reversed().prefix { abs($0.maxY - r.maxY) < 3 }.last ?? r
    found.append((box, "overflow"))
  }
  for k in kids { walk(k, clip, above + [r], web) }
}

/// The spot closest to the middle of a pane that no pane inside it covers.
func spot(_ r: CGRect, _ inner: [CGRect]) -> (CGPoint, Double) {
  var best: CGPoint?, free = 0.0, d = Double.infinity
  for i in 0..<12 { for j in 0..<12 {
    let p = CGPoint(x: r.minX + r.width * (Double(i) + 0.5) / 12, y: r.minY + r.height * (Double(j) + 0.5) / 12)
    if inner.contains(where: { $0.contains(p) }) { continue }
    free += 1; let away = hypot(p.x - r.midX, p.y - r.midY)
    if away < d { d = away; best = p }
  } }
  return (inner.isEmpty ? CGPoint(x: r.midX, y: r.midY) : best ?? .zero, free / 144)
}
func panes(_ window: AXUIElement) -> [Pane] {
  let root = read(window); walk(root, root.r, [])
  func same(_ a: CGRect, _ b: CGRect) -> Bool {
    let i = a.intersection(b); return !i.isNull && i.width * i.height > 0.88 * max(a.width * a.height, b.width * b.height) }
  var u: [(r: CGRect, why: String)] = []
  for f in found where big(f.r) && !u.contains(where: { same($0.r, f.r) }) { u.append(f) }
  var out: [Pane] = []
  for f in u {
    let (p, free) = spot(f.r, u.map(\.r).filter { $0 != f.r && f.r.insetBy(dx: -4, dy: -4).contains($0) })
    if free > 0.15 { out.append(Pane(r: f.r, at: p, why: f.why)) }     // else it is only a frame around other panes
  }
  return out.sorted { abs($0.r.minX - $1.r.minX) > 20 ? $0.r.minX < $1.r.minX : $0.r.minY < $1.r.minY }
}

/// A small number on every pane and a thin outline on the active one. No fades, gone after a moment.
func show(_ all: [Pane], _ on: Int) {
  let app = NSApplication.shared; app.setActivationPolicy(.accessory)
  let top = NSScreen.screens[0].frame.maxY
  var keep: [NSPanel] = []
  for (i, p) in all.enumerated() {
    let w = NSPanel(contentRect: NSRect(x: p.r.minX, y: top - p.r.maxY, width: p.r.width, height: p.r.height),
                    styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    w.isOpaque = false; w.backgroundColor = .clear; w.ignoresMouseEvents = true; w.level = .screenSaver
    w.animationBehavior = .none; w.hasShadow = false      // panels zoom and fade in by default
    w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
    let v = NSView(), color = i == on ? NSColor.systemOrange : NSColor.systemGray
    v.wantsLayer = true; w.contentView = v
    v.layer?.borderWidth = i == on ? 2 : 0; v.layer?.borderColor = color.cgColor; v.layer?.cornerRadius = 8
    let t = NSTextField(labelWithString: " \(i + 1) ")
    t.font = .monospacedSystemFont(ofSize: 12, weight: .semibold); t.textColor = .white
    t.drawsBackground = true; t.backgroundColor = color; t.sizeToFit()
    t.setFrameOrigin(NSPoint(x: 8, y: p.r.height - t.frame.height - 8)); v.addSubview(t)
    w.orderFrontRegardless(); keep.append(w)
  }
  DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { exit(0) }
  app.run()
}

let arg = CommandLine.arguments.dropFirst().first ?? "start"
if arg == "show" {     // started by the key press below, so the key itself never waits for the drawing
  let n = CommandLine.arguments.dropFirst(2).compactMap(Double.init)
  let rects = stride(from: 1, to: n.count - 3, by: 4).map { CGRect(x: n[$0], y: n[$0 + 1], width: n[$0 + 2], height: n[$0 + 3]) }
  show(rects.map { Pane(r: $0, at: .zero, why: "") }, Int(n[0])); exit(0)
}
// Fast Tabs queue up here; the file also remembers which outline is on screen, to replace it.
let note = open("/tmp/panes-\(getuid())", O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
if arg != "list" { flock(note, LOCK_EX) }
let pid = (arg == "list" ? CommandLine.arguments.dropFirst(2).first.flatMap(pid_t.init) : nil)
  ?? NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0
let app = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(app, 0.6)
guard let window = ax(app, kAXFocusedWindowAttribute) else { exit(0) }
let all = panes(window as! AXUIElement)
if arg == "list" { for (i, p) in all.enumerated() { print(i + 1, p.r, "point", p.at, p.why) }; exit(0) }
func point(_ p: CGPoint) { CGWarpMouseCursorPosition(p); CGAssociateMouseAndMouseCursorPosition(1) }
if all.isEmpty {                 // nothing found: the middle of the window is the best guess
  if arg == "start" { let r = read(window as! AXUIElement).r; point(CGPoint(x: r.midX, y: r.midY)) }
  exit(0)
}

let mouse = CGEvent(source: nil)?.location ?? .zero
let here = all.indices.filter { all[$0].r.contains(mouse) }.min { all[$0].r.width * all[$0].r.height < all[$1].r.width * all[$1].r.height }
var to = here ?? 0
switch arg {
case "next": to = here.map { ($0 + 1) % all.count } ?? 0
case "prev": to = here.map { ($0 + all.count - 1) % all.count } ?? 0
case "start": to = all.indices.max { all[$0].r.width * all[$0].r.height < all[$1].r.width * all[$1].r.height }!
default: guard let n = Int(arg), all.indices.contains(n - 1) else { exit(0) }; to = n - 1
}
point(all[to].at)
if all.count == 1 { exit(0) }    // nothing to switch between, nothing to show
let p = Process(); p.executableURL = Bundle.main.executableURL
p.arguments = ["show", String(to)] + all.flatMap { [$0.r.minX, $0.r.minY, $0.r.width, $0.r.height].map { String(Int($0)) } }
p.standardInput = FileHandle.nullDevice; p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
var buf = [UInt8](repeating: 0, count: 16)
let got = pread(note, &buf, 15, 0)
if (try? p.run()) != nil {
  if got > 0, let old = pid_t(String(decoding: buf[..<got], as: UTF8.self)) {
    var name = [CChar](repeating: 0, count: 64); proc_name(old, &name, 64)
    if String(cString: name) == "panes" { kill(old, SIGTERM) }      // the number may belong to something else by now
  }
  ftruncate(note, 0); let s = String(p.processIdentifier); pwrite(note, s, s.utf8.count, 0)
}
