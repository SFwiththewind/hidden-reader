import Foundation

/// 章节。所有偏移量均为规范化后正文的 UTF-16 码元下标（与 NSString / NSRange 一致）。
struct Chapter: Codable, Equatable {
    var index: Int
    var title: String
    var start: Int
    var end: Int
}

/// 从 TXT 正文中识别章节标题；识别不到时按约 4000 字切分为「节」。
enum ChapterParser {

    private static let headingPatterns: [NSRegularExpression] = {
        let parts = [
            // 第一章 / 第12回 / 第 3 节 xxx
            "^第\\s*[0-9０-９零一二三四五六七八九十百千万两〇]{1,12}\\s*[章节回卷部集篇](?:[\\s：:.、—\\-·].*)?$",
            // 序章 / 楔子 / 番外 12
            "^(?:序章|序言|楔子|引子|前言|后记|尾声|终章|番外)(?:[之\\s]*[0-9０-９零一二三四五六七八九十]+)?(?:[\\s：:.、—\\-·].*)?$",
            // Chapter 12 / CHAPTER IV
            "^(?:Chapter|CHAPTER|chapter)\\s+[0-9０-９IVXLCivxlc]+(?:[\\s：:.\\-—].*)?$",
            // 卷一 / 卷 12 xxx（不含「第一卷」重复）
            "^卷\\s*[0-9０-９零一二三四五六七八九十百千万两〇]{1,8}(?:[\\s：:.、—\\-·].*)?$"
        ]
        return parts.compactMap { try? NSRegularExpression(pattern: $0) }
    }()

    static func parse(_ text: String) -> [Chapter] {
        let ns = text as NSString
        guard ns.length > 0 else { return [] }
        let full = NSRange(location: 0, length: ns.length)
        var headings: [(location: Int, title: String)] = []

        ns.enumerateSubstrings(in: full, options: [.byLines, .substringNotRequired]) { _, substringRange, _, _ in
            let line = ns.substring(with: substringRange).trimmingCharacters(in: .whitespacesAndNewlines)
            guard line.count >= 2, line.count <= 48 else { return }
            guard !line.hasSuffix("。"), !line.hasSuffix("，"), !line.hasSuffix("；") else { return }
            let lineRange = NSRange(location: 0, length: (line as NSString).length)
            for re in headingPatterns where re.firstMatch(in: line, options: [], range: lineRange) != nil {
                headings.append((substringRange.location, line))
                break
            }
        }

        if headings.isEmpty {
            return fallbackChapters(text)
        }

        var chapters: [Chapter] = []
        // 第一章之前若有序言/简介等正文，补一个「前言」章节，保证正文从 0 开始可达
        if let first = headings.first, first.location > 1 {
            let pre = ns.substring(with: NSRange(location: 0, length: first.location))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !pre.isEmpty {
                chapters.append(Chapter(index: 0, title: "前言", start: 0, end: first.location))
            }
        }
        for (i, h) in headings.enumerated() {
            let end = i + 1 < headings.count ? headings[i + 1].location : ns.length
            let title = h.title.count > 60 ? String(h.title.prefix(60)) : h.title
            chapters.append(Chapter(index: chapters.count, title: title, start: h.location, end: max(end, h.location + 1)))
        }
        return chapters
    }

    /// 无章节标题：按约 4000 字在换行处切分为「第 N 节」。
    static func fallbackChapters(_ text: String) -> [Chapter] {
        let ns = text as NSString
        let length = ns.length
        guard length > 0 else { return [] }
        let budget = 4000
        var starts: [Int] = [0]
        var pos = 0
        while pos + budget < length {
            let searchFrom = pos + budget
            let searchTo = min(length, searchFrom + 1200)
            let r = ns.range(of: "\n", options: [], range: NSRange(location: searchFrom, length: max(0, searchTo - searchFrom)))
            var cut = r.location != NSNotFound ? r.location + 1 : searchTo
            if cut <= pos { cut = min(length, pos + budget) }
            if cut >= length { break }
            starts.append(cut)
            pos = cut
        }
        var chapters: [Chapter] = []
        for (i, start) in starts.enumerated() {
            let end = i + 1 < starts.count ? starts[i + 1] : length
            let title = starts.count == 1 ? "全文" : String(format: "第 %d 节", i + 1)
            chapters.append(Chapter(index: i, title: title, start: start, end: end))
        }
        return chapters
    }
}
