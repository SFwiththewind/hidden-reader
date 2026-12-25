import Foundation

enum DisguiseMode: String, Codable, CaseIterable {
    case plain, code, log, doc

    var title: String {
        switch self {
        case .plain: return "纯净便签"
        case .code: return "代码注释"
        case .log: return "终端日志"
        case .doc: return "工作文档"
        }
    }

    var subtitle: String {
        switch self {
        case .plain: return "就正常看小说，只用你的配色和透明度"
        case .code: return "伪装成深色 IDE 里的 Swift 代码与注释"
        case .log: return "伪装成终端里滚动的服务日志"
        case .doc: return "伪装成一份工作笔记 / 周报草稿"
        }
    }
}

enum TokenRole: String, Equatable {
    case plain, dim, gutter, comment, keyword, stringLiteral, number, typeName, functionName
    case timestamp, info, warn, error, module, accent
}

struct StyledRun: Equatable {
    var text: String
    var role: TokenRole

    init(_ text: String, _ role: TokenRole = .plain) {
        self.text = text
        self.role = role
    }
}

struct StyledLine: Equatable {
    var runs: [StyledRun]

    var text: String { runs.map { $0.text }.joined() }
}

struct DisguisedPage: Equatable {
    var headerLeft: String? = nil
    var headerRight: String? = nil
    var lines: [StyledLine] = []
}

// MARK: - 宽度与折行

enum TextWrap {
    /// 东亚全角字符按 2 列算，ASCII 按 1 列。
    static func charWidth(_ ch: Character) -> Int {
        guard let u = ch.unicodeScalars.first else { return 1 }
        let v = u.value
        switch v {
        case 0x1100...0x115F, 0x2E80...0x303E, 0x3041...0xA4CF, 0xAC00...0xD7A3,
             0xF900...0xFAFF, 0xFE30...0xFE4F, 0xFF00...0xFF60, 0xFFE0...0xFFE6,
             0x1F300...0x1FAFF, 0x20000...0x3FFFD:
            return 2
        default:
            return 1
        }
    }

    static func width(_ s: String) -> Int {
        s.reduce(0) { $0 + charWidth($1) }
    }

    /// 按显示列宽折行，不丢失任何非空字符。空行会被丢弃（伪装模式里不需要空行）。
    static func wrap(_ text: String, columns: Int) -> [String] {
        let cols = max(8, columns)
        var result: [String] = []
        for para in text.components(separatedBy: "\n") {
            let trimmed = para.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            var cur = ""
            var w = 0
            for ch in trimmed {
                let cw = charWidth(ch)
                if w + cw > cols && !cur.isEmpty {
                    result.append(cur)
                    cur = ""
                    w = 0
                }
                cur.append(ch)
                w += cw
            }
            if !cur.isEmpty { result.append(cur) }
        }
        return result
    }

    /// 把一行文字截断到 maxWidth 列以内（用于伪装的日志消息，加 … 截尾）。
    static func truncate(_ s: String, maxWidth: Int) -> String {
        if width(s) <= maxWidth { return s }
        var out = ""
        var w = 0
        for ch in s {
            let cw = charWidth(ch)
            if w + cw > maxWidth - 2 { break }
            out.append(ch)
            w += cw
        }
        return out + "…"
    }
}

// MARK: - 伪装内容生成（纯 String，不依赖 AppKit，可单测）

enum DisguiseRenderer {

    // MARK: 入口

    static func render(plainText: String, mode: DisguiseMode, pageIndex: Int, columns: Int, now: Date = Date()) -> DisguisedPage {
        let text = plainText.trimmingCharacters(in: .whitespacesAndNewlines)
        switch mode {
        case .plain:
            return plainPage(text)
        case .code:
            return codePage(text: text, pageIndex: pageIndex, columns: max(30, columns), now: now)
        case .log:
            return logPage(text: text, pageIndex: pageIndex, columns: max(30, columns), now: now)
        case .doc:
            return docPage(text: text, pageIndex: pageIndex, columns: max(30, columns), now: now)
        }
    }

    static func plainPage(_ text: String) -> DisguisedPage {
        var lines: [StyledLine] = []
        for line in text.components(separatedBy: "\n") {
            lines.append(StyledLine(runs: [StyledRun(line, .plain)]))
        }
        return DisguisedPage(headerLeft: nil, headerRight: nil, lines: lines)
    }

    // MARK: 代码模式

    static let swiftKeywords: Set<String> = [
        "func", "let", "var", "guard", "else", "return", "if", "for", "in", "where",
        "try", "await", "async", "throws", "private", "public", "static", "override",
        "self", "true", "false", "nil", "struct", "class", "enum", "import", "switch",
        "case", "break", "continue", "default", "while", "extension", "final", "init", "some", "any"
    ]

    static func codePage(text: String, pageIndex: Int, columns: Int, now: Date) -> DisguisedPage {
        let files = ["SessionManager.swift", "SyncCoordinator.swift", "WorkspaceIndex.swift", "DataPipeline.swift", "NoteRepository.swift"]
        let funcs = ["syncWorkspaceState", "flushPendingEvents", "reloadIndex", "decodeSnapshot", "refreshCache"]
        let lines: [String] = [
            "    guard let session = decoder.decode(payload) else { return false }",
            "    logger.debug(\"queue drained: \\(queue.count) items\")",
            "    for record in records where record.isValid {",
            "    return await repository.commit(state)",
            "    let elapsed = clock.now() - startedAt",
            "    if index < records.count { return records[index] }",
            "    try await Task.sleep(nanoseconds: 120_000_000)",
            "    NotificationCenter.default.post(name: .syncDidFinish, object: nil)",
            "    guard state.isReady else { throw SyncError.notReady }"
        ].filter { TextWrap.width($0) <= columns }

        var result: [StyledLine] = []
        let base = 120 + (pageIndex * 23) % 760
        var number = base

        func numbered(_ source: String) -> StyledLine {
            let gutter = String(format: "%4d  ", number)
            number += 1
            var runs: [StyledRun] = [StyledRun(gutter, .gutter)]
            runs.append(contentsOf: highlightCode(source))
            return StyledLine(runs: runs)
        }

        result.append(numbered("private func \(funcs[pageIndex % funcs.count])(_ data: Data) async throws -> Bool {"))
        result.append(numbered("    let state = try await store.loadSnapshot()"))

        let wrapped = TextWrap.wrap(text, columns: max(16, columns - 7))
        for (i, line) in wrapped.enumerated() {
            result.append(numbered("    // \(line)"))
            if i % 2 == 0 && !lines.isEmpty {
                result.append(numbered(lines[(pageIndex + i) % lines.count]))
            }
        }
        result.append(numbered("}"))

        return DisguisedPage(headerLeft: files[pageIndex % files.count],
                             headerRight: "main  ·  Ln \(base), Col 8",
                             lines: result)
    }

    /// 极简 Swift 语法着色：注释、字符串、数字、关键字、类型、函数名。
    static func highlightCode(_ source: String) -> [StyledRun] {
        let chars = Array(source)
        var runs: [StyledRun] = []
        var buffer = ""
        var i = 0
        func flush() {
            if !buffer.isEmpty {
                runs.append(StyledRun(buffer, .plain))
                buffer = ""
            }
        }
        while i < chars.count {
            let ch = chars[i]
            // 行注释
            if ch == "/" && i + 1 < chars.count && chars[i + 1] == "/" {
                flush()
                runs.append(StyledRun(String(chars[i...]), .comment))
                i = chars.count
                continue
            }
            // 字符串
            if ch == "\"" {
                flush()
                var s = "\""
                i += 1
                while i < chars.count {
                    s.append(chars[i])
                    if chars[i] == "\\" && i + 1 < chars.count {
                        i += 1
                        s.append(chars[i])
                    } else if chars[i] == "\"" {
                        i += 1
                        break
                    }
                    i += 1
                }
                runs.append(StyledRun(s, .stringLiteral))
                continue
            }
            // 数字
            if ch.isNumber {
                flush()
                var s = ""
                while i < chars.count && (chars[i].isNumber || chars[i] == "_") {
                    s.append(chars[i])
                    i += 1
                }
                runs.append(StyledRun(s, .number))
                continue
            }
            // 标识符
            if ch.isLetter || ch == "_" {
                flush()
                var s = ""
                while i < chars.count && (chars[i].isLetter || chars[i].isNumber || chars[i] == "_") {
                    s.append(chars[i])
                    i += 1
                }
                var j = i
                while j < chars.count && chars[j] == " " { j += 1 }
                let next: Character? = j < chars.count ? chars[j] : nil
                let role: TokenRole
                if swiftKeywords.contains(s) {
                    role = .keyword
                } else if let first = s.first, first.isUppercase {
                    role = .typeName
                } else if next == "(" {
                    role = .functionName
                } else {
                    role = .plain
                }
                runs.append(StyledRun(s, role))
                continue
            }
            buffer.append(ch)
            i += 1
        }
        flush()
        return runs.isEmpty ? [StyledRun(" ", .plain)] : runs
    }

    // MARK: 终端日志模式

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    static func logPage(text: String, pageIndex: Int, columns: Int, now: Date) -> DisguisedPage {
        var lines: [StyledLine] = []
        let baseTime = now.addingTimeInterval(-TimeInterval((pageIndex % 40) * 7 + 13))
        var tick = 0

        func time() -> String {
            timeFormatter.string(from: baseTime.addingTimeInterval(TimeInterval(tick)))
        }

        let headerMessage = "sync started · batch #\(pageIndex + 1)"
        lines.append(logLine(time: time(), level: "INFO", module: "workspace.sync", message: headerMessage, columns: columns))

        let wrapped = TextWrap.wrap(text, columns: max(16, columns - 2))
        for line in wrapped {
            lines.append(StyledLine(runs: [StyledRun("  ", .dim), StyledRun(line, .plain)]))
            tick += 1
        }

        let fillers: [(String, String, String)] = [
            ("DEBUG", "session.store", "pool stats: active=3 idle=1 reused=42"),
            ("DEBUG", "net.client", "heartbeat ok rtt=18ms seq=4821"),
            ("INFO", "scheduler.core", "queue drained: 24 tasks in 63ms"),
            ("DEBUG", "cache.manifest", "warm-up complete entries=2048"),
            ("INFO", "build.pipeline", "incremental build finished in 3.4s"),
            ("INFO", "workspace.index", "reindex complete files=2048 took=124ms"),
            ("DEBUG", "watch.fs", "3 files changed, debounce 120ms"),
            ("DEBUG", "token.bucket", "refill rate=10/s tokens=72")
        ]
        let pick = fillers[(pageIndex + tick) % fillers.count]
        lines.append(logLine(time: time(), level: pick.0, module: pick.1, message: pick.2, columns: columns))

        return DisguisedPage(headerLeft: "zsh — npm run dev", headerRight: "node · pid 4821", lines: lines)
    }

    static func logLine(time: String, level: String, module: String, message: String, columns: Int) -> StyledLine {
        let upper = level.uppercased()
        let paddedLevel = upper.count >= 5 ? upper : upper + String(repeating: " ", count: 5 - upper.count)
        let paddedModule = module.padding(toLength: 18, withPad: " ", startingAt: 0)
        let prefixWidth = 11 + 5 + 2 + 18 + 1
        let msg = TextWrap.truncate(message, maxWidth: max(8, columns - prefixWidth))

        let levelRole: TokenRole
        switch upper {
        case "INFO": levelRole = .info
        case "WARN": levelRole = .warn
        case "ERROR", "FATAL": levelRole = .error
        default: levelRole = .accent
        }
        return StyledLine(runs: [
            StyledRun("[\(time)] ", .timestamp),
            StyledRun(paddedLevel, levelRole),
            StyledRun("  ", .dim),
            StyledRun(paddedModule, .module),
            StyledRun(" ", .dim),
            StyledRun(msg, .plain)
        ])
    }

    // MARK: 工作文档模式

    static func docPage(text: String, pageIndex: Int, columns: Int, now: Date) -> DisguisedPage {
        var lines: [StyledLine] = []
        lines.append(StyledLine(runs: [StyledRun("## 本周进展 · 12/25", .keyword)]))
        let wrapped = TextWrap.wrap(text, columns: max(16, columns - 2))
        for (i, line) in wrapped.enumerated() {
            lines.append(StyledLine(runs: [StyledRun("- ", .accent), StyledRun(line, .plain)]))
            if i == 1 {
                lines.append(StyledLine(runs: [StyledRun("  - [ ] 跟进评审意见，周五前同步结论", .dim)]))
            }
        }
        lines.append(StyledLine(runs: [StyledRun("> 备注：以上内容请结合最新版本更新。", .comment)]))
        return DisguisedPage(headerLeft: "工作笔记.md", headerRight: "已自动保存", lines: lines)
    }

    // MARK: 老板屏（按下老板键后展示的假工作界面）

    private struct SeededRNG {
        var state: UInt64
        init(seed: Int) {
            state = UInt64(truncatingIfNeeded: seed) &* 6364136223846793005 &+ 1442695040888963407
        }
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state >> 33
        }
        mutating func int(_ below: Int) -> Int { Int(next() % UInt64(max(1, below))) }
    }

    static let bossPool: [(String, String, String)] = [
        ("INFO", "build.core", "Compiling WorkspaceIndex.swift"),
        ("INFO", "build.core", "Compiling SessionStore.swift"),
        ("INFO", "build.core", "Compiling LocalCache.swift"),
        ("INFO", "build.core", "Linking Core"),
        ("INFO", "build.core", "Build succeeded in 7.82s"),
        ("DEBUG", "build.watch", "Watching for file changes..."),
        ("DEBUG", "sync.engine", "snapshot revision=4821 objects=1204"),
        ("DEBUG", "net.client", "heartbeat ok rtt=18ms seq=4821"),
        ("INFO", "scheduler.core", "queue drained: 24 tasks in 63ms"),
        ("INFO", "build.pipeline", "incremental build finished in 3.4s"),
        ("DEBUG", "cache.manifest", "warm-up complete entries=2048"),
        ("DEBUG", "session.store", "pool stats: active=3 idle=1 reused=42"),
        ("INFO", "workspace.index", "reindex complete files=2048 took=124ms"),
        ("DEBUG", "watch.fs", "3 files changed, debounce 120ms"),
        ("INFO", "worker.pool", "spawned worker#4 (heap=64MB)"),
        ("DEBUG", "db.query", "SELECT * FROM tasks WHERE status='active'"),
        ("INFO", "http.server", "GET /api/health 200 3ms"),
        ("DEBUG", "token.bucket", "refill rate=10/s tokens=72"),
        ("INFO", "test.runner", "Test Case 'SyncTests.testSnapshot' passed"),
        ("INFO", "test.runner", "Executed 34 tests, with 0 failures"),
        ("DEBUG", "git.status", "On branch main, up to date with origin/main"),
        ("DEBUG", "lint.check", "24 files checked, 0 errors, 0 warnings")
    ]

    static func bossScreen(seed: Int, columns: Int, now: Date) -> DisguisedPage {
        var rng = SeededRNG(seed: seed)
        var lines: [StyledLine] = []

        lines.append(StyledLine(runs: [
            StyledRun("$ ", .dim),
            StyledRun("npm run build --watch", .plain),
            StyledRun("   # pid 4821", .dim)
        ]))

        let time0 = now
        var tick = 0
        for i in 0..<14 {
            let pick = bossPool[(seed + i * 3 + rng.int(3)) % bossPool.count]
            let ts = timeFormatter.string(from: time0.addingTimeInterval(TimeInterval(tick)))
            lines.append(logLine(time: ts, level: pick.0, module: pick.1, message: pick.2, columns: columns))
            tick += 1 + rng.int(2)
        }
        lines.append(StyledLine(runs: [
            StyledRun("$ ", .dim),
            StyledRun("_", .accent)
        ]))
        return DisguisedPage(headerLeft: "build — npm run build --watch",
                             headerRight: "tail -f · \(timeFormatter.string(from: now))",
                             lines: lines)
    }
}
