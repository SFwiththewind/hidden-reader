import AppKit

/// 设置窗口：三个标签页（悬浮窗 / 菜单栏与伪装 / 快捷键）。
final class SettingsWindowController: NSObject, NSWindowDelegate {

    private unowned let app: AppDelegate
    private let settings: AppSettings
    private var window: NSWindow?

    private var checkboxes: [String: NSButton] = [:]
    private var valueLabels: [String: NSTextField] = [:]
    private var sliderFormats: [String: (Double) -> String] = [:]
    private var disguisePopup: NSPopUpButton?
    private var bossStylePopup: NSPopUpButton?
    private var palettePopup: NSPopUpButton?
    private var bgWell: NSColorWell?
    private var textWell: NSColorWell?

    private var recordButtons: [HotkeyAction: NSButton] = [:]
    private var recordingAction: HotkeyAction?
    private var keyMonitor: Any?
    private var recordHint: NSTextField?

    init(app: AppDelegate) {
        self.app = app
        self.settings = app.settings
        super.init()
    }

    // MARK: - 窗口

    func show() {
        if window == nil {
            buildWindow()
        }
        refreshControls()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func buildWindow() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 590),
                         styleMask: [.titled, .closable, .miniaturizable],
                         backing: .buffered, defer: false)
        w.title = "隐阅 · 设置"
        w.isReleasedWhenClosed = false
        w.isRestorable = false
        w.center()
        w.delegate = self

        let root = NSView(frame: NSRect(x: 0, y: 0, width: 620, height: 590))
        root.autoresizingMask = [.width, .height]
        w.contentView = root

        let tabs = NSTabView(frame: NSRect(x: 16, y: 16, width: 588, height: 558))
        tabs.autoresizingMask = [.width, .height]
        tabs.tabViewType = .topTabsBezelBorder
        root.addSubview(tabs)

        tabs.addTabViewItem(makeTab(label: "悬浮窗", content: makeFloatingTab()))
        tabs.addTabViewItem(makeTab(label: "菜单栏与伪装", content: makeDisguiseTab()))
        tabs.addTabViewItem(makeTab(label: "快捷键", content: makeHotkeyTab()))

        // 仅测试用：HIDDENREADER_TEST_TAB=0|1|2 指定设置窗口默认标签
        if let tabEnv = ProcessInfo.processInfo.environment["HIDDENREADER_TEST_TAB"], let idx = Int(tabEnv) {
            tabs.selectTabViewItem(at: idx)
        }

        window = w
    }

    private func makeTab(label: String, content: NSView) -> NSTabViewItem {
        let item = NSTabViewItem(identifier: label)
        item.label = label
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 560, height: 500))
        container.autoresizingMask = [.width, .height]

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 11
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            stack.topAnchor.constraint(equalTo: container.topAnchor),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor)
        ])

        content.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(content)
        item.view = container
        return item
    }

    // MARK: - 通用控件

    private func sectionLabel(_ text: String) -> NSTextField {
        let l = NSTextField(labelWithString: text)
        l.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
        l.textColor = .secondaryLabelColor
        return l
    }

    private func checkbox(_ title: String, id: String, on: Bool) -> NSButton {
        let b = NSButton(checkboxWithTitle: title, target: self, action: #selector(checkboxChanged(_:)))
        b.identifier = NSUserInterfaceItemIdentifier(id)
        b.state = on ? .on : .off
        b.font = NSFont.systemFont(ofSize: 13)
        checkboxes[id] = b
        return b
    }

    private func sliderRow(_ title: String, id: String, value: Double, min: Double, max: Double, format: @escaping (Double) -> String) -> NSView {
        let label = NSTextField(labelWithString: title)
        label.font = NSFont.systemFont(ofSize: 13)
        label.widthAnchor.constraint(equalToConstant: 175).isActive = true

        let slider = NSSlider(value: value, minValue: min, maxValue: max, target: self, action: #selector(sliderChanged(_:)))
        slider.identifier = NSUserInterfaceItemIdentifier(id)
        slider.isContinuous = false
        slider.widthAnchor.constraint(equalToConstant: 240).isActive = true

        let valueLabel = NSTextField(labelWithString: format(value))
        valueLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        valueLabel.textColor = .secondaryLabelColor
        valueLabel.widthAnchor.constraint(equalToConstant: 70).isActive = true
        valueLabels[id] = valueLabel
        sliderFormats[id] = format

        let row = NSStackView(views: [label, slider, valueLabel])
        row.orientation = .horizontal
        row.spacing = 10
        row.alignment = .centerY
        return row
    }

    private func simpleRow(_ title: String, _ control: NSView) -> NSView {
        let label = NSTextField(labelWithString: title)
        label.font = NSFont.systemFont(ofSize: 13)
        label.widthAnchor.constraint(equalToConstant: 175).isActive = true
        let row = NSStackView(views: [label, control])
        row.orientation = .horizontal
        row.spacing = 10
        row.alignment = .centerY
        return row
    }

    private func button(_ title: String, _ action: Selector, id: String? = nil) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.bezelStyle = .rounded
        if let id = id { b.identifier = NSUserInterfaceItemIdentifier(id) }
        return b
    }

    // MARK: - Tab 1 悬浮窗

    private func makeFloatingTab() -> NSView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 11

        stack.addArrangedSubview(sectionLabel("悬浮窗"))
        stack.addArrangedSubview(checkbox("显示悬浮窗", id: "showFloating", on: settings.showFloating))
        stack.addArrangedSubview(checkbox("鼠标悬停显隐（移开后变淡，鼠标移入才浮现）", id: "hoverShow", on: settings.hoverShow))
        stack.addArrangedSubview(checkbox("鼠标单击翻页", id: "clickToTurnPage", on: settings.clickToTurnPage))
        stack.addArrangedSubview(sliderRow("字号", id: "fontSize", value: settings.fontSize, min: 10, max: 26) { "\(Int($0.rounded())) pt" })
        stack.addArrangedSubview(sliderRow("每页字数", id: "charsPerPage", value: Double(settings.charsPerPage), min: 60, max: 300) { "\(Int($0.rounded())) 字" })
        stack.addArrangedSubview(sliderRow("窗口宽度", id: "panelWidth", value: settings.panelWidth, min: 400, max: 900) { "\(Int($0.rounded())) pt" })
        stack.addArrangedSubview(sliderRow("不透明度", id: "opacity", value: settings.opacity, min: 0.3, max: 1.0) { String(format: "%.2f", $0) })
        stack.addArrangedSubview(sliderRow("悬停时的淡淡透明度", id: "hoverIdleOpacity", value: settings.hoverIdleOpacity, min: 0.01, max: 0.4) { String(format: "%.2f", $0) })

        stack.addArrangedSubview(sectionLabel("便签配色（纯净便签模式）"))
        let popup = NSPopUpButton()
        popup.addItems(withTitles: AppSettings.palettePresets.map { $0.name })
        popup.target = self
        popup.action = #selector(paletteChanged(_:))
        popup.widthAnchor.constraint(equalToConstant: 140).isActive = true
        palettePopup = popup

        let bg = NSColorWell(frame: NSRect(x: 0, y: 0, width: 44, height: 24))
        bg.color = NSColor(hex: settings.plainBgHex)
        bg.target = self
        bg.action = #selector(colorWellChanged(_:))
        bg.identifier = NSUserInterfaceItemIdentifier("bgWell")
        bgWell = bg

        let fg = NSColorWell(frame: NSRect(x: 0, y: 0, width: 44, height: 24))
        fg.color = NSColor(hex: settings.plainTextHex)
        fg.target = self
        fg.action = #selector(colorWellChanged(_:))
        fg.identifier = NSUserInterfaceItemIdentifier("textWell")
        textWell = fg

        let colorRow = NSStackView(views: [
            NSTextField(labelWithString: "背景"), bg,
            NSTextField(labelWithString: "文字"), fg
        ])
        colorRow.orientation = .horizontal
        colorRow.spacing = 8
        colorRow.alignment = .centerY
        let paletteRow = NSStackView(views: [popup, colorRow])
        paletteRow.orientation = .horizontal
        paletteRow.spacing = 14
        paletteRow.alignment = .centerY
        stack.addArrangedSubview(paletteRow)

        stack.addArrangedSubview(sectionLabel("位置"))
        stack.addArrangedSubview(button("重置悬浮窗位置", #selector(resetWindowPosition)))
        let hint = NSTextField(labelWithString: "小提示：悬浮窗可以直接拖动；右键悬浮窗也能打开主菜单。")
        hint.font = NSFont.systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        stack.addArrangedSubview(hint)

        return stack
    }

    // MARK: - Tab 2 菜单栏与伪装

    private func makeDisguiseTab() -> NSView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 11

        stack.addArrangedSubview(sectionLabel("菜单栏小字（显示多少字，翻页就走多少字）"))
        stack.addArrangedSubview(checkbox("在菜单栏显示小说文字（左键下一段，右键菜单）", id: "menuBarText", on: settings.menuBarText))
        stack.addArrangedSubview(checkbox("自动按菜单栏剩余宽度显示（不会被系统截断或隐藏）", id: "menuBarAutoWidth", on: settings.menuBarAutoWidth))
        stack.addArrangedSubview(sliderRow("每段字数上限", id: "menuBarChars", value: Double(settings.menuBarChars), min: 6, max: 80) { "\(Int($0.rounded())) 字" })
        stack.addArrangedSubview(sliderRow("小字字号", id: "menuBarFontSize", value: settings.menuBarFontSize, min: 9, max: 14) { String(format: "%.1f pt", $0) })
        let menuHint = NSTextField(labelWithString: "开启小字后，翻页（左键 / 快捷键 / 菜单）按菜单栏这一段实际显示的字数推进，不跳字、不重字。")
        menuHint.font = NSFont.systemFont(ofSize: 11)
        menuHint.textColor = .secondaryLabelColor
        stack.addArrangedSubview(menuHint)

        stack.addArrangedSubview(sectionLabel("伪装外观"))
        let dp = NSPopUpButton()
        dp.addItems(withTitles: DisguiseMode.allCases.map { $0.title })
        dp.target = self
        dp.action = #selector(disguisePopupChanged(_:))
        dp.widthAnchor.constraint(equalToConstant: 180).isActive = true
        disguisePopup = dp
        stack.addArrangedSubview(simpleRow("默认显示外观", dp))

        let modeHint = NSTextField(labelWithString: "纯净便签 = 正常小说；其余三种会把原文编织进代码 / 日志 / 工作笔记。")
        modeHint.font = NSFont.systemFont(ofSize: 11)
        modeHint.textColor = .secondaryLabelColor
        stack.addArrangedSubview(modeHint)

        stack.addArrangedSubview(sectionLabel("老板键"))
        let bp = NSPopUpButton()
        bp.addItems(withTitles: BossStyle.allCases.map { $0.title })
        bp.target = self
        bp.action = #selector(bossStylePopupChanged(_:))
        bp.widthAnchor.constraint(equalToConstant: 320).isActive = true
        bossStylePopup = bp
        stack.addArrangedSubview(simpleRow("按下老板键时", bp))

        let bossHint = NSTextField(labelWithString: "老板键默认 ⌥⌘M：窗口瞬间变成一份假的构建日志（或完全隐藏），再按一次恢复。")
        bossHint.font = NSFont.systemFont(ofSize: 11)
        bossHint.textColor = .secondaryLabelColor
        stack.addArrangedSubview(bossHint)

        return stack
    }

    // MARK: - Tab 3 快捷键

    private func makeHotkeyTab() -> NSView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 11

        stack.addArrangedSubview(sectionLabel("全局快捷键（系统级生效，无需辅助功能权限）"))
        for action in HotkeyAction.allCases {
            let label = NSTextField(labelWithString: action.title)
            label.font = NSFont.systemFont(ofSize: 13)
            label.widthAnchor.constraint(equalToConstant: 200).isActive = true
            let b = NSButton(title: settings.keyCombo(for: action).display, target: self, action: #selector(recordButtonClicked(_:)))
            b.bezelStyle = .rounded
            b.identifier = NSUserInterfaceItemIdentifier(action.rawValue)
            b.widthAnchor.constraint(equalToConstant: 170).isActive = true
            recordButtons[action] = b
            let row = NSStackView(views: [label, b])
            row.orientation = .horizontal
            row.spacing = 10
            row.alignment = .centerY
            stack.addArrangedSubview(row)
        }

        recordHint = NSTextField(labelWithString: "点击右侧按钮后按下新组合键；必须含 ⌘ / ⌥ / ⌃，按 Esc 取消。")
        recordHint?.font = NSFont.systemFont(ofSize: 11)
        recordHint?.textColor = .secondaryLabelColor
        stack.addArrangedSubview(recordHint!)

        stack.addArrangedSubview(button("恢复默认快捷键", #selector(resetHotkeys)))

        let otherHint = NSTextField(labelWithString: "菜单栏图标左键打开主菜单；悬浮窗右键也能打开。菜单里的每项都有说明。")
        otherHint.font = NSFont.systemFont(ofSize: 11)
        otherHint.textColor = .secondaryLabelColor
        stack.addArrangedSubview(otherHint)

        return stack
    }

    // MARK: - 同步控件状态

    private func refreshControls() {
        checkboxes["showFloating"]?.state = settings.showFloating ? .on : .off
        checkboxes["hoverShow"]?.state = settings.hoverShow ? .on : .off
        checkboxes["clickToTurnPage"]?.state = settings.clickToTurnPage ? .on : .off
        checkboxes["menuBarText"]?.state = settings.menuBarText ? .on : .off
        checkboxes["menuBarAutoWidth"]?.state = settings.menuBarAutoWidth ? .on : .off

        if let p = disguisePopup, let i = DisguiseMode.allCases.firstIndex(of: settings.disguise) {
            p.selectItem(at: i)
        }
        if let p = bossStylePopup, let i = BossStyle.allCases.firstIndex(of: settings.bossStyle) {
            p.selectItem(at: i)
        }
        bgWell?.color = NSColor(hex: settings.plainBgHex)
        textWell?.color = NSColor(hex: settings.plainTextHex)
        if let p = palettePopup {
            if let i = AppSettings.palettePresets.firstIndex(where: { $0.bg == settings.plainBgHex && $0.text == settings.plainTextHex }) {
                p.selectItem(at: i)
            } else {
                p.selectItem(at: -1)
            }
        }
        for action in HotkeyAction.allCases {
            recordButtons[action]?.title = settings.keyCombo(for: action).display
        }
    }

    // MARK: - 控件动作

    @objc private func checkboxChanged(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue else { return }
        let on = sender.state == .on
        switch id {
        case "showFloating": settings.showFloating = on
        case "hoverShow": settings.hoverShow = on
        case "clickToTurnPage": settings.clickToTurnPage = on
        case "menuBarText":
            settings.menuBarText = on
            app.applyMenuBarTextSettingChanged()
        case "menuBarAutoWidth":
            settings.menuBarAutoWidth = on
            app.resetMenuWidthLearned()
        default: break
        }
        app.applySettingsChanged()
    }

    @objc private func sliderChanged(_ sender: NSSlider) {
        guard let id = sender.identifier?.rawValue else { return }
        let raw = sender.doubleValue
        var value = raw
        switch id {
        case "fontSize":
            value = raw.rounded()
            settings.fontSize = value
        case "charsPerPage":
            value = (raw / 5).rounded() * 5
            settings.charsPerPage = Int(value)
        case "panelWidth":
            value = (raw / 10).rounded() * 10
            settings.panelWidth = value
        case "opacity":
            value = (raw * 20).rounded() / 20
            settings.opacity = value
        case "hoverIdleOpacity":
            value = (raw * 100).rounded() / 100
            settings.hoverIdleOpacity = value
        case "menuBarChars":
            value = raw.rounded()
            settings.menuBarChars = Int(value)
            app.resetMenuWidthLearned()
        case "menuBarFontSize":
            value = (raw * 2).rounded() / 2
            settings.menuBarFontSize = value
            app.resetMenuWidthLearned()
        default:
            break
        }
        sender.doubleValue = value
        valueLabels[id]?.stringValue = sliderFormats[id]?(value) ?? ""
        app.applySettingsChanged()
    }

    @objc private func disguisePopupChanged(_ sender: NSPopUpButton) {
        let i = sender.indexOfSelectedItem
        guard i >= 0, i < DisguiseMode.allCases.count else { return }
        app.setDisguise(DisguiseMode.allCases[i])
    }

    @objc private func bossStylePopupChanged(_ sender: NSPopUpButton) {
        let i = sender.indexOfSelectedItem
        guard i >= 0, i < BossStyle.allCases.count else { return }
        app.setBossStyle(BossStyle.allCases[i])
    }

    @objc private func paletteChanged(_ sender: NSPopUpButton) {
        let i = sender.indexOfSelectedItem
        guard i >= 0, i < AppSettings.palettePresets.count else { return }
        let p = AppSettings.palettePresets[i]
        settings.plainBgHex = p.bg
        settings.plainTextHex = p.text
        bgWell?.color = NSColor(hex: p.bg)
        textWell?.color = NSColor(hex: p.text)
        app.applySettingsChanged()
    }

    @objc private func colorWellChanged(_ sender: NSColorWell) {
        switch sender.identifier?.rawValue {
        case "bgWell": settings.plainBgHex = sender.color.hexString
        case "textWell": settings.plainTextHex = sender.color.hexString
        default: break
        }
        palettePopup?.selectItem(at: -1)
        app.applySettingsChanged()
    }

    @objc private func resetWindowPosition() {
        app.floating.resetPosition()
    }

    @objc private func resetHotkeys() {
        settings.resetHotkeys()
        app.installHotkeys()
        refreshControls()
    }

    // MARK: - 快捷键录制

    @objc private func recordButtonClicked(_ sender: NSButton) {
        guard let raw = sender.identifier?.rawValue, let action = HotkeyAction(rawValue: raw) else { return }
        if recordingAction == action {
            stopRecording()
            return
        }
        if let old = recordingAction {
            recordButtons[old]?.title = settings.keyCombo(for: old).display
        }
        recordingAction = action
        recordButtons[action]?.title = "按下新快捷键…"
        recordHint?.stringValue = "正在录制「\(action.title)」：按下新的组合键（至少含 ⌘ / ⌥ / ⌃），Esc 取消。"

        if keyMonitor == nil {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self = self, self.recordingAction != nil else { return event }
                self.handleRecordedKey(event)
                return nil
            }
        }
    }

    private func handleRecordedKey(_ event: NSEvent) {
        guard let action = recordingAction else { return }
        if event.keyCode == 53 { // Esc
            stopRecording()
            recordHint?.stringValue = "已取消录制。"
            return
        }
        let mods = KeyCombo.carbonModifiers(from: event.modifierFlags)
        let combo = KeyCombo(keyCode: UInt32(event.keyCode), modifiers: mods)
        guard combo.isValidGlobalHotkey else {
            recordHint?.stringValue = "需要至少包含 ⌘ / ⌥ / ⌃ 修饰键，请重新按下（Esc 取消）。"
            return
        }
        let old = settings.keyCombo(for: action)
        settings.setKeyCombo(combo, for: action)
        app.installHotkeys()
        if app.hotkeyFailures[action] != nil {
            settings.setKeyCombo(old, for: action)
            app.installHotkeys()
            recordHint?.stringValue = "这个组合键被占用或无法注册，已恢复为 \(old.display)。"
            stopRecording()
            return
        }
        recordHint?.stringValue = "已设置：\(action.title) → \(combo.display)"
        stopRecording()
    }

    private func stopRecording() {
        if let m = keyMonitor {
            NSEvent.removeMonitor(m)
            keyMonitor = nil
        }
        if let action = recordingAction {
            recordButtons[action]?.title = settings.keyCombo(for: action).display
        }
        recordingAction = nil
    }

    func windowWillClose(_ notification: Notification) {
        stopRecording()
    }
}
