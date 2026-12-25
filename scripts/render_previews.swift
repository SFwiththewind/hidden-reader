import AppKit

// 离屏渲染各伪装模式的预览图（不弹窗、不依赖屏幕），输出到 docs/previews/
// 用法: swiftc Sources/Core/*.swift Sources/App/ReaderStyle.swift Sources/App/FloatingPanel.swift scripts/render_previews.swift -o build/previews && ./build/previews

_ = NSApplication.shared

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let outDir = root.appendingPathComponent("docs/previews", isDirectory: true)
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let sampleURL = root.appendingPathComponent("Resources/sample-book.txt")
let sample = try! String(contentsOf: sampleURL, encoding: .utf8)
let ns = sample as NSString

let settings = AppSettings(suiteName: "com.moyu.hiddenreader.preview")
let layout = BookLayout(text: ns, budget: settings.charsPerPage)

func columns() -> Int {
    let font = NSFont.monospacedSystemFont(ofSize: CGFloat(settings.fontSize), weight: .regular)
    let cw = ("M" as NSString).size(withAttributes: [.font: font]).width
    let inner = CGFloat(settings.panelWidth) - 2 * ReaderMetrics.hInset
    return max(30, Int(inner / max(1, cw)) - 1)
}

func snapshot(mode: DisguiseMode, pageIndex: Int, name: String) {
    let text = ns.substring(with: layout.pageRange(pageIndex))
    let page = DisguiseRenderer.render(plainText: text, mode: mode, pageIndex: pageIndex,
                                       columns: columns(), now: Date())
    let width = CGFloat(settings.panelWidth)
    let view = ReaderCanvasView(frame: NSRect(x: 0, y: 0, width: width, height: 100), settings: settings)
    view.mode = mode
    view.page = page
    view.rebuildCache()
    let h = view.requiredHeight(forWidth: width)
    view.frame = NSRect(x: 0, y: 0, width: width, height: h)

    let pad: CGFloat = 24
    let container = NSView(frame: NSRect(x: 0, y: 0, width: width + pad * 2, height: h + pad * 2))
    container.wantsLayer = true
    container.layer?.backgroundColor = NSColor(calibratedRed: 0.17, green: 0.19, blue: 0.23, alpha: 1).cgColor
    container.addSubview(view)
    view.frame = NSRect(x: pad, y: pad, width: width, height: h)
    container.layoutSubtreeIfNeeded()

    guard let rep = container.bitmapImageRepForCachingDisplay(in: container.bounds) else { print("no rep"); return }
    container.cacheDisplay(in: container.bounds, to: rep)
    guard let png = rep.representation(using: .png, properties: [:]) else { print("no png"); return }
    let url = outDir.appendingPathComponent(name)
    try! png.write(to: url)
    print("wrote \(url.path)  \(Int(width))x\(Int(h))")
}

snapshot(mode: .plain, pageIndex: 1, name: "01-plain.png")
snapshot(mode: .code, pageIndex: 1, name: "02-code.png")
snapshot(mode: .log, pageIndex: 1, name: "03-log.png")
snapshot(mode: .doc, pageIndex: 1, name: "04-doc.png")

// 老板屏
let boss = DisguiseRenderer.bossScreen(seed: 42, columns: columns(), now: Date())
let bossView = ReaderCanvasView(frame: NSRect(x: 0, y: 0, width: CGFloat(settings.panelWidth), height: 100), settings: settings)
bossView.mode = .log
bossView.page = boss
bossView.rebuildCache()
let bh = bossView.requiredHeight(forWidth: CGFloat(settings.panelWidth))
bossView.frame = NSRect(x: 0, y: 0, width: CGFloat(settings.panelWidth), height: bh)
let pad: CGFloat = 24
let container = NSView(frame: NSRect(x: 0, y: 0, width: CGFloat(settings.panelWidth) + pad * 2, height: bh + pad * 2))
container.wantsLayer = true
container.layer?.backgroundColor = NSColor(calibratedRed: 0.17, green: 0.19, blue: 0.23, alpha: 1).cgColor
container.addSubview(bossView)
bossView.frame = NSRect(x: pad, y: pad, width: CGFloat(settings.panelWidth), height: bh)
container.layoutSubtreeIfNeeded()
if let rep = container.bitmapImageRepForCachingDisplay(in: container.bounds) {
    container.cacheDisplay(in: container.bounds, to: rep)
    if let png = rep.representation(using: .png, properties: [:]) {
        try! png.write(to: outDir.appendingPathComponent("05-boss.png"))
        print("wrote 05-boss.png  \(Int(settings.panelWidth))x\(Int(bh))")
    }
}
