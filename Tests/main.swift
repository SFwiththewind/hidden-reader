import Foundation

// 极简测试框架（Command Line Tools 里没有 XCTest，用不了 swift test）
var gPassed = 0
var gFailed = 0
var gCurrentSuite = ""

func suite(_ name: String) {
    gCurrentSuite = name
    print("\n── \(name)")
}

func check(_ condition: Bool, _ message: String = "", line: UInt = #line) {
    if condition {
        gPassed += 1
    } else {
        gFailed += 1
        print("  ✗ FAIL [\(gCurrentSuite)] line \(line): \(message)")
    }
}

func expectEqual<T: Equatable>(_ a: T, _ b: T, _ message: String = "", line: UInt = #line) {
    if a == b {
        gPassed += 1
    } else {
        gFailed += 1
        print("  ✗ FAIL [\(gCurrentSuite)] line \(line): \(message.isEmpty ? "" : message + " — ")got \(a), want \(b)")
    }
}

func runAllTests() -> Int32 {
    testTextCodec()
    testChapterParser()
    testPaginator()
    testLibraryStore()
    testDisguise()
    testKeyCombo()
    testSettings()
    testMenuTextPager()

    print("\n════════════════════════════════════")
    print("RESULT: \(gPassed) passed, \(gFailed) failed")
    print("════════════════════════════════════")
    return gFailed == 0 ? 0 : 1
}

exit(runAllTests())
