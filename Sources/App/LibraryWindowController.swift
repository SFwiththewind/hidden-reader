import AppKit

/// 书库窗口：列出已导入的 TXT，支持导入 / 删除 / 开始阅读。
final class LibraryWindowController: NSObject, NSTableViewDataSource, NSTableViewDelegate {

    private unowned let app: AppDelegate
    private var window: NSWindow!
    private var table: NSTableView!
    private var summaryLabel: NSTextField!
    private var books: [Book] = []

    init(app: AppDelegate) {
        self.app = app
        super.init()
        buildWindow()
    }

    private func buildWindow() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 660, height: 460),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "隐阅 · 书库"
        window.minSize = NSSize(width: 560, height: 360)
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.center()

        let content = NSView(frame: NSRect(x: 0, y: 0, width: 660, height: 460))
        content.autoresizingMask = [.width, .height]
        window.contentView = content

        let scroll = NSScrollView(frame: NSRect(x: 20, y: 70, width: 620, height: 350))
        scroll.autoresizingMask = [.width, .height]
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        let tv = NSTableView()
        tv.rowHeight = 26
        tv.usesAlternatingRowBackgroundColors = true
        tv.allowsMultipleSelection = false
        tv.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        tv.dataSource = self
        tv.delegate = self
        tv.target = self
        tv.doubleAction = #selector(openSelected)
        let cols: [(String, String, CGFloat)] = [
            ("title", "书名", 280), ("progress", "进度", 110), ("chapters", "章节", 70), ("encoding", "编码", 120)
        ]
        for (id, title, width) in cols {
            let c = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(id))
            c.title = title
            c.width = width
            tv.addTableColumn(c)
        }
        scroll.documentView = tv
        content.addSubview(scroll)
        table = tv

        let importBtn = NSButton(title: "导入 TXT…", target: self, action: #selector(importTXT))
        importBtn.bezelStyle = .rounded
        importBtn.frame = NSRect(x: 20, y: 24, width: 110, height: 30)
        importBtn.autoresizingMask = [.maxXMargin]
        content.addSubview(importBtn)

        let readBtn = NSButton(title: "开始阅读", target: self, action: #selector(openSelected))
        readBtn.bezelStyle = .rounded
        readBtn.keyEquivalent = "\r"
        readBtn.frame = NSRect(x: 138, y: 24, width: 100, height: 30)
        readBtn.autoresizingMask = [.maxXMargin]
        content.addSubview(readBtn)

        let deleteBtn = NSButton(title: "删除", target: self, action: #selector(deleteSelected))
        deleteBtn.bezelStyle = .rounded
        deleteBtn.frame = NSRect(x: 246, y: 24, width: 80, height: 30)
        deleteBtn.autoresizingMask = [.maxXMargin]
        content.addSubview(deleteBtn)

        summaryLabel = NSTextField(labelWithString: "")
        summaryLabel.font = NSFont.systemFont(ofSize: 11)
        summaryLabel.textColor = .secondaryLabelColor
        summaryLabel.alignment = .right
        summaryLabel.frame = NSRect(x: 330, y: 30, width: 310, height: 18)
        summaryLabel.autoresizingMask = [.minXMargin]
        content.addSubview(summaryLabel)
    }

    func show() {
        reload()
        NSApp.activate(ignoringOtherApps: true)
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    func reload() {
        books = app.store.booksByRecent()
        table.reloadData()
        summaryLabel.stringValue = "共 \(books.count) 本 · 双击可开始阅读"
    }

    // MARK: - 表格

    func numberOfRows(in tableView: NSTableView) -> Int { books.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let column = tableColumn, row < books.count else { return nil }
        let book = books[row]
        let id = column.identifier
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
        let tf = cell.textField
        switch id.rawValue {
        case "title":
            tf?.stringValue = book.title
            tf?.font = NSFont.systemFont(ofSize: 13)
        case "progress":
            tf?.stringValue = String(format: "%.0f%%", book.progress * 100)
            tf?.textColor = .secondaryLabelColor
        case "chapters":
            tf?.stringValue = "\(book.chapterCount)"
            tf?.textColor = .secondaryLabelColor
        case "encoding":
            tf?.stringValue = book.encoding
            tf?.font = NSFont.systemFont(ofSize: 11)
            tf?.textColor = .secondaryLabelColor
        default:
            break
        }
        return cell
    }

    private var selectedBook: Book? {
        let row = table.selectedRow
        guard row >= 0, row < books.count else { return nil }
        return books[row]
    }

    // MARK: - 操作

    @objc private func openSelected() {
        guard let b = selectedBook else { return }
        app.selectBook(b.id)
        window.orderOut(nil)
    }

    @objc private func importTXT() {
        app.importBookFromPanel()
        reload()
    }

    @objc private func deleteSelected() {
        guard let b = selectedBook else { return }
        let alert = NSAlert()
        alert.messageText = "删除《\(b.title)》？"
        alert.informativeText = "会从书库移除这本书和它的阅读进度（不会动你的原始 TXT 文件）。"
        alert.addButton(withTitle: "删除")
        alert.addButton(withTitle: "取消")
        alert.alertStyle = .warning
        if alert.runModal() == .alertFirstButtonReturn {
            app.deleteBook(id: b.id)
            reload()
        }
    }
}
