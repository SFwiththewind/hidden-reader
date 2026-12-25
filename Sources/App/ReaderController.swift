import Foundation

/// 阅读状态机：当前书、分页布局、页码与章节跳转。纯状态逻辑，UI 通过 onChange 收到刷新通知。
final class ReaderController {
    let store: LibraryStore
    let settings: AppSettings

    private(set) var book: Book?
    private(set) var layout: BookLayout?
    private(set) var pageIndex: Int = 0
    private(set) var text: NSString = ""
    private var layoutBudget: Int = 0

    /// 页面变化（翻页 / 换书 / 跳章）
    var onChange: (() -> Void)?

    init(store: LibraryStore, settings: AppSettings) {
        self.store = store
        self.settings = settings
    }

    var hasBook: Bool { book != nil }

    var pageCount: Int { layout?.pageCount ?? 0 }

    // MARK: 打开书

    /// 启动时打开书库当前书（若有）。
    @discardableResult
    func loadCurrentBook() -> Bool {
        guard let b = store.currentBook else {
            book = nil
            layout = nil
            text = ""
            pageIndex = 0
            return false
        }
        return openBook(id: b.id)
    }

    @discardableResult
    func openBook(id: UUID) -> Bool {
        guard let b = store.book(id: id), let raw = store.text(for: b) else {
            NSLog("HiddenReader: cannot open book \(id)")
            return false
        }
        book = b
        text = raw as NSString
        layout = nil
        layoutBudget = 0
        store.setCurrent(id)
        rebuildLayout(cursor: b.cursor)
        onChange?()
        return true
    }

    /// 刷新当前书（导入新书 / 删除当前书后调用）。
    @discardableResult
    func reloadCurrentBook() -> Bool {
        guard let id = store.currentID else {
            book = nil
            layout = nil
            text = ""
            pageIndex = 0
            onChange?()
            return false
        }
        return openBook(id: id)
    }

    // MARK: 布局

    /// 按当前字号设置重建分页。`cursor` 缺省为当前页起点。
    func rebuildLayout(cursor: Int? = nil) {
        guard let b = book else { return }
        let pos = cursor ?? (layout.map { $0.pageRange(pageIndex).location } ?? b.cursor)
        let budget = max(30, settings.charsPerPage)
        if layout == nil || layoutBudget != budget {
            layout = BookLayout(text: text, budget: budget)
            layoutBudget = budget
        }
        guard let lay = layout else { return }
        pageIndex = lay.pageIndex(containing: min(max(0, pos), max(0, text.length - 1)))
    }

    /// 设置里改了每页字数后调用：尽量保持当前阅读位置。
    func syncLayoutWithSettings() {
        guard book != nil else { return }
        let pos = currentPageStart()
        rebuildLayout(cursor: pos)
    }

    // MARK: 页

    func currentPageRange() -> NSRange {
        layout?.pageRange(pageIndex) ?? NSRange(location: 0, length: 0)
    }

    func currentPageStart() -> Int {
        layout?.pageRange(pageIndex).location ?? 0
    }

    /// 当前页正文（直接取自原文，保证字符不丢）。
    func currentPageText() -> String {
        let r = currentPageRange()
        guard r.length > 0 else { return "" }
        return text.substring(with: r)
    }

    @discardableResult
    func nextPage() -> Bool {
        guard let lay = layout, pageIndex + 1 < lay.pageCount else { return false }
        pageIndex += 1
        persist()
        onChange?()
        return true
    }

    @discardableResult
    func previousPage() -> Bool {
        guard let lay = layout, pageIndex > 0, pageIndex - 1 < lay.pageCount else { return false }
        pageIndex -= 1
        persist()
        onChange?()
        return true
    }

    private func persist() {
        guard var b = book, let lay = layout else { return }
        b.cursor = lay.pageRange(pageIndex).location
        b.lastReadAt = Date()
        book = b
        store.update(b)
        store.save()
    }

    /// 把阅读位置设置到正文中的任意 UTF-16 偏移（供菜单栏按段翻页时同步进度与悬浮窗页码）。
    /// 不做页首对齐：确保菜单栏下一段起点不会因为对齐到页首而往回跳、造成重读或跳字。
    func moveToOffset(_ offset: Int) {
        guard let b = book, layout != nil else { return }
        let clamped = min(max(0, offset), max(0, text.length - 1))
        if layout == nil || layoutBudget != settings.charsPerPage {
            layout = BookLayout(text: text, budget: settings.charsPerPage)
            layoutBudget = settings.charsPerPage
        }
        guard let lay = layout else { return }
        pageIndex = lay.pageIndex(containing: clamped)
        persistCursor(exact: clamped, lastRead: Date())
    }

    /// 返回游标所在页的起点（供「从悬浮窗同步到菜单栏」时对齐）。
    func currentPosition() -> Int {
        guard let b = book, let lay = layout else { return 0 }
        return lay.pageRange(pageIndex).location
    }

    private func persistCursor(exact cursor: Int, lastRead: Date) {
        guard var b = book else { return }
        b.cursor = cursor
        b.lastReadAt = lastRead
        book = b
        store.update(b)
        store.save()
    }

    // MARK: 章节

    var chapters: [Chapter] { book?.chapters ?? [] }

    /// 当前页起点所在章（在第一篇章之前时返回 -1）。
    func currentChapterIndex() -> Int {
        guard let b = book else { return -1 }
        let pos = currentPageStart()
        var found = -1
        for (i, c) in b.chapters.enumerated() {
            if c.start <= pos { found = i } else { break }
        }
        return found
    }

    var currentChapterTitle: String? {
        let i = currentChapterIndex()
        guard i >= 0, i < chapters.count else { return nil }
        return chapters[i].title
    }

    func goToChapter(_ index: Int) {
        guard let b = book, let lay = layout, index >= 0, index < b.chapters.count else { return }
        pageIndex = lay.pageIndex(containing: b.chapters[index].start)
        persist()
        onChange?()
    }

    @discardableResult
    func nextChapter() -> Bool {
        guard let b = book, !b.chapters.isEmpty else { return false }
        let cur = currentChapterIndex()
        if cur < 0 { goToChapter(0); return true }
        if cur + 1 >= b.chapters.count { return false }
        goToChapter(cur + 1)
        return true
    }

    @discardableResult
    func previousChapter() -> Bool {
        guard let b = book, !b.chapters.isEmpty else { return false }
        let cur = currentChapterIndex()
        if cur < 0 { return false }
        let pos = currentPageStart()
        // 已在某章第一页 → 跳到上一章；否则先回到本章第一页
        if pos > b.chapters[cur].start {
            goToChapter(cur)
            return true
        }
        if cur > 0 {
            goToChapter(cur - 1)
            return true
        }
        return false
    }
}
