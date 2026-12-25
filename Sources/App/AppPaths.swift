import Foundation

enum AppPaths {
    /// ~/Library/Application Support/HiddenReader
    static var appSupport: URL {
        // 测试用：HIDDENREADER_HOME=/tmp/... 可把数据目录指到别处（不影响正式数据）
        if let override = ProcessInfo.processInfo.environment["HIDDENREADER_HOME"], !override.isEmpty {
            return URL(fileURLWithPath: override, isDirectory: true)
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("HiddenReader", isDirectory: true)
    }
}
