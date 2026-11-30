// FuzzyClock Icon-Generator: 4 Varianten, 1024px, CoreGraphics nativ.
// Konzept: Zifferblatt ohne Zahlen, Zeiger auf halb Neun, 30-Grad-Fuzzy-Keil
// (±2,5 min) als rot→gelb→gruen-Gradient. Squircle-Maske + Schatten wie macOS.
import AppKit
import CoreImage

let canvas = 1024
let squircleSide: CGFloat = 800
let center = CGPoint(x: 512, y: 512)
let squircleRect = CGRect(x: 512 - 400, y: 512 - 400, width: 800, height: 800)
let dialRadius: CGFloat = 320

func srgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor {
  CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}

let red = (0.95, 0.26, 0.21)
let yellow = (1.0, 0.82, 0.25)
let green = (0.18, 0.76, 0.36)

func lerp(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ t: Double) -> (Double, Double, Double) {
  (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
}

/// t in 0..1 ueber den Keil: rot -> gelb -> gruen.
func wedgeColor(_ t: Double) -> CGColor {
  if t < 0.5 { return CGColor(srgbRed: lerp(red, yellow, t * 2).0, green: lerp(red, yellow, t * 2).1, blue: lerp(red, yellow, t * 2).2, alpha: 1) }
  let c = lerp(yellow, green, (t - 0.5) * 2)
  return CGColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
}

/// Apple-naeherische Squircle: Superellipse, Exponent ~5, corner ratio ~0.22.
func squirclePath(in rect: CGRect) -> CGPath {
  let path = CGMutablePath()
  let n = 5.0
  let steps = 600
  for i in 0...steps {
    let th = Double(i) / Double(steps) * 2 * Double.pi
    let ct = cos(th), st = sin(th)
    let x = rect.midX + rect.width / 2 * pow(abs(ct), 2 / n) * (ct < 0 ? -1 : 1)
    let y = rect.midY + rect.height / 2 * pow(abs(st), 2 / n) * (st < 0 ? -1 : 1)
    if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
  }
  path.closeSubpath()
  return path
}

func newContext() -> CGContext {
  CGContext(
    data: nil, width: canvas, height: canvas, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

/// Winkel: 0 = 12 Uhr, im Uhrzeigersinn (CG zeichnet counter-clockwise, also negate).
func anglePoint(_ degrees: CGFloat, radius: CGFloat) -> CGPoint {
  let rad = (90 - degrees) * .pi / 180
  return CGPoint(x: center.x + cos(rad) * radius, y: center.y + sin(rad) * radius)
}

/// Keil von -15..+15 Grad relativ zu `atDegree`, als eigenes Layer (fuer Blur).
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
  // Stunde auf 9:30 (285°), Minute auf 6 (180°).
  ctx.setLineCap(.round)
  ctx.setStrokeColor(color)
  ctx.setLineWidth(26)
  ctx.move(to: center)
  ctx.addLine(to: anglePoint(285, radius: dialRadius * 0.52))
  ctx.strokePath()
  ctx.setLineWidth(16)
  ctx.move(to: center)
  ctx.addLine(to: anglePoint(180, radius: dialRadius * 0.76))
  ctx.strokePath()
  ctx.setFillColor(color)
  ctx.fillEllipse(in: CGRect(x: center.x - 18, y: center.y - 18, width: 36, height: 36))
}

func savePNG(_ ctx: CGContext, _ name: String) {
  guard let img = ctx.makeImage() else { return }
  let rep = NSBitmapImageRep(cgImage: img)
  guard let data = rep.representation(using: .png, properties: [:]) else { return }
  let url = URL(fileURLWithPath: name)
  try? data.write(to: url)
  print("geschrieben: \(name)")
}

func baseSquircle(_ ctx: CGContext, fill: CGColor) {
  ctx.saveGState()
  ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 34, color: srgb(0, 0, 0, 0.38))
  ctx.addPath(squirclePath(in: squircleRect))
  ctx.setFillColor(fill)
  ctx.fillPath()
  ctx.restoreGState()
  ctx.addPath(squirclePath(in: squircleRect))
  ctx.clip()
}

// --- Variante A: dunkles Zifferblatt, Leucht-Keil, weisse Zeiger
do {
  let ctx = newContext()
  baseSquircle(ctx, fill: srgb(0.24, 0.24, 0.26))
  ctx.setFillColor(srgb(0.16, 0.16, 0.18))
  ctx.fillEllipse(in: CGRect(x: center.x - dialRadius, y: center.y - dialRadius, width: dialRadius * 2, height: dialRadius * 2))
  let wedge = newContext()
  drawWedge(wedge, atDegree: 285, radius: dialRadius - 14, alpha: 0.85)
  if let b = blurred(wedge, radius: 16) { ctx.draw(b, in: CGRect(x: 0, y: 0, width: canvas, height: canvas)) }
  ctx.setStrokeColor(srgb(1, 1, 1, 0.16))
  ctx.setLineWidth(6)
  ctx.strokeEllipse(in: CGRect(x: center.x - dialRadius, y: center.y - dialRadius, width: dialRadius * 2, height: dialRadius * 2))
  drawHands(ctx, color: srgb(1, 1, 1, 0.96))
  savePNG(ctx, "icon_A_dunkel.png")
}

// --- Variante B: helles Zifferblatt
do {
  let ctx = newContext()
  baseSquircle(ctx, fill: srgb(0.95, 0.95, 0.97))
  ctx.setFillColor(srgb(1, 1, 1))
  ctx.fillEllipse(in: CGRect(x: center.x - dialRadius, y: center.y - dialRadius, width: dialRadius * 2, height: dialRadius * 2))
  let wedge = newContext()
  drawWedge(wedge, atDegree: 285, radius: dialRadius - 14, alpha: 0.95)
  if let b = blurred(wedge, radius: 16) { ctx.draw(b, in: CGRect(x: 0, y: 0, width: canvas, height: canvas)) }
  ctx.setStrokeColor(srgb(0, 0, 0, 0.12))
  ctx.setLineWidth(6)
  ctx.strokeEllipse(in: CGRect(x: center.x - dialRadius, y: center.y - dialRadius, width: dialRadius * 2, height: dialRadius * 2))
  drawHands(ctx, color: srgb(0.11, 0.11, 0.13))
  savePNG(ctx, "icon_B_hell.png")
}

// --- Variante C: volles Konus-Gradient-Zifferblatt, weisser Fuzzy-Keil
do {
  let ctx = newContext()
  baseSquircle(ctx, fill: srgb(0.2, 0.2, 0.22))
  for i in 0..<720 {
    let t = Double(i) / 720.0
    let a0 = CGFloat(t * 360)
    let a1 = CGFloat((t + 1.0 / 720.0) * 360)
    let c: (Double, Double, Double) = t < 0.5 ? lerp(red, yellow, t * 2) : lerp(yellow, green, (t - 0.5) * 2)
    ctx.addArc(center: center, radius: dialRadius, startAngle: (90 - a0) * .pi / 180, endAngle: (90 - a1) * .pi / 180, clockwise: true)
    ctx.addLine(to: center)
    ctx.closePath()
    ctx.setFillColor(CGColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1))
    ctx.fillPath()
  }
  let wedge = newContext()
  for i in 0..<60 {
    let a0 = 285 - 15 + CGFloat(Double(i) / 60 * 30)
    let a1 = 285 - 15 + CGFloat(Double(i + 1) / 60 * 30)
    wedge.addArc(center: center, radius: dialRadius, startAngle: (90 - a0) * .pi / 180, endAngle: (90 - a1) * .pi / 180, clockwise: true)
    wedge.addLine(to: center)
    wedge.closePath()
    wedge.setFillColor(srgb(1, 1, 1, 0.4))
    wedge.fillPath()
  }
  if let b = blurred(wedge, radius: 12) { ctx.draw(b, in: CGRect(x: 0, y: 0, width: canvas, height: canvas)) }
  drawHands(ctx, color: srgb(0.12, 0.12, 0.14))
  savePNG(ctx, "icon_C_gradient.png")
}

// --- Variante D: minimal, nur Konus-Ring + Keil
do {
  let ctx = newContext()
  baseSquircle(ctx, fill: srgb(0.22, 0.22, 0.24))
  for i in 0..<720 {
    let t = Double(i) / 720.0
    let a0 = CGFloat(t * 360)
    let a1 = CGFloat((t + 1.0 / 720.0) * 360)
    let c: (Double, Double, Double) = t < 0.5 ? lerp(red, yellow, t * 2) : lerp(yellow, green, (t - 0.5) * 2)
    ctx.addArc(center: center, radius: dialRadius, startAngle: (90 - a0) * .pi / 180, endAngle: (90 - a1) * .pi / 180, clockwise: true)
    ctx.addArc(center: center, radius: dialRadius - 26, startAngle: (90 - a1) * .pi / 180, endAngle: (90 - a0) * .pi / 180, clockwise: false)
    ctx.closePath()
    ctx.setFillColor(CGColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 0.9))
    ctx.fillPath()
  }
  drawHands(ctx, color: srgb(1, 1, 1, 0.96))
  savePNG(ctx, "icon_D_minimal.png")
}
