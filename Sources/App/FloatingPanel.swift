import AppKit

/// 无边框、不抢焦点的悬浮面板：跨 Space / 全屏可见、始终置顶。
final class FloatingReaderPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(rect: NSRect) {
        super.init(contentRect: rect,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isRestorable = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = false
        acceptsMouseMovedEvents = true
        animationBehavior = .none
    }
}

/// 负责绘制的视图：圆角背景 + 标题栏 + 语法着色的正文；处理拖拽、点击、悬停。
final class ReaderCanvasView: NSView {

    let settings: AppSettings
    var page: DisguisedPage?
    var mode: DisguiseMode = .plain

    var onNextPage: (() -> Void)?
    var onHover: ((Bool) -> Void)?
    var onDragEnd: (() -> Void)?
    var onContextMenu: (() -> Void)?

    private var bodyAttr: NSAttributedString?
    private var headerLeftAttr: NSAttributedString?
    private var headerRightAttr: NSAttributedString?
    private var hasHeader = false
    private var paragraphStyle = NSMutableParagraphStyle()

    private var hoverArea: NSTrackingArea?
    private var dragStartMouse: NSPoint?
    private var dragStartOrigin: NSPoint?
    private var didDrag = false

    init(frame: NSRect, settings: AppSettings) {
        self.settings = settings
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    required init?(coder: NSCoder) { fatalError("not supported") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: - 构建缓存

    func rebuildCache() {
        guard let page = page else {
            bodyAttr = nil
            headerLeftAttr = nil
            headerRightAttr = nil
            hasHeader = false
            needsDisplay = true
            return
        }

        let ps = NSMutableParagraphStyle()
        ps.lineSpacing = ReaderPalette.lineSpacing(mode: mode)
        ps.lineBreakMode = .byWordWrapping
        ps.paragraphSpacing = 0
        paragraphStyle = ps

        let body = NSMutableAttributedString()
        for (i, line) in page.lines.enumerated() {
            for run in line.runs {
                body.append(NSAttributedString(string: run.text, attributes: attributes(for: run.role)))
            }
            if i != page.lines.count - 1 {
                body.append(NSAttributedString(string: "\n", attributes: attributes(for: .plain)))
            }
        }
        bodyAttr = body

        let hf = ReaderPalette.headerFont(mode: mode, settings: settings)
        let hc = ReaderPalette.headerColor(for: mode, settings: settings)
        if let left = page.headerLeft {
            headerLeftAttr = NSAttributedString(string: left, attributes: [.font: hf, .foregroundColor: hc])
        } else {
            headerLeftAttr = nil
        }
        if let right = page.headerRight {
            headerRightAttr = NSAttributedString(string: right, attributes: [.font: hf, .foregroundColor: hc])
        } else {
            headerRightAttr = nil
        }
        hasHeader = headerLeftAttr != nil || headerRightAttr != nil
        needsDisplay = true
    }

    private func attributes(for role: TokenRole) -> [NSAttributedString.Key: Any] {
        return [
            .font: ReaderPalette.font(for: role, mode: mode, settings: settings),
            .foregroundColor: ReaderPalette.color(for: role, mode: mode, settings: settings),
            .paragraphStyle: paragraphStyle
        ]
    }

    private func headerLineHeight() -> CGFloat {
        let hf = ReaderPalette.headerFont(mode: mode, settings: settings)
        return ceil(hf.ascender - hf.descender + hf.leading)
    }

    func requiredHeight(forWidth width: CGFloat) -> CGFloat {
        let inner = max(40, width - 2 * ReaderMetrics.hInset)
        var h = ReaderMetrics.topInset
        if hasHeader {
            h += headerLineHeight() + ReaderMetrics.headerGap
        }
        if let bodyAttr = bodyAttr {
            let r = bodyAttr.boundingRect(with: NSSize(width: inner, height: 100_000),
                                          options: [.usesLineFragmentOrigin, .usesFontLeading])
            h += ceil(r.height)
        }
        h += ReaderMetrics.bottomInset
        return max(32, ceil(h))
    }

    // MARK: - 绘制

    override func draw(_ dirtyRect: NSRect) {
        let bg = ReaderPalette.background(for: mode, settings: settings)
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: rect, xRadius: ReaderMetrics.cornerRadius, yRadius: ReaderMetrics.cornerRadius)
        bg.setFill()
        path.fill()
        ReaderPalette.border(for: mode, settings: settings).setStroke()
        path.lineWidth = 1
        path.stroke()

        let inner = max(20, bounds.width - 2 * ReaderMetrics.hInset)
        var y = ReaderMetrics.topInset

        if hasHeader {
            let hh = headerLineHeight()
            if let l = headerLeftAttr {
                l.draw(with: NSRect(x: ReaderMetrics.hInset, y: y, width: inner, height: hh + 2),
                       options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
            }
            if let r = headerRightAttr {
                let w = ceil(r.size().width)
                r.draw(with: NSRect(x: bounds.width - ReaderMetrics.hInset - w, y: y, width: w + 2, height: hh + 2),
                       options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
            }
            y += hh + ReaderMetrics.headerGap
            ReaderPalette.separator(for: mode, settings: settings).setStroke()
            let sep = NSBezierPath()
            sep.move(to: NSPoint(x: ReaderMetrics.hInset, y: y - 2))
            sep.line(to: NSPoint(x: bounds.width - ReaderMetrics.hInset, y: y - 2))
            sep.lineWidth = 1
            sep.stroke()
        }

        if let bodyAttr = bodyAttr {
            let h = max(0, bounds.height - y - ReaderMetrics.bottomInset)
            bodyAttr.draw(with: NSRect(x: ReaderMetrics.hInset, y: y, width: inner, height: h),
                          options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        }
    }

    // MARK: - 悬停跟踪

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let old = hoverArea { removeTrackingArea(old) }
        let area = NSTrackingArea(rect: bounds,
                                  options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        onHover?(true)
    }

    override func mouseExited(with event: NSEvent) {
        onHover?(false)
    }

    // MARK: - 拖拽移动 / 点击翻页 / 右键菜单

    override func mouseDown(with event: NSEvent) {
        dragStartMouse = NSEvent.mouseLocation
        dragStartOrigin = window?.frame.origin
        didDrag = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = dragStartMouse, let origin = dragStartOrigin, let window = window else { return }
        let cur = NSEvent.mouseLocation
        let dx = cur.x - start.x
        let dy = cur.y - start.y
        if !didDrag && (abs(dx) + abs(dy) > 3) { didDrag = true }
        if didDrag {
            var next = NSPoint(x: origin.x + dx, y: origin.y + dy)
            // 拖动时始终把窗口限制在屏幕可见范围内，避免拖出屏幕找不回来
            if let sf = (window.screen ?? NSScreen.main)?.visibleFrame {
                let size = window.frame.size
                next.x = min(max(next.x, sf.minX), max(sf.minX, sf.maxX - size.width))
                next.y = min(max(next.y, sf.minY), max(sf.minY, sf.maxY - size.height))
            }
            window.setFrameOrigin(next)
        }
    }

    override func mouseUp(with event: NSEvent) {
        if didDrag {
            onDragEnd?()
        } else {
            onNextPage?()
        }
        dragStartMouse = nil
        dragStartOrigin = nil
    }

    override func rightMouseDown(with event: NSEvent) {
        onContextMenu?()
    }
}

/// 悬浮阅读窗控制器：管理面板尺寸、位置、显隐和透明度（悬停显隐 / 老板屏）。
final class FloatingReaderController: NSObject {

    let settings: AppSettings
    let panel: FloatingReaderPanel
    let canvas: ReaderCanvasView

    var onNextPage: (() -> Void)?
    var onContextMenu: (() -> Void)?

    private var didPlace = false
    private(set) var isHovering = false
    private(set) var isBossLook = false

    init(settings: AppSettings) {
        self.settings = settings
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let width = CGFloat(settings.panelWidth)
        let rect = NSRect(x: screen.midX - width / 2, y: screen.midY, width: width, height: 80)
        panel = FloatingReaderPanel(rect: rect)
        canvas = ReaderCanvasView(frame: NSRect(origin: .zero, size: rect.size), settings: settings)
        super.init()

        panel.contentView = canvas
        canvas.autoresizingMask = [.width, .height]

        canvas.onHover = { [weak self] hovered in self?.hoverChanged(hovered) }
        canvas.onNextPage = { [weak self] in self?.onNextPage?() }
        canvas.onDragEnd = { [weak self] in self?.dragEnded() }
        canvas.onContextMenu = { [weak self] in self?.onContextMenu?() }
    }

    // MARK: 内容

    /// 更新显示内容并按内容重新计算高度（保持窗口上边缘不动）。
    func setPage(_ page: DisguisedPage, mode: DisguiseMode) {
        canvas.mode = mode
        canvas.page = page
        canvas.rebuildCache()

        let width = max(360, min(CGFloat(settings.panelWidth), (NSScreen.main?.visibleFrame.width ?? 1440) - 20))
        let height = max(32, canvas.requiredHeight(forWidth: width))

        var newFrame = panel.frame
        newFrame.size = NSSize(width: width, height: height)

        if didPlace {
            // 上边缘保持不动（坐标原点在左下角）
            newFrame.origin.y = panel.frame.maxY - height
        } else {
            didPlace = true
            if let x = settings.windowX, let top = settings.windowY {
                newFrame.origin.x = CGFloat(x)
                newFrame.origin.y = CGFloat(top) - height
            } else if let sf = NSScreen.main?.visibleFrame {
                newFrame.origin.x = sf.midX - width / 2
                newFrame.origin.y = sf.maxY - height - 12
            }
        }
        clampToScreen(&newFrame)
        panel.setFrame(newFrame, display: true)
        canvas.frame = NSRect(origin: .zero, size: newFrame.size)
        canvas.needsDisplay = true
        updateAlpha(animated: false)
    }

    private func clampToScreen(_ r: inout NSRect) {
        guard let sf = NSScreen.main?.visibleFrame else { return }
        if r.maxX > sf.maxX { r.origin.x = sf.maxX - r.width }
        if r.minX < sf.minX { r.origin.x = sf.minX }
        if r.maxY > sf.maxY { r.origin.y = sf.maxY - r.height }
        if r.minY < sf.minY { r.origin.y = sf.minY }
    }

    private func dragEnded() {
        settings.windowX = Double(panel.frame.origin.x)
        settings.windowY = Double(panel.frame.maxY)
    }

    // MARK: 显示 / 隐藏

    func setVisible(_ visible: Bool) {
        if visible {
            if !panel.isVisible { panel.orderFrontRegardless() }
        } else {
            if panel.isVisible { panel.orderOut(nil) }
            isHovering = false
        }
        updateAlpha(animated: false)
    }

    func setBossLook(_ active: Bool) {
        isBossLook = active
        updateAlpha(animated: false)
    }

    func resetHover() {
        isHovering = false
        updateAlpha(animated: false)
    }

    func hoverChanged(_ hovered: Bool) {
        if hovered == isHovering { return }
        isHovering = hovered
        updateAlpha(animated: true)
    }

    func updateAlpha(animated: Bool) {
        let target: CGFloat
        if isBossLook {
            target = CGFloat(settings.opacity)
        } else if settings.hoverShow {
            target = isHovering ? CGFloat(settings.opacity) : CGFloat(settings.hoverIdleOpacity)
        } else {
            target = CGFloat(settings.opacity)
        }
        if abs(panel.alphaValue - target) < 0.001 { return }
        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.16
                panel.animator().alphaValue = target
            }
        } else {
            panel.alphaValue = target
        }
    }

    /// 供设置窗口“重置窗口位置”用。
    func resetPosition() {
        settings.resetWindowPosition()
        didPlace = false
        if let sf = NSScreen.main?.visibleFrame, canvas.page != nil {
            let width = max(360, min(CGFloat(settings.panelWidth), sf.width - 20))
            let height = max(32, canvas.requiredHeight(forWidth: width))
            let frame = NSRect(x: sf.midX - width / 2, y: sf.maxY - height - 12, width: width, height: height)
            panel.setFrame(frame, display: true)
            didPlace = true
        }
    }
}
