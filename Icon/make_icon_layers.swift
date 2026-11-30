// Rendert die Face-Layer fuer Icon/AppIcon.icon: Zifferblatt + Fuzzy-Keil +
// Zeiger auf transparentem Grund, einmal hell (Aqua) einmal dunkel (DarkAqua).
// Der Hintergrund-Fill und die Squircle-Maske uebernimmt das System.
import AppKit
import CoreImage

let canvas = 1024
let center = CGPoint(x: 512, y: 512)
let dialRadius: CGFloat = 390

func srgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor {
  CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}
let red = (0.95, 0.26, 0.21)
let yellow = (1.0, 0.82, 0.25)
let green = (0.18, 0.76, 0.36)
func lerp(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ t: Double) -> (Double, Double, Double) {
  (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
}
func wedgeColor(_ t: Double) -> CGColor {
  let c = t < 0.5 ? lerp(red, yellow, t * 2) : lerp(yellow, green, (t - 0.5) * 2)
  return CGColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
}
func newContext() -> CGContext {
  CGContext(
    data: nil, width: canvas, height: canvas, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}
func anglePoint(_ degrees: CGFloat, radius: CGFloat) -> CGPoint {
  let rad = (90 - degrees) * .pi / 180
  return CGPoint(x: center.x + cos(rad) * radius, y: center.y + sin(rad) * radius)
}
func drawWedge(_ ctx: CGContext, atDegree: CGFloat, radius: CGFloat, alpha: CGFloat) {
  for i in 0..<120 {
    let t0 = Double(i) / 120.0
    let t1 = Double(i + 1) / 120.0
    let a0 = atDegree - 15 + CGFloat(t0 * 30)
    let a1 = atDegree - 15 + CGFloat(t1 * 30)
    ctx.addArc(center: center, radius: radius, startAngle: (90 - a0) * .pi / 180, endAngle: (90 - a1) * .pi / 180, clockwise: true)
    ctx.addLine(to: center)
    ctx.closePath()
    ctx.setFillColor(wedgeColor((t0 + t1) / 2).copy(alpha: alpha)!)
    ctx.fillPath()
  }
}
func blurred(_ src: CGContext, radius: CGFloat) -> CGImage? {
  guard let img = src.makeImage() else { return nil }
  let ci = CIImage(cgImage: img)
  guard let f = CIFilter(name: "CIGaussianBlur") else { return nil }
  f.setValue(ci, forKey: kCIInputImageKey)
  f.setValue(radius, forKey: kCIInputRadiusKey)
  guard let out = f.outputImage, let cg = CIContext().createCGImage(out, from: ci.extent) else { return nil }
  return cg
}
func drawHands(_ ctx: CGContext, color: CGColor) {
  // Thomas, 30.11.: der lange duenne Minutenzeiger zeigt in den Fuzzy-Keil
  // (285°), der kurze dicke Stundenzeiger nach unten (180°).
  ctx.setLineCap(.round)
  ctx.setStrokeColor(color)
  ctx.setLineWidth(19)
  ctx.move(to: center)
  ctx.addLine(to: anglePoint(285, radius: dialRadius * 0.76))
  ctx.strokePath()
  ctx.setLineWidth(30)
  ctx.move(to: center)
  ctx.addLine(to: anglePoint(180, radius: dialRadius * 0.52))
  ctx.strokePath()
  ctx.setFillColor(color)
  ctx.fillEllipse(in: CGRect(x: center.x - 21, y: center.y - 21, width: 42, height: 42))
}
func savePNG(_ ctx: CGContext, _ name: String) {
  guard let img = ctx.makeImage() else { return }
  let rep = NSBitmapImageRep(cgImage: img)
  guard let data = rep.representation(using: .png, properties: [:]) else { return }
  try? data.write(to: URL(fileURLWithPath: name))
  print("geschrieben: \(name)")
}

for dark in [false, true] {
  let ctx = newContext()
  let faceColor = dark ? srgb(0.16, 0.16, 0.18) : srgb(1, 1, 1)
  let ringColor = dark ? srgb(1, 1, 1, 0.16) : srgb(0, 0, 0, 0.12)
  let handColor = dark ? srgb(1, 1, 1, 0.96) : srgb(0.11, 0.11, 0.13)
  ctx.setFillColor(faceColor)
  ctx.fillEllipse(in: CGRect(x: center.x - dialRadius, y: center.y - dialRadius, width: dialRadius * 2, height: dialRadius * 2))
  let wedge = newContext()
  drawWedge(wedge, atDegree: 285, radius: dialRadius - 16, alpha: dark ? 0.85 : 0.95)
  if let b = blurred(wedge, radius: 18) { ctx.draw(b, in: CGRect(x: 0, y: 0, width: canvas, height: canvas)) }
  ctx.setStrokeColor(ringColor)
  ctx.setLineWidth(7)
  ctx.strokeEllipse(in: CGRect(x: center.x - dialRadius, y: center.y - dialRadius, width: dialRadius * 2, height: dialRadius * 2))
  drawHands(ctx, color: handColor)
  savePNG(ctx, dark ? "face-dark.png" : "face-light.png")
}
