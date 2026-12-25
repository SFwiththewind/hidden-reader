import AppKit
import Carbon.HIToolbox

/// 基于 Carbon `RegisterEventHotKey` 的全局热键。不需要辅助功能/输入监控权限。
final class HotKeyManager {
    static let shared = HotKeyManager()

    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [UInt32: EventHotKeyRef] = [:]
    private var eventHandler: EventHandlerRef?
    private var nextID: UInt32 = 1
    private let signature: OSType = 0x48524452 // 'HRDR'

    private init() {
        installHandlerIfNeeded()
    }

    private func installHandlerIfNeeded() {
        if eventHandler != nil { return }
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { (_, eventRef, _) -> OSStatus in
            guard let event = eventRef else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let err = GetEventParameter(event,
                                        EventParamName(kEventParamDirectObject),
                                        EventParamType(typeEventHotKeyID),
                                        nil,
                                        MemoryLayout<EventHotKeyID>.size,
                                        nil,
                                        &hotKeyID)
            if err == noErr {
                HotKeyManager.shared.handle(id: hotKeyID.id)
            }
            return noErr
        }, 1, &eventType, nil, &eventHandler)
        if status != noErr {
            NSLog("HiddenReader: InstallEventHandler failed: \(status)")
        }
    }

    /// 注册一个热键；返回是否成功（可能与其他 App 冲突）。
    @discardableResult
    func register(_ combo: KeyCombo, handler: @escaping () -> Void) -> Bool {
        installHandlerIfNeeded()
        let id = nextID
        nextID += 1
        var ref: EventHotKeyRef?
        let hkID = EventHotKeyID(signature: signature, id: id)
        let status = RegisterEventHotKey(combo.keyCode, combo.modifiers, hkID, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let r = ref else {
            NSLog("HiddenReader: RegisterEventHotKey \(combo.display) failed: \(status)")
            return false
        }
        refs[id] = r
        handlers[id] = handler
        return true
    }

    func unregisterAll() {
        for (_, ref) in refs {
            UnregisterEventHotKey(ref)
        }
        refs.removeAll()
        handlers.removeAll()
    }

    fileprivate func handle(id: UInt32) {
        guard let handler = handlers[id] else { return }
        DispatchQueue.main.async {
            handler()
        }
    }
}

extension KeyCombo {
    /// 把 AppKit 的修饰键标志转成 Carbon 掩码。
    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var m: UInt32 = 0
        if flags.contains(.command) { m |= KeyCombo.cmd }
        if flags.contains(.shift) { m |= KeyCombo.shift }
        if flags.contains(.option) { m |= KeyCombo.option }
        if flags.contains(.control) { m |= KeyCombo.control }
        return m
    }

    /// 是否是可以做全局热键的组合键（至少一个非 Shift 修饰键）。
    var isValidGlobalHotkey: Bool {
        (modifiers & (KeyCombo.cmd | KeyCombo.option | KeyCombo.control)) != 0
    }
}
