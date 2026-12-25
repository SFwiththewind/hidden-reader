import Foundation

struct Book: Codable, Identifiable, Equatable {
    var id: UUID
    var title: String
    /// 原文件识别出的编码名（UTF-8 / GB18030 / ...）
    var encoding: String
    /// 正文字符数（UTF-16 码元）
    var length: Int
    /// 阅读游标：正文中的 UTF-16 偏移
    var cursor: Int
    var chapters: [Chapter]
    var addedAt: Date
    var lastReadAt: Date
    /// 书库目录 books/ 下的正文文件名（始终为 UTF-8 规范化文本）
    var fileName: String

    var chapterCount: Int { chapters.count }

    /// 0...1 的阅读进度
    var progress: Double {
        guard length > 0 else { return 0 }
        return min(1, max(0, Double(cursor) / Double(length)))
    }
}

enum LibraryError: Error, LocalizedError {
    case emptyText
    case cannotReadFile(String)
    case writeFailed(String)

    var errorDescription: String? {
        switch self {
        case .emptyText: return "这个文件是空的，或解码后没有可用文字。"
        case .cannotReadFile(let m): return "读取文件失败：\(m)"
        case .writeFailed(let m): return "写入书库失败：\(m)"
        }
    }
}

/// 书库：一本书一份规范化 UTF-8 正文 + 一份 library.json 索引（进度、章节、时间等）。
final class LibraryStore {

    struct IndexFile: Codable {
        var currentID: UUID?
        var books: [Book]
    }

    let root: URL
    let booksDirectory: URL
    let indexURL: URL

    private(set) var books: [Book] = []
    private(set) var currentID: UUID?

    init(root: URL) {
        self.root = root
        self.booksDirectory = root.appendingPathComponent("books", isDirectory: true)
        self.indexURL = root.appendingPathComponent("library.json")
        try? FileManager.default.createDirectory(at: booksDirectory, withIntermediateDirectories: true)
    }

    func load() {
        guard let data = try? Data(contentsOf: indexURL) else {
            books = []
            currentID = nil
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let file = try? decoder.decode(IndexFile.self, from: data) else {
            // 索引损坏：不覆盖原文件，留一份备份以便排查
            let backup = indexURL.appendingPathExtension("broken-\(Int(Date().timeIntervalSince1970))")
            try? FileManager.default.copyItem(at: indexURL, to: backup)
            books = []
            currentID = nil
            return
        }
        books = file.books
        currentID = file.currentID
        if let id = currentID, book(id: id) == nil {
            currentID = books.first?.id
        }
    }

    @discardableResult
    func save() -> Bool {
        let file = IndexFile(currentID: currentID, books: books)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            let data = try encoder.encode(file)
            try data.write(to: indexURL, options: .atomic)
            return true
        } catch {
            NSLog("HiddenReader: save library failed: \(error)")
            return false
        }
    }

    // MARK: - Query

    func book(id: UUID) -> Book? {
        books.first { $0.id == id }
    }

    var currentBook: Book? {
        if let id = currentID { return book(id: id) }
        return nil
    }

    /// 最近阅读优先的排序（只用于书库列表展示，不改变底层存储顺序）
    func booksByRecent() -> [Book] {
        books.sorted { $0.lastReadAt > $1.lastReadAt }
    }

    // MARK: - Mutations

    /// 导入已经解码好的正文：写入 UTF-8 副本、解析章节、设为当前书。
    @discardableResult
    func importText(_ decoded: DecodedText, title: String) throws -> Book {
        guard !decoded.text.isEmpty else { throw LibraryError.emptyText }
        let id = UUID()
        let fileName = "\(id.uuidString).txt"
        let url = booksDirectory.appendingPathComponent(fileName)
        do {
            try decoded.text.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            throw LibraryError.writeFailed(error.localizedDescription)
        }
        let length = (decoded.text as NSString).length
        let now = Date()
        let book = Book(id: id,
                        title: title.isEmpty ? "未命名" : title,
                        encoding: decoded.encodingName,
                        length: length,
                        cursor: 0,
                        chapters: ChapterParser.parse(decoded.text),
                        addedAt: now,
                        lastReadAt: now,
                        fileName: fileName)
        books.append(book)
        currentID = id
        save()
        return book
    }

    func text(for book: Book) -> String? {
        let url = booksDirectory.appendingPathComponent(book.fileName)
        return try? String(contentsOf: url, encoding: .utf8)
    }

    func setCurrent(_ id: UUID?) {
        currentID = id
        save()
    }

    /// 用新版本的 Book 覆盖书库中的同 id 记录（进度更新用）。
    func update(_ book: Book) {
        if let i = books.firstIndex(where: { $0.id == book.id }) {
            books[i] = book
        }
    }

    func remove(id: UUID) {
        guard let i = books.firstIndex(where: { $0.id == id }) else { return }
        let fileName = books[i].fileName
        books.remove(at: i)
        try? FileManager.default.removeItem(at: booksDirectory.appendingPathComponent(fileName))
        if currentID == id {
            currentID = books.first?.id
        }
        save()
    }
}
