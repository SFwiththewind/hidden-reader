import AppKit
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate {

    let settings = AppSettings()
    private(set) var store: LibraryStore!
    private(set) var reader: ReaderController!
    private(set) var floating: FloatingReaderController!
    private(set) var menuBar: MenuBarController!

    private(set) var isBoss = false
    private(set) var hotkeyFailures: [HotkeyAction: String] = [:]

    private var settingsWC: SettingsWindowController?
    private var libraryWC: LibraryWindowController?
    private var chapterWC: ChapterWindowController?

    // MARK: - 生命周期

    func applicationDidFinishLaunching(_ notification: Notification) {
        store = LibraryStore(root: AppPaths.appSupport)
        store.load()
        seedSampleIfNeeded()

        reader = ReaderController(store: store, settings: settings)
        reader.onChange = { [weak self] in self?.refreshAll() }

        floating = FloatingReaderController(settings: settings)
        floating.onNextPage = { [weak self] in
            guard let self = self else { return }
            if self.isBoss || !self.settings.clickToTurnPage { return }
            self.reader.nextPage()
        }
        floating.onContextMenu = { [weak self] in self?.menuBar.showMenuAtMouse() }

        menuBar = MenuBarController(app: self)

        reader.loadCurrentBook()
        installHotkeys()
        refreshAll()

        if store.books.isEmpty {
            DispatchQueue.main.async { [weak self] in self?.openLibrary() }
        }

        // 仅测试用：HIDDENREADER_TEST_OPEN=settings|library|chapters 启动后自动打开对应窗口
        if let open = ProcessInfo.processInfo.environment["HIDDENREADER_TEST_OPEN"] {
            DispatchQueue.main.async { [weak self] in
                switch open {
                case "settings": self?.openSettings()
                case "library": self?.openLibrary()
                case "chapters": self?.openChapters()
                default: break
                }
            }
        }
        if ProcessInfo.processInfo.environment["HIDDENREADER_TEST_BOSS"] == "1" {
            isBoss = true
            refreshAll()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store?.save()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    private func seedSampleIfNeeded() {
        if settings.didSeedSample || !store.books.isEmpty { return }
        settings.didSeedSample = true
        guard let url = Bundle.main.url(forResource: "sample-book", withExtension: "txt"),
              let data = try? Data(contentsOf: url),
              let decoded = TextCodec.decode(data) else { return }
        _ = try? store.importText(decoded, title: "三点半书肆（示例）")
    }

    // MARK: - 全局刷新（唯一渲染入口）

    /// 按当前状态刷新悬浮窗、菜单栏文字、图标。所有设置变更 / 翻页 / 换书都走这里。
    func refreshAll() {
        guard let reader = reader, let menuBar = menuBar, let floating = floating else { return }
        menuBar.setBossIcon(isBoss)

        guard reader.book != nil else {
            floating.setVisible(false)
            menuBar.setMenuText(nil)
            return
        }

        if isBoss {
            switch settings.bossStyle {
            case .disguiseScreen:
                let page = DisguiseRenderer.bossScreen(seed: Int(Date().timeIntervalSince1970 / 3),
                                                       columns: currentColumns(), now: Date())
                floating.setBossLook(true)
                floating.setPage(page, mode: .log)
                floating.setVisible(true)
                menuBar.setMenuText(fakeBossMenuText())
            case .hideCompletely:
                floating.setVisible(false)
                menuBar.setMenuText(nil)
            }
            return
        }

        let text = reader.currentPageText()
        let mode = settings.disguise
        let page = DisguiseRenderer.render(plainText: text, mode: mode,
                                           pageIndex: reader.pageIndex,
                                           columns: currentColumns(), now: Date())
        floating.setBossLook(false)
        floating.setPage(page, mode: mode)
        floating.setVisible(settings.showFloating)

        if settings.menuBarText {
            menuBar.setMenuText(menuText(for: text))
        } else {
            menuBar.setMenuText(nil)
        }
    }

    private func currentColumns() -> Int {
        let font = NSFont.monospacedSystemFont(ofSize: CGFloat(settings.fontSize), weight: .regular)
        let cw = ("M" as NSString).size(withAttributes: [.font: font]).width
        let inner = CGFloat(settings.panelWidth) - 2 * ReaderMetrics.hInset
        return max(30, Int(inner / max(1, cw)) - 1)
    }

    private func menuText(for text: String) -> String {
        let flat = text.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
        let chars = Array(flat)
        let n = max(1, settings.menuBarChars)
        if chars.count <= n { return flat }
        return String(chars.prefix(n)) + "…"
    }

    private func fakeBossMenuText() -> String {
        let t = Int(Date().timeIntervalSince1970)
        let cpu = 6 + (t % 17)
        let mem = 42 + ((t / 3) % 19)
        return "CPU \(cpu)% · MEM \(mem)%"
    }

    // MARK: - 设置变化

    func applySettingsChanged() {
        reader.syncLayoutWithSettings()
        refreshAll()
    }

    func toggleShowFloating() {
        settings.showFloating.toggle()
        refreshAll()
    }

    func toggleHoverShow() {
        settings.hoverShow.toggle()
        refreshAll()
    }

    func toggleMenuBarText() {
        settings.menuBarText.toggle()
        refreshAll()
    }

    func setDisguise(_ mode: DisguiseMode) {
        settings.disguise = mode
        refreshAll()
    }

    func setBossStyle(_ style: BossStyle) {
        settings.bossStyle = style
        refreshAll()
    }

    // MARK: - 老板键

    func toggleBoss() {
        guard reader.book != nil else { return }
        isBoss.toggle()
        refreshAll()
    }

    // MARK: - 翻页 / 章节

    func nextPage() {
        guard !isBoss else { return }
        reader.nextPage()
    }

    func prevPage() {
        guard !isBoss else { return }
        reader.previousPage()
    }

    func nextChapter() {
        guard !isBoss else { return }
        reader.nextChapter()
    }

    func prevChapter() {
        guard !isBoss else { return }
        reader.previousChapter()
    }

    func jumpToChapter(_ index: Int) {
        if isBoss { isBoss = false }
        reader.goToChapter(index)
    }

    // MARK: - 书库

    func selectBook(_ id: UUID) {
        isBoss = false
        reader.openBook(id: id)
        refreshAll()
    }

    func deleteBook(id: UUID) {
        let wasCurrent = reader.book?.id == id
        store.remove(id: id)
        if wasCurrent { reader.loadCurrentBook() }
        refreshAll()
        libraryWC?.reload()
    }

    @discardableResult
    func importBook(from url: URL) throws -> Book {
        let data = try Data(contentsOf: url)
        guard let decoded = TextCodec.decode(data) else { throw LibraryError.emptyText }
        let title = url.deletingPathExtension().lastPathComponent
        let book = try store.importText(decoded, title: title)
        isBoss = false
        reader.openBook(id: book.id)
        refreshAll()
        libraryWC?.reload()
        return book
    }

    func importBookFromPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "txt") ?? .plainText]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.title = "导入 TXT 小说"
        panel.message = "选择一本 TXT 小说（自动识别 UTF-8 / GBK / UTF-16 编码）"
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try importBook(from: url)
                libraryWC?.reload()
            } catch {
                presentAlert("导入失败", error.localizedDescription)
            }
        }
    }

    private func presentAlert(_ title: String, _ message: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = message
        a.runModal()
    }

    // MARK: - 窗口

    func openLibrary() {
        if libraryWC == nil { libraryWC = LibraryWindowController(app: self) }
        libraryWC?.show()
    }

    func openChapters() {
        if chapterWC == nil { chapterWC = ChapterWindowController(app: self) }
        chapterWC?.show()
    }

    func openSettings() {
        if settingsWC == nil { settingsWC = SettingsWindowController(app: self) }
        settingsWC?.show()
    }

    func quitApp() {
        store?.save()
        NSApp.terminate(nil)
    }

    // MARK: - 全局热键

    func installHotkeys() {
        if ProcessInfo.processInfo.environment["HIDDENREADER_NO_HOTKEYS"] == "1" { return }
        HotKeyManager.shared.unregisterAll()
        hotkeyFailures.removeAll()
        for action in HotkeyAction.allCases {
            let combo = settings.keyCombo(for: action)
            let ok = HotKeyManager.shared.register(combo) { [weak self] in
                self?.handleHotkey(action)
            }
            if !ok { hotkeyFailures[action] = "无法注册 \(combo.display)（可能被其他 App 占用）" }
        }
        if !hotkeyFailures.isEmpty {
            NSLog("HiddenReader: hotkey failures: \(hotkeyFailures)")
        }
        // 诊断文件：记录每个热键的注册结果（方便排查冲突）
        let lines = HotkeyAction.allCases.map { action in
            let combo = settings.keyCombo(for: action)
            return "\(action.rawValue)  \(combo.display)  \(hotkeyFailures[action] ?? "OK")"
        }
        try? (lines.joined(separator: "\n") + "\n").write(
            to: AppPaths.appSupport.appendingPathComponent("hotkey-status.txt"),
            atomically: true, encoding: .utf8)
    }

    private func handleHotkey(_ action: HotkeyAction) {
        if action == .boss {
            toggleBoss()
            return
        }
        if isBoss { return }
        switch action {
        case .nextPage: reader.nextPage()
        case .previousPage: reader.previousPage()
        case .toggleHover: toggleHoverShow()
        case .toggleMenuBarText: toggleMenuBarText()
        case .boss: break
        }
    }
}
