import Foundation

private func gb18030() -> String.Encoding {
    let cf = CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
    return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cf))
}

private func big5() -> String.Encoding {
    let cf = CFStringEncoding(CFStringEncodings.big5.rawValue)
    return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cf))
}

func testTextCodec() {
    suite("TextCodec 编码识别")

    let sample = "第一回 山间小路\n　　春风吹过，柳枝轻摇。\r\n\r\n\r\n他说：“走吧。”\n"

    // UTF-8
    let utf8 = sample.data(using: .utf8)!
    let d1 = TextCodec.decode(utf8)
    check(d1 != nil, "UTF-8 应能解码")
    expectEqual(d1?.encodingName, "UTF-8", "UTF-8 编码名")
    check(d1?.text.contains("\r") == false, "CRLF 应被规范化")
    check(d1?.text.contains("\n\n\n") == false, "多余空行应被压缩")
    check(d1?.text.hasSuffix("\n") == true, "结尾保证换行")

    // UTF-8 BOM
    var bom = Data([0xEF, 0xBB, 0xBF])
    bom.append(sample.data(using: .utf8)!)
    let d2 = TextCodec.decode(bom)
    check(d2?.encodingName == "UTF-8", "UTF-8 BOM")
    check(d2?.text.contains("\u{FEFF}") == false, "BOM 应被去掉")

    // GB18030 / GBK
    let gbData = sample.data(using: gb18030())!
    let d3 = TextCodec.decode(gbData)
    check(d3 != nil, "GB18030 应能解码")
    check(d3?.encodingName.contains("GB") == true, "GB 编码名: \(d3?.encodingName ?? "nil")")
    check(d3?.text.contains("春风吹过") == true, "GB 解码内容正确")

    // UTF-16 LE BOM
    var le = Data([0xFF, 0xFE])
    le.append(sample.data(using: .utf16LittleEndian)!)
    let d4 = TextCodec.decode(le)
    expectEqual(d4?.encodingName, "UTF-16 LE")
    check(d4?.text.contains("春风吹过") == true, "UTF-16LE 内容")

    // UTF-16 BE BOM
    var be = Data([0xFE, 0xFF])
    be.append(sample.data(using: .utf16BigEndian)!)
    let d5 = TextCodec.decode(be)
    expectEqual(d5?.encodingName, "UTF-16 BE")

    // 无 BOM 的 UTF-16 LE（ASCII 为主可被零字节特征识别）
    let ascii = "Hello reader, this is a plain UTF-16 file.\n"
    let leNoBom = ascii.data(using: .utf16LittleEndian)!
    let d6 = TextCodec.decode(leNoBom)
    expectEqual(d6?.encodingName, "UTF-16 LE", "无 BOM UTF-16LE 猜测")
    check(d6?.text.trimmingCharacters(in: .whitespacesAndNewlines) == ascii.trimmingCharacters(in: .whitespacesAndNewlines), "无 BOM UTF-16LE 内容")

    // Big5
    let traditional = "第一章 風起雲湧\n這是一個繁體中文測試。\n"
    if let bd = traditional.data(using: big5()) {
        let d7 = TextCodec.decode(bd)
        check(d7 != nil, "Big5 应能解码")
        check(d7?.text.contains("風起雲湧") == true, "Big5 内容: \(d7?.text ?? "")")
    }

    // 空数据
    check(TextCodec.decode(Data()) == nil, "空数据返回 nil")

    // normalize
    let n = TextCodec.normalize("\u{FEFF}  abc\r\ndef  \n\n\n\nghi\u{0000}j  ")
    check(n == "abc\ndef  \n\nghij\n", "normalize 结果: \(n.debugDescription)")
}

func testChapterParser() {
    suite("ChapterParser 章节识别")

    let text = """
    这是前言部分，介绍一下这本书。

    第一章 初入江湖
    第一段内容。
    第二段内容。

    第二章 风起云涌
    又一段内容。

    第三章 大结局
    最后的内容。

    """
    let ns = text as NSString
    let chapters = ChapterParser.parse(text)
    expectEqual(chapters.count, 4, "应识别出前言 + 3 章")
    expectEqual(chapters.first?.title, "前言")
    check(chapters[1].title == "第一章 初入江湖", "章节标题: \(chapters[1].title)")
    expectEqual(chapters[2].title, "第二章 风起云涌")
    expectEqual(chapters[3].title, "第三章 大结局")
    check(chapters[1].start > 0 && chapters[1].start < ns.length, "章节起点合理")
    expectEqual(chapters[1].start, (text as NSString).range(of: "第一章").location)
    for i in 0..<chapters.count - 1 {
        expectEqual(chapters[i].end, chapters[i + 1].start, "章节首尾相接 \(i)")
    }
    expectEqual(chapters.last?.end, ns.length, "最后一章到正文末尾")
    check(chapters.allSatisfy { $0.end > $0.start }, "章节非空")
    expectEqual(chapters.map { $0.index }, Array(0..<chapters.count), "index 连续")

    // 其他格式
    let misc = "楔子\n内容。\n\nChapter 1: Start\nfoo\n\n第 12 回 再见\nbar\n\n番外一\nbaz\n"
    let c2 = ChapterParser.parse(misc)
    check(c2.count >= 3, "多种章节标题: \(c2.map { $0.title })")

    // 正文里的「第一章」不单独成行，不应误判
    let inline = "他在第一章里说过这句话，然后继续向前走。\n下一段。\n"
    let c3 = ChapterParser.parse(inline)
    check(c3.count == 1, "不误判行内文字为章节: \(c3.map { $0.title })")

    // 无章节 → fallback 分节
    let body = (0..<600).map { "这是第\($0)段普通正文，没有任何章节标题。" }.joined(separator: "\n") + "\n"
    let c4 = ChapterParser.parse(body)
    check(c4.count > 1, "无标题时 fallback 分节: \(c4.count)")
    check(c4.first?.start == 0, "fallback 从 0 开始")
    expectEqual(c4.last?.end, (body as NSString).length, "fallback 覆盖到末尾")
    check(c4.allSatisfy { $0.title.hasPrefix("第 ") }, "fallback 标题")

    // 空文本
    check(ChapterParser.parse("").isEmpty, "空文本返回空章节")
}

func testPaginator() {
    suite("BookLayout 分页")

    // 构造一段 2000 字、有标点的中文正文
    var body = ""
    for i in 0..<200 {
        body += "第\(i)句：春风又绿江南岸，明月何时照我还。这一句话很长，用来测试分页的边界是否合理。"
    }
    body += "\n"
    let ns = body as NSString
    let layout = BookLayout(text: ns, budget: 120)

    check(layout.pageCount > 10, "页数 > 10，实际 \(layout.pageCount)")
    check(layout.pageCount == layout.pages.count, "pageCount 一致")

    // 覆盖检查：去掉空白后拼接所有页面 == 原文去空白
    let joined = layout.pages.map { ns.substring(with: $0) }.joined()
    let strip: (String) -> String = { $0.filter { !$0.isWhitespace } }
    expectEqual(strip(joined), strip(body), "分页后不丢字不重复")

    // 每页长度不超过预算（断点只会让页更短）
    for (i, p) in layout.pages.enumerated() {
        check(p.length > 0 && p.length <= 120, "第 \(i) 页长度 \(p.length) 应 ≤ 120")
    }

    // 每页起点所在页 = 它自己
    for (i, p) in layout.pages.enumerated() {
        expectEqual(layout.pageIndex(containing: p.location), i, "pageIndex(containing: page.start)")
        expectEqual(layout.pageIndex(containing: p.location + p.length - 1), i, "pageIndex(containing: page.end-1)")
    }
    expectEqual(layout.pageIndex(containing: 0), 0)
    expectEqual(layout.pageIndex(containing: ns.length + 999), layout.pageCount - 1, "越界钳制到最后一页")

    // 翻页游标：next = page.end；下一页面从 next 之后开始
    for i in 0..<layout.pageCount - 1 {
        let cur = layout.pages[i]
        let next = layout.pages[i + 1]
        check(next.location >= cur.location + cur.length, "下一页在上一页之后")
    }

    // 无标点纯文字 → 硬切，仍不丢字
    let hard = String(repeating: "啊", count: 1000)
    let l2 = BookLayout(text: hard as NSString, budget: 100)
    expectEqual(l2.pageCount, 10)
    expectEqual(l2.pages.map { $0.length }.reduce(0, +), 1000)
    expectEqual(l2.pageIndex(containing: 250), 2)

    // 预算改变后，从游标恢复所在页
    let l3 = BookLayout(text: ns, budget: 300)
    check(l3.pageCount < layout.pageCount, "预算越大页数越少")
    let cursor = layout.pages[5].location
    let idx = l3.pageIndex(containing: cursor)
    check(idx >= 0 && idx < l3.pageCount, "重排后页号合法")

    // 空文本
    let empty = BookLayout(text: "" as NSString, budget: 100)
    expectEqual(empty.pageCount, 0)

    // 页的文本尾部是句末或换行（有标点时）
    let page = ns.substring(with: layout.pages[1]).trimmingCharacters(in: .whitespacesAndNewlines)
    let last = page.last
    check(last == "。" || last == "！" || last == "？" || last == "”" || last == "\n" || page.count < 120, "自然断点，末字: \(last.map(String.init) ?? "nil")")
}

func testLibraryStore() {
    suite("LibraryStore 书库")

    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("hiddenreader-test-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tmp) }

    let store = LibraryStore(root: tmp)
    store.load()
    expectEqual(store.books.count, 0)

    let text = "第一章 开始\n这里是内容。\n\n第二章 继续\n更多内容。\n"
    let decoded = DecodedText(text: text, encodingName: "UTF-8")
    let book = try! store.importText(decoded, title: "测试书")
    expectEqual(store.books.count, 1)
    expectEqual(store.currentID, book.id)
    check(FileManager.default.fileExists(atPath: store.booksDirectory.appendingPathComponent(book.fileName).path), "正文文件已写入")
    expectEqual(store.text(for: book), text)
    expectEqual(book.chapters.count, 2)
    expectEqual(book.length, (text as NSString).length)

    // 进度更新并持久化
    var b2 = book
    b2.cursor = 15
    store.update(b2)
    store.save()

    let store2 = LibraryStore(root: tmp)
    store2.load()
    expectEqual(store2.books.count, 1)
    expectEqual(store2.currentBook?.cursor, 15)
    expectEqual(store2.currentBook?.title, "测试书")
    expectEqual(store2.currentBook?.chapters.count, 2)

    // 删除
    store2.remove(id: book.id)
    expectEqual(store2.books.count, 0)
    check(!FileManager.default.fileExists(atPath: store.booksDirectory.appendingPathComponent(book.fileName).path), "删除时正文文件一起删掉")
    check(store2.currentID == nil)

    // 损坏索引不应崩溃
    try? Data("not json".utf8).write(to: tmp.appendingPathComponent("library.json"))
    let store3 = LibraryStore(root: tmp)
    store3.load()
    expectEqual(store3.books.count, 0)
}

func testDisguise() {
    suite("Disguise 伪装渲染")

    let text = "夜色渐深，窗外的雨点敲在玻璃上。陈默合上电脑，决定去楼下买一杯咖啡。\n"
    let columns = 72

    // plain
    let p = DisguiseRenderer.render(plainText: text, mode: .plain, pageIndex: 0, columns: columns)
    check(p.headerLeft == nil)
    check(p.lines.map { $0.text }.joined().contains("夜色渐深"), "plain 含原文")

    // code：原文完整出现，且有伪代码装饰
    let c = DisguiseRenderer.render(plainText: text, mode: .code, pageIndex: 0, columns: columns)
    let cText = c.lines.map { $0.text }.joined(separator: "\n")
    check(cText.contains("夜色渐深"), "code 含原文")
    check(cText.contains("func "), "code 有 func 装饰")
    check(c.headerLeft?.hasSuffix(".swift") == true, "code 有文件名")
    // 去掉行号和伪装装饰后，原文被完整保留在注释内容里（去掉空白比较）
    let commentContent = c.lines.compactMap { line -> String? in
        var runs = line.runs
        if runs.first?.role == .gutter { runs.removeFirst() }
        let s = runs.map { $0.text }.joined()
        if let r = s.range(of: "// ") { return String(s[r.upperBound...]) }
        return nil
    }.joined()
    let strip: (String) -> String = { $0.filter { !$0.isWhitespace } }
    check(strip(commentContent).contains(strip(text)), "code 原文完整")
    // 行号
    check(c.lines.first?.runs.first?.role == .gutter, "第一行有行号")

    // log
    let l = DisguiseRenderer.render(plainText: text, mode: .log, pageIndex: 2, columns: columns)
    let lText = l.lines.map { $0.text }.joined(separator: "\n")
    check(lText.contains("夜色渐深"), "log 含原文")
    check(lText.contains("INFO"), "log 有 INFO")
    check(lText.contains("workspace.sync"), "log 有模块名")
    check(l.headerLeft?.contains("zsh") == true, "log 有终端标题")
    // 每行长度不超过 columns（含缩进）
    for line in l.lines {
        check(TextWrap.width(line.text) <= columns + 1, "log 行宽 \(TextWrap.width(line.text)) ≤ \(columns): \(line.text)")
    }

    // doc
    let d = DisguiseRenderer.render(plainText: text, mode: .doc, pageIndex: 0, columns: columns)
    let dText = d.lines.map { $0.text }.joined(separator: "\n")
    check(dText.contains("夜色渐深"), "doc 含原文")
    check(dText.contains("- "), "doc 有列表")
    check(d.headerLeft?.contains("工作笔记") == true, "doc 有标题")

    // boss screen 不应包含小说原文
    let boss = DisguiseRenderer.bossScreen(seed: 42, columns: columns, now: Date())
    let bossText = boss.lines.map { $0.text }.joined(separator: "\n")
    check(!bossText.contains("夜色渐深"), "老板屏不含小说")
    check(bossText.contains("build") || bossText.contains("Compiling"), "老板屏像构建日志")
    check(boss.lines.count >= 10, "老板屏内容足够撑满")
    for line in boss.lines {
        check(TextWrap.width(line.text) <= columns + 1, "boss 行宽 \(TextWrap.width(line.text)) ≤ \(columns): \(line.text)")
    }
    // 同一 seed 确定性
    let boss2 = DisguiseRenderer.bossScreen(seed: 42, columns: columns, now: Date())
    expectEqual(bossText, boss2.lines.map { $0.text }.joined(separator: "\n"), "boss 同 seed 确定性")

    // 高亮
    let runs = DisguiseRenderer.highlightCode("    let x = 42 // note")
    check(runs.contains { $0.text == "let" && $0.role == .keyword }, "关键字高亮")
    check(runs.contains { $0.text == "42" && $0.role == .number }, "数字高亮")
    check(runs.contains { $0.text.contains("// note") && $0.role == .comment }, "注释高亮")

    // 折行不丢字
    let wrapped = TextWrap.wrap(text, columns: 20)
    check(wrapped.count > 1, "应折成多行")
    expectEqual(strip(wrapped.joined()), strip(text), "折行不丢字")
    check(TextWrap.width("中文") == 4 && TextWrap.width("abc") == 3, "宽度计算")
}

func testKeyCombo() {
    suite("KeyCombo 快捷键描述")
    expectEqual(KeyCombo(keyCode: 46, modifiers: KeyCombo.cmd | KeyCombo.option).display, "⌥⌘M")
    expectEqual(KeyCombo(keyCode: 47, modifiers: KeyCombo.cmd | KeyCombo.option).display, "⌥⌘.")
    expectEqual(KeyCombo(keyCode: 43, modifiers: KeyCombo.cmd | KeyCombo.option).display, "⌥⌘,")
    expectEqual(KeyCombo(keyCode: 123, modifiers: KeyCombo.control | KeyCombo.shift).display, "⌃⇧←")
    expectEqual(HotkeyAction.allCases.count, 5)
    // Codable roundtrip
    let combo = HotkeyAction.boss.defaultCombo
    let data = try! JSONEncoder().encode(combo)
    let back = try! JSONDecoder().decode(KeyCombo.self, from: data)
    expectEqual(back, combo)
}

func testSettings() {
    suite("AppSettings 默认值")
    let suiteName = "com.moyu.hiddenreader.test.\(UUID().uuidString)"
    let s = AppSettings(suiteName: suiteName)
    defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }
    expectEqual(s.showFloating, true)
    expectEqual(s.hoverShow, false)
    expectEqual(s.menuBarText, false)
    expectEqual(s.disguise, .plain)
    expectEqual(s.bossStyle, .disguiseScreen)
    expectEqual(s.charsPerPage, 130)
    expectEqual(s.keyCombo(for: .boss).display, "⌥⌘M")
    s.disguise = .code
    s.charsPerPage = 999
    expectEqual(s.disguise, .code)
    expectEqual(s.charsPerPage, 400, "越界被钳制")
    let custom = KeyCombo(keyCode: 0, modifiers: KeyCombo.control | KeyCombo.option)
    s.setKeyCombo(custom, for: .nextPage)
    expectEqual(s.keyCombo(for: .nextPage), custom)
    s.resetHotkeys()
    expectEqual(s.keyCombo(for: .nextPage), HotkeyAction.nextPage.defaultCombo)
}

private func stripWS(_ s: String) -> String {
    s.filter { ch in
        ch != " " && ch != "\n" && ch != "\r" && ch != "\t" && ch != "\u{3000}"
    }
}

func testMenuTextPager() {
    suite("MenuTextPager 菜单栏按宽切分与逐字翻页")

    // 模拟 11pt 字体：汉字 11pt，ASCII 5.5pt，空格 5.5pt
    let widthOf: (String) -> CGFloat = { s in
        var w: CGFloat = 0
        for ch in s {
            w += (ch.unicodeScalars.first.map { $0.value >= 0x2E80 } ?? false) ? 11.0 : 5.5
        }
        return w
    }

    var source = ""
    for i in 0..<400 {
        source += "第\(i)行：春风又绿江南岸，test OK，明月何时照我还？\n\n　　他说“好！”，然后走了。\n"
    }
    let text = source as NSString

    // 1) 不同宽度下：切出的每一段宽度都不超过预算，且一路 advance 到末尾后拼接 == 原文去空白
    for budget in [CGFloat(60), CGFloat(150), CGFloat(260), CGFloat(440)] {
        var cursor = MenuCursor(offset: 0)
        var collected = ""
        var steps = 0
        var lastSeg = cursor.current(text: text, maxWidth: budget, maxCount: 60, widthOf: widthOf)
        while lastSeg.contentCount > 0 && steps < 50000 {
            check(widthOf(lastSeg.text) <= budget, "budget=\(budget) 段宽 \(widthOf(lastSeg.text)) ≤ \(budget)")
            collected += lastSeg.text
            let ok = cursor.advance(text: text, maxWidth: budget, maxCount: 60, widthOf: widthOf)
            check(ok, "advance 应能继续")
            lastSeg = cursor.current(text: text, maxWidth: budget, maxCount: 60, widthOf: widthOf)
            steps += 1
        }
        check(steps > 5, "budget=\(budget) 切成了多段 (\(steps))")
        expectEqual(stripWS(collected), stripWS(source), "budget=\(budget) 拼起来与原文逐字一致（不跳字不重字）")

        // 2) 一路回退到开头：拼接后应与之前完全相同
        var backCollected: [String] = []
        // 先前进 30 段并记录每段
        cursor.reset(to: 0)
        var forwardSegs: [String] = []
        for _ in 0..<30 {
            let seg = cursor.current(text: text, maxWidth: budget, maxCount: 60, widthOf: widthOf)
            forwardSegs.append(seg.text)
            cursor.advance(text: text, maxWidth: budget, maxCount: 60, widthOf: widthOf)
        }
        // 再退 29 段，每退一次当前段应该是 forwardSegs[29-k]
        // 循环结束后 cursor 在 forwardSegs[30]，第一次回退应到 forwardSegs[29] ... 最后一次到 forwardSegs[0]
        for k in (0..<30).reversed() {
            let ok = cursor.goBack(text: text, maxWidth: budget, maxCount: 60, widthOf: widthOf)
            check(ok, "budget=\(budget) 回退成功 k=\(k)")
            let seg = cursor.current(text: text, maxWidth: budget, maxCount: 60, widthOf: widthOf)
            backCollected.append(seg.text)
            expectEqual(seg.text, forwardSegs[k], "budget=\(budget) 回退第 \(k) 段文本精确一致")
        }
        _ = backCollected
        // 最后退到 0
        expectEqual(cursor.offset, 0, "回到 offset 0")
    }

    // 3) 字数上限 maxCount 生效
    let segSmall = MenuTextPager.slice(text: text, start: 0, maxWidth: 1000, maxCount: 10, widthOf: widthOf)
    check(segSmall.contentCount == 10, "maxCount=10 生效，实际 \(segSmall.contentCount)")
    check(widthOf(segSmall.text) > 60, "不是按像素上限而是按字数上限")

    // 4) 空白处理：段首跳过空白、内部连续空白合并为一个空格
    let messy = "\n\n  甲　　乙\r\n\r\n丙  " as NSString
    let s1 = MenuTextPager.slice(text: messy, start: 0, maxWidth: 500, maxCount: 50, widthOf: widthOf)
    expectEqual(s1.text, "甲 乙 丙", "空白归一化结果")
    let s2 = MenuTextPager.slice(text: messy, start: s1.nextOffset, maxWidth: 500, maxCount: 50, widthOf: widthOf)
    expectEqual(s2.contentCount, 0, "到末尾后为空段")

    // 5) 只有单个超宽字时也不会死循环：至少推进 1 个字
    let wide = "😀😀😀" as NSString
    var c = MenuCursor(offset: 0)
    for _ in 0..<3 {
        let seg = c.current(text: wide, maxWidth: 5, maxCount: 1, widthOf: widthOf)
        check(seg.contentCount == 1, "极小宽度也至少切 1 个字")
        c.advance(text: wide, maxWidth: 5, maxCount: 1, widthOf: widthOf)
    }
    check(c.offset >= wide.length, "极小宽度也能推进到末尾不死循环")

    // 6) 安全像素宽度不超过系统隐藏阈值
    let safe = MenuTextPager.systemSafeTextWidth(screenWidth: 1920)
    check(safe >= 300 && safe <= 430, "1920 屏的安全文字像素宽 \(safe) 在 300...430 之间")
}
