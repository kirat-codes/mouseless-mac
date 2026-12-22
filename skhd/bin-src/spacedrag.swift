// spacedrag: carry a window to another desktop (Space) without yabai's
// scripting addition. It grabs the window by its title bar, presses
// ctrl+<digit> (macOS "Switch to Desktop N") while holding it, then lets go.
// macOS takes a held window along when the desktop changes.
//
// Usage: spacedrag <x> <y> <digit 1-9> [wait seconds, default 0.4]
//   x y   global point (yabai coordinates) of an empty title-bar spot
// The cursor goes back to where it was afterwards.
// Extra modes:
//   spacedrag --key <digit>    just press ctrl+<digit> (switch desktop)
//   spacedrag --esc            press Escape (e.g. to close Mission Control)
//   spacedrag --where          print the cursor position "x y"
//   spacedrag --probe <x> <y>  print the accessibility element at a point
//                              as "pid|role|subrole|description|title"
//   spacedrag --down|--drag|--up <x> <y>   one left-button event at a point
//   spacedrag --glide <x1> <y1> <x2> <y2> [seconds]   drag smoothly between points
//   spacedrag --warp <x> <y>   put the cursor somewhere (no click)
//   spacedrag --mc <x> <y> <window title> <desktop name>
//       while Mission Control is open: for the display whose Spaces Bar sits
//       at x,y print "wx wy tx ty" = centre of the window's thumbnail (the one
//       whose name is the longest start of the title) and of the desktop
//       button (e.g. "Desktop 2"); "-" for anything not found.
//   spacedrag --mcaction <x> <y> <label> <action>
//       while Mission Control is open: perform an accessibility action on a
//       Spaces Bar element of that display, matched by title or description,
//       e.g.  "add desktop" AXPress   or   "Desktop 3" AXRemoveDesktop
import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

let args = CommandLine.arguments
// Key codes for the number row 1..9 (US layout positions).
let digitKeys: [CGKeyCode] = [18, 19, 20, 21, 23, 22, 26, 28, 25]
let src = CGEventSource(stateID: .hidSystemState)
let tap = CGEventTapLocation.cghidEventTap

func key(_ code: CGKeyCode, down: Bool, flags: CGEventFlags = .maskControl) {
    let e = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down)
    e?.flags = flags
    e?.post(tap: tap)
}
func attr(_ el: AXUIElement, _ name: String) -> String {
    var v: CFTypeRef?
    guard AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success,
          let s = v as? String else { return "" }
    return s
}

func mouse(_ type: CGEventType, _ p: CGPoint) {
    CGEvent(mouseEventSource: src, mouseType: type, mouseCursorPosition: p,
            mouseButton: .left)?.post(tap: tap)
}
if args.count >= 4, let px = Double(args[2]), let py = Double(args[3]) {
    let p = CGPoint(x: px, y: py)
    switch args[1] {
    case "--down": mouse(.mouseMoved, p); usleep(30_000); mouse(.leftMouseDown, p); exit(0)
    case "--drag": mouse(.leftMouseDragged, p); exit(0)
    case "--up":   mouse(.leftMouseUp, p); exit(0)
    case "--warp": CGWarpMouseCursorPosition(p); CGAssociateMouseAndMouseCursorPosition(1); exit(0)
    case "--glide" where args.count >= 6:
        guard let x2 = Double(args[4]), let y2 = Double(args[5]) else { exit(2) }
        let secs = args.count >= 7 ? (Double(args[6]) ?? 0.3) : 0.3
        let steps = max(Int(secs / 0.015), 2)
        for i in 1...steps {
            let t = Double(i) / Double(steps)
            mouse(.leftMouseDragged, CGPoint(x: px + (x2 - px) * t, y: py + (y2 - py) * t))
            usleep(15_000)
        }
        exit(0)
    default: break
    }
}
func ax(_ el: AXUIElement, _ name: String) -> CFTypeRef? {
    var v: CFTypeRef?
    return AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success ? v : nil
}
func kids(_ el: AXUIElement) -> [AXUIElement] { (ax(el, kAXChildrenAttribute) as? [AXUIElement]) ?? [] }
func label(_ el: AXUIElement) -> String { (ax(el, kAXTitleAttribute) as? String) ?? (ax(el, kAXDescriptionAttribute) as? String) ?? "" }
func frame(_ el: AXUIElement) -> CGRect? {
    guard let pv = ax(el, kAXPositionAttribute), let sv = ax(el, kAXSizeAttribute) else { return nil }
    var p = CGPoint.zero, z = CGSize.zero
    AXValueGetValue(pv as! AXValue, .cgPoint, &p); AXValueGetValue(sv as! AXValue, .cgSize, &z)
    return CGRect(origin: p, size: z)
}
func centre(_ r: CGRect?) -> String { r.map { "\(Int($0.midX)) \(Int($0.midY))" } ?? "- -" }

func spacesBar(_ bx: Double, _ by: Double) -> (group: AXUIElement, bar: AXUIElement, list: AXUIElement)? {
    guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first
    else { return nil }
    for top in kids(AXUIElementCreateApplication(dock.processIdentifier)) where label(top) == "Mission Control" {
        for g in kids(top) {
            guard let bar = kids(g).first(where: { label($0) == "Spaces Bar" }),
                  let list = kids(bar).first(where: { (ax($0, kAXRoleAttribute) as? String) == "AXList" }),
                  let lf = frame(list), Int(lf.minX) == Int(bx), Int(lf.minY) == Int(by) else { continue }
            return (g, bar, list)
        }
    }
    return nil
}
if args.count >= 6 && args[1] == "--mcaction", let bx = Double(args[2]), let by = Double(args[3]) {
    guard let sb = spacesBar(bx, by) else { print("no-mission-control"); exit(1) }
    let want = args[4]
    let el = (kids(sb.list) + kids(sb.bar)).first(where: {
        (ax($0, kAXTitleAttribute) as? String) == want || (ax($0, kAXDescriptionAttribute) as? String) == want })
    guard let e = el else { print("not-found"); exit(1) }
    print(AXUIElementPerformAction(e, args[5] as CFString) == .success ? "ok" : "failed")
    exit(0)
}
if args.count >= 6 && args[1] == "--mc", let bx = Double(args[2]), let by = Double(args[3]) {
    let title = args[4], desk = args[5]
    guard let sb = spacesBar(bx, by) else { print("- - - -"); exit(1) }
    var best: AXUIElement?; var bestLen = 0
    for wg in kids(sb.group) where label(wg) != "Spaces Bar" {   // the window thumbnails
        for b in kids(wg) {
            let n = (ax(b, kAXTitleAttribute) as? String) ?? ""
            let score = n == title ? Int.max : n.count   // an exact title always wins
            if !n.isEmpty && !title.isEmpty && (title.hasPrefix(n) || n.hasPrefix(title)) && score > bestLen { best = b; bestLen = score }
        }
    }
    let d = kids(sb.list).first(where: { (ax($0, kAXTitleAttribute) as? String) == desk })
    print("\(centre(best.flatMap(frame))) \(centre(d.flatMap(frame)))")
    exit(0)
}
if args.count >= 2 && args[1] == "--esc" {
    key(53, down: true, flags: []); usleep(30_000); key(53, down: false, flags: [])
    exit(0)
}
if args.count >= 2 && args[1] == "--where" {
    let p = CGEvent(source: nil)?.location ?? .zero
    print("\(Int(p.x)) \(Int(p.y))"); exit(0)
}
if args.count >= 3 && args[1] == "--key", let d = Int(args[2]), (1...9).contains(d) {
    key(digitKeys[d - 1], down: true); usleep(30_000); key(digitKeys[d - 1], down: false)
    exit(0)
}
if args.count >= 4 && args[1] == "--probe", let px = Float(args[2]), let py = Float(args[3]) {
    var el: AXUIElement?
    guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), px, py, &el) == .success,
          let e = el else { print("none"); exit(1) }
    var pid: pid_t = 0
    AXUIElementGetPid(e, &pid)
    let names = [kAXRoleAttribute, kAXSubroleAttribute, kAXDescriptionAttribute, kAXTitleAttribute]
    let fields: [String] = ["\(pid)"] + names.map { attr(e, $0 as String) }
    print(fields.joined(separator: "|"))
    exit(0)
}
guard args.count >= 4, let x = Double(args[1]), let y = Double(args[2]),
      let digit = Int(args[3]), (1...9).contains(digit) else {
    FileHandle.standardError.write("usage: spacedrag x y digit(1-9) [wait] | --key digit | --esc | --where | --probe x y | --down/--drag/--up/--warp x y | --glide x1 y1 x2 y2 [s]\n".data(using: .utf8)!)
    exit(2)
}
let wait = args.count >= 5 ? (Double(args[4]) ?? 0.4) : 0.4

func post(_ type: CGEventType, _ p: CGPoint) {
    CGEvent(mouseEventSource: src, mouseType: type, mouseCursorPosition: p,
            mouseButton: .left)?.post(tap: tap)
}
func pause(_ s: Double) { usleep(useconds_t(s * 1_000_000)) }

let saved = CGEvent(source: nil)?.location ?? CGPoint(x: x, y: y)
let grab = CGPoint(x: x, y: y)

post(.mouseMoved, grab);                pause(0.05)
post(.leftMouseDown, grab);             pause(0.08)
// Drag a few pixels in small steps: native title bars start a window move
// after 1-2 px, Chromium/Electron need a bit more before they hand the drag
// to the window server.
for dx in [1.0, 3.0, 6.0, 10.0] {
    post(.leftMouseDragged, CGPoint(x: x + dx, y: y)); pause(0.03)
}
// Chromium/Electron hand the drag to the window server a moment later; the
// desktop switch must come after that or the window stays behind.
pause(0.2)
key(digitKeys[digit - 1], down: true);  pause(0.03)
key(digitKeys[digit - 1], down: false)
// Let the desktop slide over, nudging the mouse like a hand would: some apps
// only follow to the new desktop while the drag keeps moving.
var held = 0.0
var nudge = 10.0
while held < wait {
    nudge = nudge == 10.0 ? 11.0 : 10.0
    post(.leftMouseDragged, CGPoint(x: x + nudge, y: y)); pause(0.05); held += 0.05
}
// Go back to the start before letting go, so a floating window keeps its spot.
for dx in [6.0, 3.0, 0.0] {
    post(.leftMouseDragged, CGPoint(x: x + dx, y: y)); pause(0.03)
}
post(.leftMouseUp, grab);               pause(0.05)
CGWarpMouseCursorPosition(saved)
// Warping can freeze the cursor briefly; reconnect it to the mouse.
CGAssociateMouseAndMouseCursorPosition(1)
