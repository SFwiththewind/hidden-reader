import Foundation

/// 快捷键组合。modifiers 是 Carbon 的修饰键掩码：
/// cmdKey = 0x0100, shiftKey = 0x0200, optionKey = 0x0800, controlKey = 0x1000。
struct KeyCombo: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    var display: String

    init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.display = KeyCombo.displayString(keyCode: keyCode, modifiers: modifiers)
    }

    static let cmd: UInt32 = 0x0100
    static let shift: UInt32 = 0x0200
    static let option: UInt32 = 0x0800
    static let control: UInt32 = 0x1000

    static func displayString(keyCode: UInt32, modifiers: UInt32) -> String {
        var s = ""
        if modifiers & control != 0 { s += "⌃" }
        if modifiers & option != 0 { s += "⌥" }
        if modifiers & shift != 0 { s += "⇧" }
        if modifiers & cmd != 0 { s += "⌘" }
        s += keyName(keyCode)
        return s
    }

    static func keyName(_ keyCode: UInt32) -> String {
        let names: [UInt32: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
            11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T",
            18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9",
            26: "7", 27: "-", 28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[",
            34: "I", 35: "P", 36: "↩", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";",
            42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".", 48: "⇥", 49: "Space",
            50: "`", 51: "⌫", 53: "Esc", 96: "F5", 97: "F6", 98: "F7", 99: "F3",
            100: "F8", 101: "F9", 103: "F11", 105: "F13", 107: "F14", 109: "F10",
            111: "F12", 115: "↖", 116: "⇞", 117: "⌦", 118: "F4", 119: "↘",
            120: "F2", 121: "⇟", 122: "F1", 123: "←", 124: "→", 125: "↓", 126: "↑"
        ]
        return names[keyCode] ?? "Key\(keyCode)"
    }
}

enum HotkeyAction: String, CaseIterable {
    case boss
    case nextPage
    case previousPage
    case toggleHover
    case toggleMenuBarText

    var title: String {
        switch self {
        case .boss: return "老板键（隐藏 / 伪装）"
        case .nextPage: return "下一页"
        case .previousPage: return "上一页"
        case .toggleHover: return "鼠标悬停显隐 开关"
        case .toggleMenuBarText: return "菜单栏小字模式 开关"
        }
    }

    var defaultCombo: KeyCombo {
        switch self {
        case .boss: return KeyCombo(keyCode: 46, modifiers: KeyCombo.cmd | KeyCombo.option)      // ⌥⌘M
        case .nextPage: return KeyCombo(keyCode: 47, modifiers: KeyCombo.cmd | KeyCombo.option)  // ⌥⌘.
        case .previousPage: return KeyCombo(keyCode: 43, modifiers: KeyCombo.cmd | KeyCombo.option) // ⌥⌘,
        case .toggleHover: return KeyCombo(keyCode: 4, modifiers: KeyCombo.cmd | KeyCombo.option)   // ⌥⌘H
        case .toggleMenuBarText: return KeyCombo(keyCode: 37, modifiers: KeyCombo.cmd | KeyCombo.option) // ⌥⌘L
        }
    }
}
