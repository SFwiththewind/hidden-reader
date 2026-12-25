import AppKit

/// 菜单栏只使用**一个** NSStatusItem：图标和小字在同一个按钮里（imagePosition = .imageLeft）。
/// 这样图标和小字永远不会被系统拆散、也不会被别的图标插到中间导致挤压或隐藏。
final class MenuBarController: NSObject {

    private let app: AppDelegate
    private let settings: AppSettings
    private let item: NSStatusItem

    /// 当前是否在小字模式；当前菜单栏文字在屏幕上是否可见（供自检使用）
    private(set) var isTextMode = false
    private var lastIconSymbol = "book.closed.fill"
    private var checkGeneration = 0
    var onSystemHidden: (() -> Void)?

    init(app: AppDelegate) {
        self.app = app
        self.settings = app.settings
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        if let button = item.button {
            button.target = self
            button.action = #selector(clicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageOnly
            button.image = Self.symbol("book.closed.fill", pointSize: 15)
        }
        item.length = NSStatusItem.squareLength
        updateToolTip()
    }

    private static func symbol(_ name: String, pointSize: CGFloat) -> NSImage? {
        let cfg = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)
        let img = NSImage(systemSymbolName: name, accessibilityDescription: "隐阅")?.withSymbolConfiguration(cfg)
        img?.isTemplate = true
        return img
    }

    private func setIcon(_ name: String, pointSize: CGFloat) {
        if lastIconSymbol != name || abs((item.button?.image?.size.width ?? 0) - pointSize * 1.2) > 1 {
            lastIconSymbol = name
        }
        item.button?.image = Self.symbol(name, pointSize: pointSize)
    }

    private func updateToolTip(charCount: Int = 0) {
        if isTextMode {
            item.button?.toolTip = charCount > 0
                ? "隐阅 · 本段显示 \(charCount) 字 · 左键下一段（翻 \(charCount) 字）· 右键菜单"
                : "隐阅 · 左键下一段 · 右键菜单"
        } else {
            item.button?.toolTip = "隐阅 · 摸鱼阅读器"
        }
    }

    // MARK: - 显示更新

    func setBossIcon(_ boss: Bool) {
        setIcon(boss ? "terminal.fill" : "book.closed.fill", pointSize: isTextMode ? 12 : 15)
    }

    /// text 为 nil 或空 → 纯图标模式；否则图标+小字在同一状态项。
    func setMenuText(_ text: String?, charCount: Int = 0) {
        guard let text = text, !text.isEmpty else {
            checkGeneration += 1
            isTextMode = false
            item.length = NSStatusItem.squareLength
            if let button = item.button {
                button.imagePosition = .imageOnly
                button.attributedTitle = NSAttributedString(string: "")
                button.title = ""
            }
            setIcon(app.isBoss ? "terminal.fill" : "book.closed.fill", pointSize: 15)
            updateToolTip()
            return
        }

        isTextMode = true
        item.length = NSStatusItem.variableLength
        if let button = item.button {
            button.imagePosition = .imageLeft
            button.attributedTitle = NSAttributedString(string: text, attributes: [.font: currentFont()])
        }
        setIcon(app.isBoss ? "terminal.fill" : "book.closed.fill", pointSize: 12)
        if charCount > 0 {
            item.button?.toolTip = "隐阅 · 本段 \(charCount) 字 · 左键下一段（前进 \(charCount) 字）· 右键菜单"
        } else {
            updateToolTip()
        }

        if settings.menuBarAutoWidth {
            scheduleVisibilityCheck()
        }
    }

    func currentFont() -> NSFont {
        NSFont.monospacedSystemFont(ofSize: CGFloat(settings.menuBarFontSize), weight: .regular)
    }

    /// 延迟检查菜单栏项是否被系统隐藏（occlusionState 不含 .visible 即被系统收起/隐藏）。
    /// 若被隐藏，通知 AppDelegate 收窄当前段重画，确保文字始终完整可见。
    private func scheduleVisibilityCheck() {
        checkGeneration += 1
        let gen = checkGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self = self, self.checkGeneration == gen, self.isTextMode, self.settings.menuBarAutoWidth else { return }
            let visible = self.item.button?.window?.occlusionState.contains(.visible) ?? true
            if !visible {
                self.onSystemHidden?()
            }
        }
    }

    // MARK: - 点击

    @objc private func clicked(_ sender: Any?) {
        let event = NSApp.currentEvent
        if isTextMode && (event?.type == .leftMouseUp) && event?.modifierFlags.contains(.option) != true {
            app.menuBarNext()
        } else {
            showMenu()
        }
    }

    // MARK: - 菜单

    func showMenu() {
        let menu = buildMenu()
        if let button = item.button {
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
        }
    }

    func showMenuAtMouse() {
        let menu = buildMenu()
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    private func makeItem(_ title: String, _ action: Selector?, enabled: Bool = true, state: NSControl.StateValue = .off) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.isEnabled = enabled
        item.state = state
        return item
    }

    private func comboLabel(_ action: HotkeyAction) -> String {
        return settings.keyCombo(for: action).display
    }

    private func addSubmenu(_ parent: NSMenu, title: String, builder: (NSMenu) -> Void) {
        let sub = NSMenu()
        sub.autoenablesItems = false
        builder(sub)
        let parentItem = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        parentItem.submenu = sub
        parent.addItem(parentItem)
    }

    func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let reader = app.reader!
        let hasBook = reader.book != nil

        if app.isBoss {
            menu.addItem(makeItem("● 老板模式中 — 点此退出（\(comboLabel(.boss))）", #selector(menuToggleBoss)))
            menu.addItem(.separator())
        }

        if let book = reader.book, hasBook {
            let titleItem = NSMenuItem(title: "《\(book.title)》", action: nil, keyEquivalent: "")
            titleItem.isEnabled = false
            menu.addItem(titleItem)
            let chapter = reader.currentChapterTitle ?? "—"
            let posLabel = settings.menuBarText
                ? "第 \(reader.pageIndex + 1) / \(max(1, reader.pageCount)) 页（小字翻页按当前显示字数）"
                : "第 \(reader.pageIndex + 1) / \(max(1, reader.pageCount)) 页  ·  \(chapter)"
            let info = NSMenuItem(title: posLabel, action: nil, keyEquivalent: "")
            info.isEnabled = false
            menu.addItem(info)
        } else {
            let empty = NSMenuItem(title: "还没有书 — 先导入一本 TXT", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        }
        menu.addItem(.separator())

        if settings.menuBarText {
            // 菜单栏模式：翻页严格按当前菜单栏显示的字数推进，一个字都不跳
            let canNext = !app.isBoss && app.menuCanNext()
            let canPrev = !app.isBoss && app.menuCanPrev()
            menu.addItem(makeItem("上一段（按小字显示字数）        \(comboLabel(.previousPage))", #selector(menuPrevMenuSeg), enabled: canPrev))
            menu.addItem(makeItem("下一段（按小字显示字数）        \(comboLabel(.nextPage))", #selector(menuNextMenuSeg), enabled: canNext))
            menu.addItem(.separator())
        }

        menu.addItem(makeItem(settings.menuBarText ? "上一页（悬浮窗整页）" : "上一页        \(comboLabel(.previousPage))", #selector(menuPrevPage), enabled: !app.isBoss && reader.pageIndex > 0))
        menu.addItem(makeItem(settings.menuBarText ? "下一页（悬浮窗整页）" : "下一页        \(comboLabel(.nextPage))", #selector(menuNextPage), enabled: !app.isBoss && reader.pageIndex + 1 < reader.pageCount))
        let ci = reader.currentChapterIndex()
        menu.addItem(makeItem("上一章", #selector(menuPrevChapter), enabled: !app.isBoss && ci > 0))
        menu.addItem(makeItem("下一章", #selector(menuNextChapter), enabled: !app.isBoss && ci + 1 < reader.chapters.count))
        menu.addItem(makeItem("章节列表…", #selector(menuOpenChapters), enabled: !reader.chapters.isEmpty))
        menu.addItem(.separator())

        addSubmenu(menu, title: "书籍") { sub in
            for b in app.store.booksByRecent() {
                let item = NSMenuItem(title: b.title, action: #selector(self.menuSelectBook(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = b.id
                item.state = (b.id == reader.book?.id) ? .on : .off
                sub.addItem(item)
            }
            if !app.store.books.isEmpty { sub.addItem(.separator()) }
            let imp = NSMenuItem(title: "导入 TXT…", action: #selector(self.menuImportBook), keyEquivalent: "")
            imp.target = self
            sub.addItem(imp)
            let lib = NSMenuItem(title: "打开书库…", action: #selector(self.menuOpenLibrary), keyEquivalent: "")
            lib.target = self
            sub.addItem(lib)
        }

        menu.addItem(makeItem("显示悬浮窗", #selector(menuToggleFloating), state: settings.showFloating ? .on : .off))
        menu.addItem(makeItem("鼠标悬停显隐", #selector(menuToggleHover), state: settings.hoverShow ? .on : .off))
        menu.addItem(makeItem("菜单栏小字模式        \(comboLabel(.toggleMenuBarText))", #selector(menuToggleMenuBarText), state: settings.menuBarText ? .on : .off))

        addSubmenu(menu, title: "伪装外观") { sub in
            for mode in DisguiseMode.allCases {
                let item = NSMenuItem(title: mode.title, action: #selector(self.menuSetDisguise(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = mode.rawValue
                item.state = (settings.disguise == mode) ? .on : .off
                sub.addItem(item)
            }
        }
        addSubmenu(menu, title: "老板键行为") { sub in
            for style in BossStyle.allCases {
                let item = NSMenuItem(title: style.title, action: #selector(self.menuSetBossStyle(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = style.rawValue
                item.state = (settings.bossStyle == style) ? .on : .off
                sub.addItem(item)
            }
        }
        menu.addItem(makeItem("老板键：进入伪装 / 恢复（\(comboLabel(.boss))）", #selector(menuToggleBoss)))
        menu.addItem(.separator())
        menu.addItem(makeItem("设置…", #selector(menuOpenSettings)))
        menu.addItem(makeItem("退出隐阅", #selector(menuQuit)))
        return menu
    }

    // MARK: - 菜单动作

    @objc private func menuPrevPage() { app.prevFullPage() }
    @objc private func menuNextPage() { app.nextFullPage() }
    @objc private func menuPrevMenuSeg() { app.menuBarPrev() }
    @objc private func menuNextMenuSeg() { app.menuBarNext() }
    @objc private func menuPrevChapter() { app.prevChapter() }
    @objc private func menuNextChapter() { app.nextChapter() }
    @objc private func menuOpenChapters() { app.openChapters() }
    @objc private func menuOpenLibrary() { app.openLibrary() }
    @objc private func menuImportBook() { app.importBookFromPanel() }
    @objc private func menuOpenSettings() { app.openSettings() }
    @objc private func menuQuit() { app.quitApp() }
    @objc private func menuToggleBoss() { app.toggleBoss() }
    @objc private func menuToggleFloating() { app.toggleShowFloating() }
    @objc private func menuToggleHover() { app.toggleHoverShow() }
    @objc private func menuToggleMenuBarText() { app.toggleMenuBarText() }

    @objc private func menuSelectBook(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? UUID { app.selectBook(id) }
    }

    @objc private func menuSetDisguise(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let mode = DisguiseMode(rawValue: raw) {
            app.setDisguise(mode)
        }
    }

    @objc private func menuSetBossStyle(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let style = BossStyle(rawValue: raw) {
            app.setBossStyle(style)
        }
    }
}
