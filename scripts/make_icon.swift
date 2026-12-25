import AppKit

// 生成 1024×1024 的应用图标 PNG（圆角渐变 + 汉字「阅」+ 小月牙）
let size = 1024.0
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

guard let ctx = NSGraphicsContext.current?.cgContext else { exit(1) }
let rect = NSRect(x: 0, y: 0, width: size, height: size)

// 圆角矩形裁剪
let path = NSBezierPath(roundedRect: rect, xRadius: 220, yRadius: 220)
path.addClip()

let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.19, green: 0.22, blue: 0.40, alpha: 1),
    NSColor(calibratedRed: 0.06, green: 0.07, blue: 0.13, alpha: 1)
])!
gradient.draw(in: rect, angle: -90)

// 柔和的光晕
let glow = NSBezierPath(ovalIn: NSRect(x: 480, y: 470, width: 760, height: 760))
NSColor(calibratedRed: 0.45, green: 0.55, blue: 0.95, alpha: 0.20).setFill()
glow.fill()

// 汉字「阅」
let font = NSFont(name: "PingFangSC-Semibold", size: 520) ?? NSFont.systemFont(ofSize: 520, weight: .semibold)
let attrs: [NSAttributedString.Key: Any] = [
    .font: font,
    .foregroundColor: NSColor(calibratedRed: 0.96, green: 0.96, blue: 0.90, alpha: 1)
]
let str = NSAttributedString(string: "阅", attributes: attrs)
let textSize = str.size()
str.draw(at: NSPoint(x: (size - textSize.width) / 2, y: (size - textSize.height) / 2 - 10))

// 右下角的小月牙（两个圆用 even-odd 做差）
ctx.saveGState()
let moonRect = NSRect(x: 730, y: 760, width: 150, height: 150)
let moon = NSBezierPath(ovalIn: moonRect)
moon.appendOval(in: NSRect(x: 778, y: 790, width: 132, height: 132))
moon.windingRule = .evenOdd
NSColor(calibratedRed: 0.96, green: 0.92, blue: 0.60, alpha: 0.95).setFill()
moon.fill()
ctx.restoreGState()

// 底部细线 + 小字
let line = NSBezierPath()
line.move(to: NSPoint(x: 330, y: 170))
line.line(to: NSPoint(x: 694, y: 170))
line.lineWidth = 3
NSColor(calibratedWhite: 1, alpha: 0.22).setStroke()
line.stroke()

let caption = NSAttributedString(string: "H I D D E N   R E A D E R", attributes: [
    .font: NSFont.systemFont(ofSize: 30, weight: .medium),
    .foregroundColor: NSColor(calibratedWhite: 1, alpha: 0.42)
])
let capSize = caption.size()
caption.draw(at: NSPoint(x: (size - capSize.width) / 2, y: 110))

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else { exit(1) }

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
try! png.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
