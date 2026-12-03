import AppKit
let W: CGFloat = 1800, H: CGFloat = 1200
let orange = NSColor(srgbRed: 1.0, green: 0.478, blue: 0.102, alpha: 1)
let shade = NSColor(srgbRed: 0.80, green: 0.337, blue: 0.047, alpha: 1)
let cream = NSColor(srgbRed: 1.0, green: 0.957, blue: 0.894, alpha: 1)
let ink = NSColor(srgbRed: 0.231, green: 0.125, blue: 0.063, alpha: 1)
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
// 좌표는 위에서 아래로 생각하고 y 를 뒤집어 그린다
func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect { NSRect(x: x, y: H - y - h, width: w, height: h) }
func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ c: NSColor) { c.setFill(); NSBezierPath(ovalIn: rect(cx - r, cy - r, r * 2, r * 2)).fill() }
orange.setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
let cx = W / 2, by: CGFloat = 690   // 누름 단추 중심
// 띵똥이 퍼지는 물결
for r in [980, 760, 540, 340] as [CGFloat] { circle(cx, by, r, NSColor(white: 1, alpha: 0.085)) }
// 패널
let pw: CGFloat = 440, ph: CGFloat = 740, px = cx - pw / 2, py: CGFloat = 215
shade.setFill(); NSBezierPath(roundedRect: rect(px, py + 22, pw, ph), xRadius: 120, yRadius: 120).fill()
cream.setFill(); NSBezierPath(roundedRect: rect(px, py, pw, ph), xRadius: 120, yRadius: 120).fill()
ink.setFill()
for i in 0..<3 { NSBezierPath(roundedRect: rect(cx - 90, py + 108 + CGFloat(i) * 60, 180, 30), xRadius: 15, yRadius: 15).fill() }
circle(cx, by, 150, ink); circle(cx, by, 104, orange); circle(cx, by, 40, cream)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
