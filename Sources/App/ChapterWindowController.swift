import AppKit

/// 章节目录窗口：可搜索，双击或回车跳转。
final class ChapterWindowController: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {

    private unowned let app: AppDelegate
    private var window: NSWindow!
    private var table: NSTableView!
    private var search: NSSearchField!
    private var chapters: [Chapter] = []
    private var filtered: [Chapter] = []
    private var currentIndex: Int = -1

    init(app: AppDelegate) {
        self.app = app
        super.init()
        buildWindow()
    }

    private func buildWindow() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 540),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "隐阅 · 章节"
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.center()

        let content = NSView(frame: NSRect(x: 0, y: 0, width: 460, height: 540))
        content.autoresizingMask = [.width, .height]
        window.contentView = content

        search = NSSearchField(frame: NSRect(x: 16, y: 496, width: 428, height: 28))
        search.autoresizingMask = [.width, .minYMargin]
        search.placeholderString = "搜索章节标题（例如：12 或 风起）"
        search.delegate = self
        content.addSubview(search)

        let scroll = NSScrollView(frame: NSRect(x: 16, y: 52, width: 428, height: 434))
        scroll.autoresizingMask = [.width, .height]
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        let tv = NSTableView()
        tv.rowHeight = 24
        tv.usesAlternatingRowBackgroundColors = true
        tv.allowsMultipleSelection = false
        tv.dataSource = self
        tv.delegate = self
        tv.target = self
        tv.doubleAction = #selector(jumpSelected)
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("chapter"))
        col.title = "章节"
        col.width = 400
        tv.addTableColumn(col)
        scroll.documentView = tv
        content.addSubview(scroll)
        table = tv

        let jumpBtn = NSButton(title: "跳转到所选章节", target: self, action: #selector(jumpSelected))
        jumpBtn.bezelStyle = .rounded
        jumpBtn.keyEquivalent = "\r"
        jumpBtn.frame = NSRect(x: 16, y: 14, width: 150, height: 30)
        content.addSubview(jumpBtn)
    }

    func show() {
        chapters = app.reader.chapters
        filtered = chapters
        currentIndex = app.reader.currentChapterIndex()
        search.stringValue = ""
        window.title = "隐阅 · 章节 — 《\(app.reader.book?.title ?? "")》"
        table.reloadData()
        if currentIndex >= 0, currentIndex < filtered.count {
            table.selectRowIndexes(IndexSet(integer: currentIndex), byExtendingSelection: false)
            table.scrollRowToVisible(currentIndex)
        }
        NSApp.activate(ignoringOtherApps: true)
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(search)
    }

    func controlTextDidChange(_ obj: Notification) {
        let q = search.stringValue.trimmingCharacters(in: .whitespaces).lowercased()
        if q.isEmpty {
            filtered = chapters
        } else {
            filtered = chapters.filter { $0.title.lowercased().contains(q) }
        }
        table.reloadData()
    }

    func numberOfRows(in tableView: NSTableView) -> Int { filtered.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row < filtered.count else { return nil }
        let id = NSUserInterfaceItemIdentifier("chapterCell")
        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = id
            let tf = NSTextField(labelWithString: "")
            tf.translatesAutoresizingMaskIntoConstraints = false
            tf.lineBreakMode = .byTruncatingTail
            cell.addSubview(tf)
            cell.textField = tf
            NSLayoutConstraint.activate([
                tf.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                tf.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                tf.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
            ])
        }
        let chapter = filtered[row]
        cell.textField?.stringValue = chapter.title
        cell.textField?.font = chapter.index == currentIndex
            ? NSFont.systemFont(ofSize: 13, weight: .semibold)
            : NSFont.systemFont(ofSize: 13)
        return cell
    }

    @objc private func jumpSelected() {
        let row = table.clickedRow >= 0 ? table.clickedRow : table.selectedRow
        guard row >= 0, row < filtered.count else { return }
        app.jumpToChapter(filtered[row].index)
        window.orderOut(nil)
    }
}
