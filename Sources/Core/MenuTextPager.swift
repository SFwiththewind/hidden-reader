import Foundation

/// 菜单栏小字的一段切片结果。
struct MenuSegment: Equatable {
    /// 菜单栏上实际显示的文字（不含省略号占位，每一字都是原文）
    var text: String
    /// 段首在原文（UTF-16）中的起始偏移
    var startOffset: Int
    /// 下一段的起始偏移（紧跟在最后一个显示字符之后；下次切片会自动跳过前导空白）
    var nextOffset: Int
    /// 本段包含的非空白字符个数（约等于字数）
    var contentCount: Int
}

/// 菜单栏小字分页引擎：按像素宽度决定「这一段能完整显示多少字」，翻页严格推进已显示的字。
///
/// 不变式（由单测保证）：
/// 1. 所有 slice 输出的文本，其测宽值 <= 给定的 maxWidth（永不超宽、不被系统截断/隐藏）。
/// 2. 按顺序 next 拼接出来的非空白正文，与从起点向后读取原文的非空白正文**逐字相等、顺序一致**（不跳字、不重字）。
enum MenuTextPager {

    /// 是否属于可忽略的空白（换行、制表、空格、全角空格）。内部空白合并成 1 个普通空格，首尾空白跳过。
    static func isWhitespaceChar(_ u: unichar) -> Bool {
        switch u {
        case 0x09, 0x0A, 0x0D, 0x20, 0x3000:
            return true
        default:
            return false
        }
    }

    /// 跳过空白字符，返回下一个非空白字符的 UTF-16 下标（若全为空白返回 length）。
    static func skipWhitespace(_ text: NSString, from offset: Int) -> Int {
        var i = max(0, offset)
        while i < text.length && isWhitespaceChar(text.character(at: i)) {
            i += 1
        }
        return i
    }

    /// 从 `start` 开始，按像素宽 `maxWidth` 和字数上限 `maxCount` 切出一段。
    /// - Parameters:
    ///   - text: 规范化后的全文（UTF-16）
    ///   - start: 起始 UTF-16 偏移
    ///   - maxWidth: 文字可用像素宽（不含图标和内边距）
    ///   - maxCount: 最多显示多少个字符（中英文标点按 1 个计；合并后的空格也计 1 个）
    ///   - widthOf: 测宽闭包（由 UI 层传入 `NSAttributedString.size` 的结果，测试里用估算值）
    static func slice(text: NSString, start: Int, maxWidth: CGFloat, maxCount: Int, widthOf: (String) -> CGFloat) -> MenuSegment {
        let length = text.length
        var pos = skipWhitespace(text, from: min(max(0, start), length))
        let startPos = pos
        guard pos < length, maxWidth > 4, maxCount > 0 else {
            return MenuSegment(text: "", startOffset: startPos, nextOffset: pos, contentCount: 0)
        }

        var shown = ""
        var lastEnd = pos
        var contentCount = 0
        var count = 0
        var pendingSpace = false
        let budget = max(4, maxWidth)
        let limit = max(1, maxCount)

        while pos < length {
            let u = text.character(at: pos)
            if isWhitespaceChar(u) {
                if count > 0 { pendingSpace = true }
                pos += 1
                continue
            }

            // 按完整字素簇读取（避免把 emoji / 组合字符切成半个代理项）
            let charRange = text.rangeOfComposedCharacterSequence(at: pos)
            let charEnd = NSMaxRange(charRange)
            let charString = text.substring(with: charRange)

            var candidate = shown
            if pendingSpace && !shown.isEmpty {
                candidate += " "
            }
            candidate += charString

            // count == 0 时强制收入第一个字，保证任何宽度下都能向前推进、绝不空转
            let fits = count == 0 || (count < limit && widthOf(candidate) <= budget)
            if !fits {
                return MenuSegment(text: shown,
                                   startOffset: startPos,
                                   nextOffset: max(startPos + 1, lastEnd),
                                   contentCount: contentCount)
            }

            shown = candidate
            pendingSpace = false
            count += 1
            contentCount += 1
            lastEnd = charEnd
            pos = charEnd
        }

        return MenuSegment(text: shown,
                           startOffset: startPos,
                           nextOffset: max(startPos + 1, lastEnd),
                           contentCount: contentCount)
    }

    /// 估算一个汉字在当前字号下的像素宽（等宽或近似汉字宽）。
    static func estimatedCJKCharWidth(cjkWidth: CGFloat) -> CGFloat {
        return max(1, cjkWidth)
    }

    /// 根据当前屏幕菜单栏的可用情况计算文字安全像素上限。
    /// 系统对单个状态栏项的最大宽度有限制（实测 1920pt 屏上约 500pt 按钮宽为临界点，超出会被整块隐藏），
    /// 这里给出保守的安全值：按钮宽上限约 500pt（文字宽上限 ~456pt），同时在宽屏上也不会无节制拉长。
    static func systemSafeTextWidth(screenWidth: CGFloat) -> CGFloat {
        // 实测 1920pt 屏按钮总宽 ~460pt（文字宽 ~426pt）开始被系统整块隐藏，留 ~10% 安全余量
        return min(410, max(160, screenWidth * 0.22 - 10))
    }
}

/// 菜单栏小字游标：只移动菜单栏自己「实际显示」的字，和悬浮窗的翻页互不影响。
/// 历史位置栈保证「上一段」精确回到上一次看到的起点，一个字不跳、一个字不重。
struct MenuCursor {
    private(set) var offset: Int = 0
    private var history: [Int] = []

    init(offset: Int = 0) {
        self.offset = max(0, offset)
    }

    var canGoBack: Bool {
        return !history.isEmpty || offset > 0
    }

    /// 当前段的切片（给定原文与宽度参数）。若游标处已是全文末尾，返回空段。
    func current(text: NSString, maxWidth: CGFloat, maxCount: Int, widthOf: (String) -> CGFloat) -> MenuSegment {
        MenuTextPager.slice(text: text, start: offset, maxWidth: maxWidth, maxCount: maxCount, widthOf: widthOf)
    }

    /// 前进到下一段；如果当前段为空（已到末尾）则不动，返回 false。
    @discardableResult
    mutating func advance(text: NSString, maxWidth: CGFloat, maxCount: Int, widthOf: (String) -> CGFloat) -> Bool {
        let seg = current(text: text, maxWidth: maxWidth, maxCount: maxCount, widthOf: widthOf)
        guard seg.contentCount > 0, seg.nextOffset > offset else { return false }
        history.append(offset)
        if history.count > 5000 { history.removeFirst(history.count - 5000) }
        offset = seg.nextOffset
        return true
    }

    /// 回退到上一段。优先弹出历史栈；历史栈为空时，从当前 offset 往前估算一整段（保证首段回退也可用）。
    @discardableResult
    mutating func goBack(text: NSString, maxWidth: CGFloat, maxCount: Int, widthOf: (String) -> CGFloat) -> Bool {
        if let prev = history.popLast() {
            offset = prev
            return true
        }
        guard offset > 0 else { return false }
        // 从 offset 往前找：最多 maxCount 个非空白字符，且距当前 offset 不超过 maxWidth*2.5 的距离
        var i = offset
        var counted = 0
        let approxChars = max(8, Int(maxWidth / 8.0)) // 按最小半角宽保守估计能容纳多少字
        let targetCount = min(max(approxChars, maxCount), maxCount * 2)
        while i > 0 && counted < targetCount {
            i -= 1
            if !MenuTextPager.isWhitespaceChar(text.character(at: i)) { counted += 1 }
        }
        let target = MenuTextPager.skipWhitespace(text, from: i)
        if target < offset {
            offset = target
            return true
        }
        return false
    }

    mutating func reset(to newOffset: Int) {
        offset = max(0, newOffset)
        history.removeAll()
    }
}
