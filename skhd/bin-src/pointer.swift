// pointer <x> <y>: move the mouse pointer to a global point (top-left origin)
import CoreGraphics
let a = CommandLine.arguments
guard a.count == 3, let x = Double(a[1]), let y = Double(a[2]) else { print("usage: pointer <x> <y>"); exit(1) }
CGWarpMouseCursorPosition(CGPoint(x: x, y: y))
CGAssociateMouseAndMouseCursorPosition(1)
