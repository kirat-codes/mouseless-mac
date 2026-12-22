// wm: every window key in one small program. It talks straight to yabai's socket,
// so a key press costs one process instead of a dozen.
//   wm focus|place|move <left|down|up|right>      wm place <corner, third, max, restore ...>
//   wm send <1-9|next|prev>   wm desktop <new|remove>   wm shot <window|screen> [file]
import ApplicationServices
import Foundation

typealias J = [String: Any]
let bin = "/opt/homebrew/bin/yabai"

// MARK: talking to yabai

@discardableResult func sh(_ path: String, _ a: String...) -> String {
  let p = Process(), out = Pipe()
  p.executableURL = URL(fileURLWithPath: path); p.arguments = a
  p.standardOutput = out; p.standardError = FileHandle.nullDevice
  guard (try? p.run()) != nil else { return "" }
  let d = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
  return String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}
func pause(_ s: Double) { usleep(useconds_t(s * 1e6)) }
@discardableResult func until(_ limit: Double, _ done: () -> Bool) -> Bool {
  let end = Date().addingTimeInterval(limit)
  repeat { if done() { return true }; pause(0.03) } while Date() < end
  return false
}
func lock(_ name: String, _ limit: Double) {   // held until this process exits
  let fd = open("/tmp/wm-\(getuid()).\(name)", O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
  if !until(limit, { flock(fd, LOCK_EX | LOCK_NB) == 0 }) { exit(1) }
}

/// One message to yabai. nil = no answer (frozen or not running); starts with 7 = refused.
func raw(_ a: [String], _ limit: Double = 2) -> Data? {
  let s = socket(AF_UNIX, SOCK_STREAM, 0); defer { close(s) }
  var addr = sockaddr_un(); addr.sun_family = sa_family_t(AF_UNIX)
  withUnsafeMutableBytes(of: &addr.sun_path) { $0.copyBytes(from: "/tmp/yabai_\(NSUserName()).socket".utf8) }
  var wait = timeval(tv_sec: Int(limit), tv_usec: Int32(limit.truncatingRemainder(dividingBy: 1) * 1e6)), on: Int32 = 1
  setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &wait, socklen_t(MemoryLayout<timeval>.size))
  setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, &on, 4)
  let ok = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
    connect(s, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
  guard ok == 0 else { return nil }
  let body = a.reduce(Data()) { $0 + Data($1.utf8) + [0] } + [0]
  var n = Int32(body.count); let msg = Data(bytes: &n, count: 4) + body
  guard msg.withUnsafeBytes({ write(s, $0.baseAddress, msg.count) }) == msg.count else { return nil }
  shutdown(s, SHUT_WR)
  var out = Data(), buf = [UInt8](repeating: 0, count: 65536)
  while true {
    let r = read(s, &buf, buf.count)
    if r < 0 { return nil }; if r == 0 { return out }
    out += buf[0..<r]
  }
}
func restart(_ why: String) {
  func up() -> Bool { raw(["query", "--displays"], 0.4) != nil }
  lock("restart", 8)
  if why == "frozen", until(0.4, up) { return }   // someone else fixed it
  let line = "\(Date()) restarted yabai: \(why)\n", log = "/tmp/wm.log"
  if let f = fopen(log, "a") { fputs(line, f); fclose(f) }
  sh(bin, "--restart-service")
  until(5, up)
}
var rescued = false
func ask(_ a: [String]) -> Data? {
  if let d = raw(a) { return d.first == 7 ? nil : d }
  if rescued { return nil }
  rescued = true; restart("frozen")
  return a.contains("--toggle") ? nil : ask(a)      // a late toggle may still run: don't do it twice
}
func y(_ a: String...) { _ = ask(a) }
func list(_ a: String...) -> [J] {
  let j = ask(["query"] + a).flatMap { try? JSONSerialization.jsonObject(with: $0) }
  return j as? [J] ?? (j as? J).map { [$0] } ?? []
}
extension Dictionary where Key == String, Value == Any {
  func i(_ k: String) -> Int { self[k] as? Int ?? 0 }
  func s(_ k: String) -> String { self[k] as? String ?? "" }
  func b(_ k: String) -> Bool { self[k] as? Bool ?? false }
  var id: String { String(i("id")) }
  var rect: CGRect { let f = self["frame"] as? [String: Double] ?? [:]
    return CGRect(x: f["x"] ?? 0, y: f["y"] ?? 0, width: f["w"] ?? 0, height: f["h"] ?? 0) }
  var full: Bool { b("is-native-fullscreen") }
  /// A real window. Floating and always on top is picture-in-picture; tiled and on top is an app like Claude raising itself.
  var normal: Bool { b("is-visible") && s("subrole") == "AXStandardWindow" && (s("layer") == "normal" || !b("is-floating")) }
  var tiled: Bool { normal && !b("is-floating") }
}
func win(_ id: String) -> J { list("--windows", "--window", id).first ?? [:] }
func focus(_ id: String) { y("window", "--focus", id) }

// MARK: finding things

/// The focused window. Just after a desktop switch yabai has none for a moment,
/// so wait briefly, then take the top window on this desktop.
func current() -> J? {
  var w: J?
  until(0.3) { w = list("--windows", "--window").first; return w != nil }
  if let w { return w }
  guard let top = list("--windows", "--space").first(where: \.normal) else { return nil }
  focus(top.id); return top
}
/// The nearest rectangle in a direction. Drifting sideways counts double.
func nearest(_ from: CGRect, _ dir: String, _ all: [J], cone: Bool = false) -> J? {
  func score(_ r: CGRect) -> Double? {
    let dx = r.midX - from.midX, dy = r.midY - from.midY
    let (main, side) = ["left": (-dx, dy), "right": (dx, dy), "up": (-dy, dx), "down": (dy, dx)][dir] ?? (0, 0)
    return main > 20 && (!cone || main * 2 >= abs(side)) ? main + 2 * abs(side) : nil
  }
  return all.compactMap { w in score(w.rect).map { (w, $0) } }.min { $0.1 < $1.1 }?.0
}
func display(_ to: String) -> Int? {   // left/right/up/down, or a number
  let all = list("--displays")
  if let n = Int(to) { return min(n, all.count) }
  guard let here = list("--displays", "--display").first else { return nil }
  return nearest(here.rect, to, all, cone: true)?.i("index")
}

// MARK: accessibility

func ax(_ e: AXUIElement, _ k: String) -> CFTypeRef? {
  var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, k as CFString, &v) == .success ? v : nil
}
func app(_ pid: Int, _ limit: Float) -> AXUIElement {
  let a = AXUIElementCreateApplication(pid_t(pid)); AXUIElementSetMessagingTimeout(a, limit); return a
}
/// Windows that are on screen but that yabai lost when their app restarted.
func lost(_ all: [J]) -> [J] {
  let broken = all.filter { $0["has-ax-reference"] as? Bool == false }
  if broken.isEmpty { return [] }
  let shown = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [J] ?? []
  let ids = Set(shown.filter { $0.i("kCGWindowLayer") == 0 }.map { $0.i("kCGWindowNumber") })
  // an app that is itself frozen would not come back either
  return broken.filter { ids.contains($0.i("id")) && !((ax(app($0.i("pid"), 0.4), kAXWindowsAttribute) as? [Any]) ?? []).isEmpty }
}
/// Only a yabai restart brings a lost window back. The check costs ~75 ms, so focus
/// keys run it after they have moved focus, and it runs at most every 30 s.
func heal(_ all: [J]) {
  let stamp = "/tmp/wm-\(getuid()).checked"
  let last = (try? FileManager.default.attributesOfItem(atPath: stamp)[.modificationDate]) as? Date
  if let last, last.timeIntervalSinceNow > -30 { return }
  FileManager.default.createFile(atPath: stamp, contents: nil)
  let l = lost(all); if l.isEmpty { return }
  lock("window", 15)        // never in the middle of another key's move
  let free = list("--spaces").filter { !$0.full && $0.s("type") == "float" }
  restart("lost " + l.map { $0.s("app") }.joined(separator: ", "))
  until(2) { lost(list("--windows")).isEmpty }
  for s in free { y("space", String(s.i("index")), "--layout", "float") }      // a restart forgets these
  for w in all where w.b("is-floating") && !win(w.id).b("is-floating") { y("window", w.id, "--toggle", "float") }
}
/// Take a green-button fullscreen window back to a normal desktop and into the tiles.
func unfull(_ w: J) -> J {
  guard w.full else { return w }
  guard let e = ax(app(w.i("pid"), 3), kAXFocusedWindowAttribute) else { exit(1) }
  AXUIElementSetAttributeValue(e as! AXUIElement, "AXFullScreen" as CFString, kCFBooleanFalse)
  func space() -> J { list("--spaces", "--window", w.id).first ?? ["is-native-fullscreen": true] }
  if !until(4, { let n = win(w.id); return !n.full && n.b("is-visible") && !space().full }) { exit(1) }
  if space().s("type") == "bsp" {
    // yabai doesn't put it back into the layout by itself; float + unfloat does
    for _ in 1...3 {
      pause(0.2)
      let n = win(w.id), others = list("--windows", "--space", String(n.i("space"))).filter { $0.tiled && $0.id != w.id }
      if n.b("is-floating") || others.isEmpty || n.s("split-type") != "none" { break }
      retile(w.id)
    }
  }
  focus(w.id); return win(w.id)
}
func retile(_ id: String) { for _ in 1...2 { y("window", id, "--toggle", "float") } }

// MARK: Mission Control (yabai can't touch desktops while SIP is on)

let src = CGEventSource(stateID: .hidSystemState)
func key(_ code: Int, _ flags: CGEventFlags = []) {
  for down in [true, false] {
    let e = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(code), keyDown: down)
    e?.flags = flags; e?.post(tap: .cghidEventTap); pause(0.03)
  }
}
func mouse(_ t: CGEventType, _ p: CGPoint) {
  CGEvent(mouseEventSource: src, mouseType: t, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
}
func glide(_ a: CGPoint, _ b: CGPoint) {
  for i in 1...14 { let t = Double(i) / 14
    mouse(.leftMouseDragged, CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)); pause(0.015) }
}
func kids(_ e: AXUIElement) -> [AXUIElement] { ax(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
func names(_ e: AXUIElement) -> [String] { [kAXTitleAttribute, kAXDescriptionAttribute].compactMap { ax(e, $0) as? String } }
func frame(_ e: AXUIElement) -> CGRect? {
  guard let p = ax(e, kAXPositionAttribute), let s = ax(e, kAXSizeAttribute) else { return nil }
  var o = CGPoint.zero, z = CGSize.zero
  AXValueGetValue(p as! AXValue, .cgPoint, &o); AXValueGetValue(s as! AXValue, .cgSize, &z)
  return CGRect(origin: o, size: z)
}
func centre(_ e: AXUIElement?) -> CGPoint? { e.flatMap(frame).map { CGPoint(x: $0.midX, y: $0.midY) } }

struct Mission {
  let origin: CGPoint
  let dock = app(Int(sh("/usr/bin/pgrep", "-x", "Dock")) ?? 0, 1)
  /// This display's part of Mission Control; its Spaces Bar starts at the display's corner.
  var parts: (windows: [AXUIElement], bar: [AXUIElement])? {
    for m in kids(dock) where names(m).contains("Mission Control") {
      for g in kids(m) {
        guard let bar = kids(g).first(where: { names($0).contains("Spaces Bar") }),
              let l = kids(bar).first(where: { ax($0, kAXRoleAttribute) as? String == "AXList" }),
              let f = frame(l), abs(f.minX - origin.x) < 1, abs(f.minY - origin.y) < 1 else { continue }
        return (kids(g).filter { !names($0).contains("Spaces Bar") }.flatMap(kids), kids(l) + kids(bar))
      }
    }
    return nil
  }
  func button(_ name: String) -> AXUIElement? { parts?.bar.first { names($0).contains(name) } }
  func thumb(_ title: String) -> AXUIElement? {   // titles can be cut short; an exact one wins
    let all = (parts?.windows ?? []).map { ($0, names($0).first ?? "") }
    return (all.first { $0.1 == title } ?? all.filter { !$0.1.isEmpty && title.hasPrefix($0.1) }.max { $0.1.count < $1.1.count })?.0
  }
  func open() -> Bool { sh("/usr/bin/open", "-a", "Mission Control"); return until(2) { parts != nil } }
  func close() { key(53); until(1.5) { parts == nil }; pause(0.15) }
}
func say(_ s: String) { sh("/usr/bin/osascript", "-e", "display notification \"\(s)\" with title \"Window not moved\"") }

// MARK: the keys

let grids = ["left": "1:2:0:0:1:1", "right": "1:2:1:0:1:1", "up": "2:1:0:0:1:1", "down": "2:1:0:1:1:1",
  "max": "1:1:0:0:1:1", "center": "6:6:1:1:4:4",
  "top-left": "2:2:0:0:1:1", "top-right": "2:2:1:0:1:1", "bottom-left": "2:2:0:1:1:1", "bottom-right": "2:2:1:1:1:1",
  "third-1": "1:3:0:0:1:1", "third-2": "1:3:1:0:1:1", "third-3": "1:3:2:0:1:1", "two-thirds-1": "1:3:0:0:2:1", "two-thirds-2": "1:3:1:0:2:1"]

func focusKey(_ dir: String) {
  if Int(dir) != nil { y("display", "--focus", String(display(dir) ?? 1)); return }
  let all = list("--windows"); defer { heal(all) }
  // Nothing focused, say after closing the last window here: start from the top window, or the empty screen itself
  let cur = all.first { $0.b("has-focus") } ?? list("--windows", "--space").first(where: \.normal)
    ?? list("--displays", "--display").first.map { ["frame": $0["frame"] ?? [:], "display": $0.i("index")] } ?? [:]
  // yabai lists windows front to back: skip any that is fully covered by one before it
  let seen = all.filter(\.normal)
  let open = seen.enumerated().filter { n, w in
    w.id != cur.id && !seen[..<n].contains { $0.id != cur.id && $0.rect.contains(w.rect) } }.map(\.element)
  let here = open.filter { $0.i("display") == cur.i("display") }
  if let t = nearest(cur.rect, dir, here) ?? nearest(cur.rect, dir, open) { focus(t.id) }
  else if let d = display(dir) { y("display", "--focus", String(d)) }
}

func placeKey(_ pos: String) {
  guard let now = current() else { return }
  let w = unfull(now), id = w.id, grid = grids[pos]
  func toggle(_ what: String) { y("window", id, "--toggle", what) }
  let floating = w.b("is-floating"), zoomed = w.b("has-fullscreen-zoom")
  if !w.normal || list("--spaces", "--space").first?.s("type") != "bsp" {   // free screen, picture-in-picture
    if let grid { y("window", id, "--grid", grid) }
    return
  }
  if pos == "max" {
    if now.full { return }                      // leaving fullscreen was the toggle
    if floating { toggle("float") }
    return toggle("zoom-fullscreen")
  }
  if zoomed { toggle("zoom-fullscreen") }
  let arrow = ["left", "right", "up", "down"].contains(pos)
  let others = list("--windows", "--space").filter { $0.tiled && $0.id != id }
  if pos == "restore" || (arrow && !others.isEmpty) {
    if floating { toggle("float") }
    let me = win(id).rect
    let past = others.filter { let o = $0.rect      // only windows beyond my edge on that side
      return ["left": o.maxX <= me.minX, "right": o.minX >= me.maxX, "up": o.maxY <= me.minY, "down": o.minY >= me.maxY][pos] ?? false }
    if arrow, let t = nearest(me, pos, past) { y("window", id, "--swap", t.id) }
  } else if let grid {
    if !floating { toggle("float") }
    y("window", id, "--grid", grid)
  }
}

func moveKey(_ to: String) {
  guard let now = current(), let d = display(to), d != now.i("display") else { return }
  if list("--spaces", "--display", String(d)).contains(where: { $0.b("is-visible") && $0.full }) {
    return say("That screen is showing a fullscreen app")
  }
  let w = unfull(now)
  if w.b("has-fullscreen-zoom") { y("window", w.id, "--toggle", "zoom-fullscreen") }
  let free = list("--spaces", "--display", String(d)).first { $0.b("is-visible") }?.s("type") != "bsp"
  if w.b("is-floating") || free {   // yabai only sends tiled windows to tiled screens: else place it centred there
    if !w.b("is-floating") { y("window", w.id, "--toggle", "float") }
    let r = list("--displays", "--display", String(d))[0].rect.insetBy(dx: 20, dy: 40)
    let s = CGSize(width: min(w.rect.width, r.width), height: min(w.rect.height, r.height))
    y("window", w.id, "--resize", "abs:\(Int(s.width)):\(Int(s.height))")
    until(0.4) { abs(win(w.id).rect.width - s.width) < 9 }    // moving too early undoes the resize
    y("window", w.id, "--move", "abs:\(Int(r.midX - s.width / 2)):\(Int(r.midY - s.height / 2))")
  } else { y("window", w.id, "--display", String(d)) }
  focus(w.id)               // the refocus signal can race this, so check once
  if !until(0.2, { win(w.id).b("has-focus") }) { focus(w.id) }
}

/// Normal desktops in order. macOS calls them "Desktop N", counting across all screens.
func desktops() -> [(name: Int, space: Int, display: Int)] {
  list("--spaces").filter { !$0.full }.enumerated().map { ($0 + 1, $1.i("index"), $1.i("display")) }
}
func sendKey(_ to: String) {
  guard let now = current() else { return }
  let w = unfull(now), here = desktops().filter { $0.display == w.i("display") }
  guard let at = here.firstIndex(where: { $0.space == w.i("space") }) else { return }
  let n = to == "next" ? at + 1 : to == "prev" ? at - 1 : (Int(to) ?? 0) - 1
  guard here.indices.contains(n), n != at else { return }
  let title = w.s("title"), target = here[n]
  if title.isEmpty || list("--windows", "--space").filter({ $0.b("is-visible") && $0.s("title") == title }).count != 1 {
    return say("Two windows here have the same title")
  }
  let mc = Mission(origin: list("--displays", "--display").first!.rect.origin)
  let pointer = CGEvent(source: nil)?.location ?? .zero
  var last = CGPoint.zero, held = false
  if mc.open(), until(2, { let p = centre(mc.thumb(title)); defer { last = p ?? .zero }; return p != nil && p == last }) {
    // pick up the thumbnail, hold it at the top so the Spaces Bar opens, drop it on the desktop
    let start = last, top = CGPoint(x: start.x, y: mc.origin.y + 4)
    pause(0.3)              // grabs are ignored while Mission Control is still opening
    mouse(.mouseMoved, start); pause(0.03); mouse(.leftMouseDown, start); held = true; pause(0.1)
    glide(start, top); last = .zero
    var side = 0.0
    let ready = until(2) {
      side = 1 - side; mouse(.leftMouseDragged, CGPoint(x: top.x + side, y: top.y)); pause(0.04)
      let p = centre(mc.button("Desktop \(target.name)")); defer { last = p ?? .zero }
      return p != nil && p == last && last.y > mc.origin.y
    }
    let end = ready ? last : start
    glide(top, end); pause(0.12); mouse(.leftMouseUp, end); held = false; pause(0.2)
  }
  if held { mouse(.leftMouseUp, last) }
  mc.close(); CGWarpMouseCursorPosition(pointer); CGAssociateMouseAndMouseCursorPosition(1)
  guard until(1, { win(w.id).i("space") == target.space }) else { return say("Mission Control didn't take it") }
  focus(w.id); until(1) { win(w.id).b("is-visible") }
  if !w.b("is-floating") { retile(w.id); focus(w.id) }   // yabai missed the move, so its layout is stale
}
func desktopKey(_ what: String) {
  guard let d = list("--displays", "--display").first, let s = list("--spaces", "--space").first, !s.full else { return }
  let all = desktops(), before = list("--spaces").count, w = list("--windows", "--window").first
  let mc = Mission(origin: d.rect.origin)
  if what == "new" {
    guard mc.open() else { return }
    if until(2, { mc.button("add desktop") != nil }) { AXUIElementPerformAction(mc.button("add desktop")!, kAXPressAction as CFString) }
  } else {
    guard all.filter({ $0.display == d.i("index") }).count > 1, let me = all.first(where: { $0.space == s.i("index") }) else { return }
    guard mc.open() else { return }
    pause(0.7)              // remove is ignored while Mission Control is still opening
    if let b = mc.button("Desktop \(me.name)") { AXUIElementPerformAction(b, "AXRemoveDesktop" as CFString) }
  }
  until(2) { list("--spaces").count != before }; pause(what == "new" ? 0.2 : 0.5)
  mc.close()
  if let w { focus(w.id) } else { y("display", "--focus", String(d.i("index"))) }
}

func shotKey(_ what: String, _ file: Bool) {
  var a = file ? [] : ["-c"]
  if what == "window", let w = current() { a += ["-o", "-l", w.id] }
  else if let r = list("--displays", "--display").first?.rect { a += ["-R", "\(Int(r.minX)),\(Int(r.minY)),\(Int(r.width)),\(Int(r.height))"] }
  if file {
    let set = CFPreferencesCopyAppValue("location" as CFString, "com.apple.screencapture" as CFString) as? String
    let dir = NSString(string: set ?? "~/Desktop").expandingTildeInPath
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss.SSS"
    a.append("\(dir)/Screenshot \(f.string(from: Date())).png")
  }
  let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture"); p.arguments = a
  try? p.run(); p.waitUntilExit()
}

let args = CommandLine.arguments + ["", ""], cmd = args[1], arg = args[2]
if ["place", "move", "send", "desktop", "tile"].contains(cmd) { lock("window", 15) }   // fast presses queue up
switch cmd {
case "focus": focusKey(arg)
case "place": placeKey(arg)
case "move": moveKey(arg)
case "send": sendKey(arg)
case "desktop": desktopKey(arg)
case "tile": y("space", "--layout", list("--spaces", "--space").first?.s("type") == "bsp" ? "float" : "bsp")
case "shot": shotKey(arg, args[3] == "file")
case "refocus": _ = current()                                 // yabai signal: never leave nothing focused
case "heal": setsid(); pause(4); heal(list("--windows"))   // yabai signal: an app started, or the Mac woke up
case "pointer": CGWarpMouseCursorPosition(CGPoint(x: Double(arg) ?? 0, y: Double(args[3]) ?? 0))
default: print("usage: wm focus|place|move|send|desktop|shot|refocus|heal|pointer ..."); exit(1)
}
