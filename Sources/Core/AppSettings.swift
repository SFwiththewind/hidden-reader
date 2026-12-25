import Foundation

enum BossStyle: String, Codable, CaseIterable {
    case disguiseScreen
    case hideCompletely

    var title: String {
        switch self {
        case .disguiseScreen: return "伪装为工作屏幕（构建日志）"
        case .hideCompletely: return "完全隐藏窗口和菜单栏文字"
        }
    }
}

/// 所有偏好设置（UserDefaults 存储，缺失时回落到默认值）。
final class AppSettings {
    static var defaultSuiteName: String {
        ProcessInfo.processInfo.environment["HIDDENREADER_SUITE"] ?? "com.moyu.hiddenreader"
    }

    private let d: UserDefaults

    init(suiteName: String = AppSettings.defaultSuiteName) {
        d = UserDefaults(suiteName: suiteName) ?? .standard
    }

    // MARK: - 悬浮窗与阅读

    var showFloating: Bool {
        get { d.object(forKey: "showFloating") as? Bool ?? true }
        set { d.set(newValue, forKey: "showFloating") }
    }

    var hoverShow: Bool {
        get { d.bool(forKey: "hoverShow") }
        set { d.set(newValue, forKey: "hoverShow") }
    }

    var clickToTurnPage: Bool {
        get { d.object(forKey: "clickToTurnPage") as? Bool ?? true }
        set { d.set(newValue, forKey: "clickToTurnPage") }
    }

    var menuBarText: Bool {
        get { d.bool(forKey: "menuBarText") }
        set { d.set(newValue, forKey: "menuBarText") }
    }

    var disguise: DisguiseMode {
        get { DisguiseMode(rawValue: d.string(forKey: "disguise") ?? "") ?? .plain }
        set { d.set(newValue.rawValue, forKey: "disguise") }
    }

    var bossStyle: BossStyle {
        get { BossStyle(rawValue: d.string(forKey: "bossStyle") ?? "") ?? .disguiseScreen }
        set { d.set(newValue.rawValue, forKey: "bossStyle") }
    }

    var opacity: Double {
        get { d.object(forKey: "opacity") as? Double ?? 0.95 }
        set { d.set(min(1, max(0.2, newValue)), forKey: "opacity") }
    }

    var hoverIdleOpacity: Double {
        get { d.object(forKey: "hoverIdleOpacity") as? Double ?? 0.05 }
        set { d.set(min(0.6, max(0.01, newValue)), forKey: "hoverIdleOpacity") }
    }

    var fontSize: Double {
        get { min(26, max(10, d.object(forKey: "fontSize") as? Double ?? 14)) }
        set { d.set(min(26, max(10, newValue)), forKey: "fontSize") }
    }

    var panelWidth: Double {
        get { min(1400, max(360, d.object(forKey: "panelWidth") as? Double ?? 640)) }
        set { d.set(min(1400, max(360, newValue)), forKey: "panelWidth") }
    }

    var charsPerPage: Int {
        get { min(400, max(30, d.object(forKey: "charsPerPage") as? Int ?? 130)) }
        set { d.set(min(400, max(30, newValue)), forKey: "charsPerPage") }
    }

    var menuBarChars: Int {
        get { min(80, max(6, d.object(forKey: "menuBarChars") as? Int ?? 40)) }
        set { d.set(min(80, max(6, newValue)), forKey: "menuBarChars") }
    }

    /// 自动根据菜单栏剩余像素宽度决定每段显示多少字（推荐）；关闭则按固定字数切。
    var menuBarAutoWidth: Bool {
        get { d.object(forKey: "menuBarAutoWidth") as? Bool ?? true }
        set { d.set(newValue, forKey: "menuBarAutoWidth") }
    }

    var menuBarFontSize: Double {
        get { min(16, max(8, d.object(forKey: "menuBarFontSize") as? Double ?? 11)) }
        set { d.set(min(16, max(8, newValue)), forKey: "menuBarFontSize") }
    }

    var plainBgHex: String {
        get { d.string(forKey: "plainBgHex") ?? "#14171D" }
        set { d.set(newValue, forKey: "plainBgHex") }
    }

    var plainTextHex: String {
        get { d.string(forKey: "plainTextHex") ?? "#ECEDEF" }
        set { d.set(newValue, forKey: "plainTextHex") }
    }

    var didSeedSample: Bool {
        get { d.bool(forKey: "didSeedSample") }
        set { d.set(newValue, forKey: "didSeedSample") }
    }

    // MARK: - 窗口位置

    var windowX: Double? {
        get { d.object(forKey: "windowX") as? Double }
        set { if let v = newValue { d.set(v, forKey: "windowX") } else { d.removeObject(forKey: "windowX") } }
    }

    var windowY: Double? {
        get { d.object(forKey: "windowY") as? Double }
        set { if let v = newValue { d.set(v, forKey: "windowY") } else { d.removeObject(forKey: "windowY") } }
    }

    func resetWindowPosition() {
        d.removeObject(forKey: "windowX")
        d.removeObject(forKey: "windowY")
    }

    // MARK: - 快捷键

    func keyCombo(for action: HotkeyAction) -> KeyCombo {
        if let data = d.data(forKey: "hotkey.\(action.rawValue)"),
           let combo = try? JSONDecoder().decode(KeyCombo.self, from: data) {
            return combo
        }
        return action.defaultCombo
    }

    func setKeyCombo(_ combo: KeyCombo, for action: HotkeyAction) {
        if let data = try? JSONEncoder().encode(combo) {
            d.set(data, forKey: "hotkey.\(action.rawValue)")
        }
    }

    func resetHotkeys() {
        for action in HotkeyAction.allCases {
            d.removeObject(forKey: "hotkey.\(action.rawValue)")
        }
    }

    // MARK: - 配色预设

    struct PalettePreset {
        let name: String
        let bg: String
        let text: String
    }

    static let palettePresets: [PalettePreset] = [
        .init(name: "石墨黑", bg: "#14171D", text: "#ECEDEF"),
        .init(name: "终端绿", bg: "#0B120D", text: "#9FE3A9"),
        .init(name: "羊皮纸", bg: "#F7F0DC", text: "#3B2F2A"),
        .init(name: "雾蓝", bg: "#E8F1F8", text: "#1F3245")
    ]
}
