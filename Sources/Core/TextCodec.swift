import Foundation

/// 解码结果：规范化后的正文 + 识别到的编码名称（用于书库展示）。
struct DecodedText: Equatable {
    let text: String
    let encodingName: String
}

/// 国内小说 TXT 常见的编码自动识别。
/// 顺序：BOM → UTF-8（严格校验）→ UTF-16（无 BOM 时靠字节特征）→ GB18030 → Big5 → Latin-1 兜底。
enum TextCodec {

    private static let gb18030: String.Encoding = {
        let cf = CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cf))
    }()

    private static let big5: String.Encoding = {
        let cf = CFStringEncoding(CFStringEncodings.big5.rawValue)
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cf))
    }()

    static func decode(_ data: Data) -> DecodedText? {
        guard !data.isEmpty else { return nil }

        // 1) BOM 明确指定编码
        if data.count >= 3 && data[data.startIndex] == 0xEF && data[data.index(after: data.startIndex)] == 0xBB && data[data.index(after: data.index(after: data.startIndex))] == 0xBF {
            if let s = String(data: data.dropFirst(3), encoding: .utf8), !s.isEmpty {
                return DecodedText(text: normalize(s), encodingName: "UTF-8")
            }
        }
        if data.count >= 2 {
            let b0 = data[data.startIndex]
            let b1 = data[data.index(after: data.startIndex)]
            if b0 == 0xFF && b1 == 0xFE, let s = String(data: data.dropFirst(2), encoding: .utf16LittleEndian), !s.isEmpty {
                return DecodedText(text: normalize(s), encodingName: "UTF-16 LE")
            }
            if b0 == 0xFE && b1 == 0xFF, let s = String(data: data.dropFirst(2), encoding: .utf16BigEndian), !s.isEmpty {
                return DecodedText(text: normalize(s), encodingName: "UTF-16 BE")
            }
        }

        // 2) 严格 UTF-8
        if let s = String(data: data, encoding: .utf8), looksLikeText(s) {
            return DecodedText(text: normalize(s), encodingName: "UTF-8")
        }

        // 3) GB18030（向下兼容 GBK / GB2312，覆盖绝大多数中文 TXT）
        if let s = String(data: data, encoding: gb18030), looksLikeText(s) {
            return DecodedText(text: normalize(s), encodingName: "GB18030 / GBK")
        }

        // 4) 无 BOM 的 UTF-16：靠零字节分布判断
        if let enc = guessUTF16(data), let s = String(data: data, encoding: enc), looksLikeText(s) {
            return DecodedText(text: normalize(s), encodingName: enc == .utf16LittleEndian ? "UTF-16 LE" : "UTF-16 BE")
        }

        // 5) Big5（繁体）
        if let s = String(data: data, encoding: big5), looksLikeText(s) {
            return DecodedText(text: normalize(s), encodingName: "Big5")
        }

        // 6) 兜底：Latin-1 永不失败（至少保证能打开）
        if let s = String(data: data, encoding: .isoLatin1), !s.isEmpty {
            return DecodedText(text: normalize(s), encodingName: "Latin-1")
        }
        return nil
    }

    /// 规范化为纯 `\n` 换行、去掉控制字符、压缩多余空行、去掉首尾空白并保证结尾换行。
    static func normalize(_ input: String) -> String {
        var s = input
        if s.hasPrefix("\u{FEFF}") { s.removeFirst() }
        if s.contains("\r") {
            s = s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        }
        // 过滤掉 NUL 等正文中不该出现的控制字符（保留 \n 与 \t）
        if s.unicodeScalars.contains(where: { $0.value == 0 || ($0.value < 0x20 && $0.value != 0x0A && $0.value != 0x09) }) {
            var filtered = String.UnicodeScalarView()
            for u in s.unicodeScalars where u.value == 0x0A || u.value == 0x09 || u.value >= 0x20 {
                filtered.append(u)
            }
            s = String(filtered)
        }
        // 压缩 3 个以上连续换行
        while s.contains("\n\n\n") {
            s = s.replacingOccurrences(of: "\n\n\n", with: "\n\n")
        }
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return s + "\n"
    }

    /// 粗略判断解码后的文字是否像正常文本（控制字符/替换符占比过高则判为失败）。
    static func looksLikeText(_ s: String) -> Bool {
        guard !s.isEmpty else { return false }
        var total = 0
        var bad = 0
        for u in s.unicodeScalars {
            total += 1
            let v = u.value
            if v == 0xFFFD || (v < 0x20 && v != 0x0A && v != 0x09 && v != 0x0D) || (v >= 0xE000 && v <= 0xF8FF) {
                bad += 1
            }
            if total > 20000 { break }
        }
        return total > 0 && Double(bad) / Double(total) < 0.01
    }

    static func guessUTF16(_ data: Data) -> String.Encoding? {
        guard data.count >= 4, data.count % 2 == 0 else { return nil }
        let sampleLen = min(data.count, 8192)
        let bytes = [UInt8](data.prefix(sampleLen))
        var evenZero = 0
        var oddZero = 0
        let pairs = sampleLen / 2
        for i in 0..<pairs {
            if bytes[i * 2] == 0 { evenZero += 1 }
            if bytes[i * 2 + 1] == 0 { oddZero += 1 }
        }
        // ASCII 为主的文本：小端时高位字节（奇数位）为 0，大端时偶数位为 0
        if oddZero > pairs / 3 && evenZero < pairs / 10 { return .utf16LittleEndian }
        if evenZero > pairs / 3 && oddZero < pairs / 10 { return .utf16BigEndian }
        return nil
    }
}
