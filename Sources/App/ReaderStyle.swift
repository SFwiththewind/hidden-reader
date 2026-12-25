import AppKit

enum ReaderMetrics {
    static let hInset: CGFloat = 16
    static let topInset: CGFloat = 12
    static let bottomInset: CGFloat = 12
    static let headerGap: CGFloat = 6
    static let cornerRadius: CGFloat = 12
}

extension NSColor {
    convenience init(hex: String, alpha: CGFloat = 1) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r = CGFloat((v >> 16) & 0xFF) / 255
        let g = CGFloat((v >> 8) & 0xFF) / 255
        let b = CGFloat(v & 0xFF) / 255
        self.init(srgbRed: r, green: g, blue: b, alpha: alpha)
    }

    var hexString: String {
        guard let c = self.usingColorSpace(.sRGB) else { return "#000000" }
        let r = Int(round(c.redComponent * 255))
        let g = Int(round(c.greenComponent * 255))
        let b = Int(round(c.blueComponent * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}

/// 各伪装模式的配色与字体。
enum ReaderPalette {

    static func background(for mode: DisguiseMode, settings: AppSettings) -> NSColor {
        switch mode {
        case .plain: return NSColor(hex: settings.plainBgHex)
        case .code: return NSColor(hex: "#1E1F22")
        case .log: return NSColor(hex: "#0B0F0E")
        case .doc: return NSColor(hex: "#F7F5EF")
        }
    }

    static func border(for mode: DisguiseMode, settings: AppSettings) -> NSColor {
        switch mode {
        case .plain: return NSColor(hex: settings.plainTextHex).withAlphaComponent(0.16)
        case .code: return NSColor(white: 1, alpha: 0.10)
        case .log: return NSColor(white: 1, alpha: 0.10)
        case .doc: return NSColor(white: 0, alpha: 0.14)
        }
    }

    static func separator(for mode: DisguiseMode, settings: AppSettings) -> NSColor {
        switch mode {
        case .plain: return NSColor(hex: settings.plainTextHex).withAlphaComponent(0.15)
        case .code: return NSColor(white: 1, alpha: 0.08)
        case .log: return NSColor(white: 1, alpha: 0.08)
        case .doc: return NSColor(white: 0, alpha: 0.10)
        }
    }

    static func headerColor(for mode: DisguiseMode, settings: AppSettings) -> NSColor {
        switch mode {
        case .plain: return NSColor(hex: settings.plainTextHex).withAlphaComponent(0.55)
        case .code: return NSColor(hex: "#8B949E")
        case .log: return NSColor(hex: "#6E7681")
        case .doc: return NSColor(hex: "#8A8375")
        }
    }

    static func color(for role: TokenRole, mode: DisguiseMode, settings: AppSettings) -> NSColor {
        if mode == .plain {
            let base = NSColor(hex: settings.plainTextHex)
            switch role {
            case .dim, .comment, .gutter: return base.withAlphaComponent(0.55)
            case .keyword, .accent: return base
            default: return base
            }
        }
        switch mode {
        case .code:
            switch role {
            case .plain: return NSColor(hex: "#D4D4D4")
            case .dim: return NSColor(hex: "#6E7681")
            case .gutter: return NSColor(hex: "#4B5263")
            case .comment: return NSColor(hex: "#6A9955")
            case .keyword: return NSColor(hex: "#C586C0")
            case .stringLiteral: return NSColor(hex: "#CE9178")
            case .number: return NSColor(hex: "#B5CEA8")
            case .typeName: return NSColor(hex: "#4EC9B0")
            case .functionName: return NSColor(hex: "#DCDCAA")
            case .timestamp: return NSColor(hex: "#8B949E")
            case .info: return NSColor(hex: "#3FB950")
            case .warn: return NSColor(hex: "#D29922")
            case .error: return NSColor(hex: "#F85149")
            case .module: return NSColor(hex: "#58A6FF")
            case .accent: return NSColor(hex: "#569CD6")
            }
        case .log:
            switch role {
            case .plain: return NSColor(hex: "#C7D1CB")
            case .dim: return NSColor(hex: "#5C6A62")
            case .gutter: return NSColor(hex: "#3F4A43")
            case .comment: return NSColor(hex: "#7D8B80")
            case .keyword: return NSColor(hex: "#79C0FF")
            case .stringLiteral: return NSColor(hex: "#A5D6FF")
            case .number: return NSColor(hex: "#B5CEA8")
            case .typeName: return NSColor(hex: "#4EC9B0")
            case .functionName: return NSColor(hex: "#D2A8FF")
            case .timestamp: return NSColor(hex: "#6B7C70")
            case .info: return NSColor(hex: "#3FB950")
            case .warn: return NSColor(hex: "#D29922")
            case .error: return NSColor(hex: "#F85149")
            case .module: return NSColor(hex: "#58A6FF")
            case .accent: return NSColor(hex: "#79C0FF")
            }
        case .doc:
            switch role {
            case .plain: return NSColor(hex: "#2F2B26")
            case .dim: return NSColor(hex: "#8A8375")
            case .gutter: return NSColor(hex: "#9A9386")
            case .comment: return NSColor(hex: "#7C7567")
            case .keyword: return NSColor(hex: "#7A5C00")
            case .stringLiteral: return NSColor(hex: "#A0522D")
            case .number: return NSColor(hex: "#8B5A2B")
            case .typeName: return NSColor(hex: "#1F5C7A")
            case .functionName: return NSColor(hex: "#6B4E9E")
            case .timestamp: return NSColor(hex: "#8A8375")
            case .info: return NSColor(hex: "#2E7D32")
            case .warn: return NSColor(hex: "#B26A00")
            case .error: return NSColor(hex: "#C62828")
            case .module: return NSColor(hex: "#1F5C7A")
            case .accent: return NSColor(hex: "#8A5A00")
            }
        case .plain:
            return NSColor(hex: settings.plainTextHex)
        }
    }

    static func font(for role: TokenRole, mode: DisguiseMode, settings: AppSettings) -> NSFont {
        let size = CGFloat(settings.fontSize)
        switch mode {
        case .code, .log:
            return NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        case .doc:
            if role == .keyword { return NSFont.systemFont(ofSize: size, weight: .semibold) }
            return NSFont.systemFont(ofSize: size)
        case .plain:
            return NSFont.systemFont(ofSize: size)
        }
    }

    static func headerFont(mode: DisguiseMode, settings: AppSettings) -> NSFont {
        let size = max(10, CGFloat(settings.fontSize) - 3)
        if mode == .code || mode == .log {
            return NSFont.monospacedSystemFont(ofSize: size, weight: .medium)
        }
        return NSFont.systemFont(ofSize: size, weight: .medium)
    }

    static func lineSpacing(mode: DisguiseMode) -> CGFloat {
        switch mode {
        case .plain: return 5
        case .code: return 2
        case .log: return 3
        case .doc: return 5
        }
    }
}
