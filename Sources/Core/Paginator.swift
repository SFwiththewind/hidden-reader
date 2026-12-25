import Foundation

/// 把整本书切成页。分页边界是游标位置的确定性函数：
/// 每一页从上一页结束后的第一个非空白字符开始，在「预算字数」处向左寻找句末标点/换行作为自然断点。
/// 这样按页前后翻不会丢字或重复，且字号、窗口宽度改变后仍能按字符游标恢复位置。
struct BookLayout {
    let length: Int
    let budget: Int
    let pages: [NSRange]

    init(text: NSString, budget: Int) {
        let length = text.length
        self.length = length
        self.budget = max(24, budget)
        var result: [NSRange] = []
        if length > 0 {
            var pos = 0
            let budget = self.budget
            while pos < length {
                var end = min(length, pos + budget)
                if end < length {
                    // 只在后半段找断点，避免把页面切得过短
                    let lower = max(pos + 1, pos + budget / 2)
                    var i = end - 1
                    var cut = -1
                    while i >= lower {
                        if BookLayout.isSentenceBoundary(text.character(at: i)) {
                            cut = i + 1
                            break
                        }
                        i -= 1
                    }
                    if cut > pos { end = cut }
                    // 把紧跟在句号后的右引号/右括号带上
                    while end < length && BookLayout.isClosingMark(text.character(at: end)) {
                        end += 1
                    }
                }
                if end <= pos { end = min(length, pos + budget) }
                result.append(NSRange(location: pos, length: end - pos))

                var next = end
                while next < length && BookLayout.isSkippable(text.character(at: next)) {
                    next += 1
                }
                if next <= pos { next = end }
                if next >= length { break }
                pos = next
            }
        }
        self.pages = result
    }

    var pageCount: Int { pages.count }

    func pageRange(_ index: Int) -> NSRange {
        guard !pages.isEmpty else { return NSRange(location: 0, length: 0) }
        let i = max(0, min(index, pages.count - 1))
        return pages[i]
    }

    /// 游标所在页（满足 page.location <= cursor 的最后一页）。
    func pageIndex(containing cursor: Int) -> Int {
        guard !pages.isEmpty else { return 0 }
        var lo = 0
        var hi = pages.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if pages[mid].location <= cursor {
                lo = mid
            } else {
                hi = mid - 1
            }
        }
        return lo
    }

    /// 某页起始游标所在的页（用于跳到章节开头）。
    func pageIndex(startingAt offset: Int) -> Int {
        return pageIndex(containing: offset)
    }

    private static func isSentenceBoundary(_ c: unichar) -> Bool {
        switch c {
        case 0x0A, // \n
             0x3002, // 。
             0xFF01, // ！
             0xFF1F, // ？
             0x2026, // …
             0xFF1B, // ；
             0x002E, // .
             0x0021, // !
             0x003F, // ?
             0x003B: // ;
            return true
        default:
            return false
        }
    }

    private static func isClosingMark(_ c: unichar) -> Bool {
        switch c {
        case 0x201D, // ”
             0x2019, // ’
             0x300D, // 」
             0x300F, // 』
             0x3009, // 〉
             0x300B, // 》
             0xFF09, // ）
             0x0029, // )
             0x005D, // ]
             0x007D: // }
            return true
        default:
            return false
        }
    }

    private static func isSkippable(_ c: unichar) -> Bool {
        switch c {
        case 0x0A, 0x20, 0x09, 0x3000:
            return true
        default:
            return false
        }
    }
}
