import AppKit

/// 菜单栏：一个图标 status item（左键弹主菜单）+ 一个可选的「当前页小字」status item
/// （左键翻下一页，右键弹主菜单）。
final class MenuBarController: NSObject {

    private let app: AppDelegate
    private let settings: AppSettings
    private let iconItem: NSStatusItem
    private let textItem: NSStatusItem
    private var isBossIcon = false

    init(app: AppDelegate) {
        self.app = app
        self.settings = app.settings
        iconItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        textItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        if let button = iconItem.button {
            button.image = Self.symbol("book.closed.fill")
            button.toolTip = "隐阅 · 摸鱼阅读器"
            button.target = self
            button.action = #selector(iconClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        textItem.isVisible = false
        if let button = textItem.button {
            button.target = self
            button.action = #selector(textClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = "隐阅 · 左键下一页 · 右键菜单"
        }
    }

    private static func symbol(_ name: String) -> NSImage? {
        let cfg = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium)
        let img = NSImage(systemSymbolName: name, accessibilityDescription: "隐阅")?.withSymbolConfiguration(cfg)
        img?.isTemplate = true
        return img
    }

    // MARK: - 状态栏文字

    func setMenuText(_ text: String?) {
        guard let text = text, !text.isEmpty else {
            textItem.isVisible = false
            return
        }
        textItem.isVisible = true
        if let button = textItem.button {
            let font = NSFont.monospacedSystemFont(ofSize: CGFloat(settings.menuBarFontSize), weight: .regular)
            button.attributedTitle = NSAttributedString(string: text, attributes: [.font: font])
        }
    }

    func setBossIcon(_ boss: Bool) {
        if boss == isBossIcon { return }
        isBossIcon = boss
        iconItem.button?.image = Self.symbol(boss ? "terminal.fill" : "book.closed.fill")
    }

    // MARK: - 点击

    @objc private func iconClicked(_ sender: Any?) {
        showMenu()
    }

    @objc private func textClicked(_ sender: Any?) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.option) == true {
            showMenu()
        } else {
            app.nextPage()
        }
    }

    // MARK: - 菜单

    func showMenu() {
        let menu = buildMenu()
        if let button = iconItem.button {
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
            let info = NSMenuItem(title: "第 \(reader.pageIndex + 1) / \(max(1, reader.pageCount)) 页  ·  \(chapter)", action: nil, keyEquivalent: "")
            info.isEnabled = false
            menu.addItem(info)
        } else {
            let empty = NSMenuItem(title: "还没有书 — 先导入一本 TXT", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        }
        menu.addItem(.separator())

        menu.addItem(makeItem("上一页        \(comboLabel(.previousPage))", #selector(menuPrevPage), enabled: reader.pageIndex > 0))
        menu.addItem(makeItem("下一页        \(comboLabel(.nextPage))", #selector(menuNextPage), enabled: reader.pageIndex + 1 < reader.pageCount))
        let ci = reader.currentChapterIndex()
        menu.addItem(makeItem("上一章", #selector(menuPrevChapter), enabled: ci > 0))
        menu.addItem(makeItem("下一章", #selector(menuNextChapter), enabled: ci + 1 < reader.chapters.count))
        menu.addItem(makeItem("章节列表…", #selector(menuOpenChapters), enabled: !reader.chapters.isEmpty))
        menu.addItem(.separator())

        // 书籍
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

    @objc private func menuPrevPage() { app.prevPage() }
    @objc private func menuNextPage() { app.nextPage() }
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
