# 隐阅 · HiddenReader

[![CI](https://github.com/SFwiththewind/hidden-reader/actions/workflows/ci.yml/badge.svg)](https://github.com/SFwiththewind/hidden-reader/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/SFwiththewind/hidden-reader?display_name=tag&sort=semver)](https://github.com/SFwiththewind/hidden-reader/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-macOS%2013%2B%20(Apple%20Silicon)-black)](https://github.com/SFwiththewind/hidden-reader)
[![Swift](https://img.shields.io/badge/Swift-5.9%2B-orange)](https://github.com/SFwiththewind/hidden-reader)

> 一款原生 macOS 摸鱼看小说工具：本地 TXT · 一键伪装 · 鼠标悬停显隐 · 菜单栏小字 · 全局热键。
> 用 Swift + AppKit 写成，**不联网、不占 Dock、常驻菜单栏**，App 不到 1 MB。

**English TL;DR** — HiddenReader is a tiny native macOS (Swift + AppKit) reader for plain-text novels, made for reading at work without looking like you are. One menu-bar icon plus a draggable floating panel that can disguise your novel as source-code comments, a scrolling terminal log, or a work note. Hit the boss key (`⌥⌘M`) and the panel turns into a fake build log instantly. 100% offline, no dependencies, ~1 MB.

写这个项目是因为 Thief（Electron 版）太笨重：启动慢、吃内存、界面难用。隐阅走完全相反的路：一个菜单栏图标 + 一个可以拖来拖去的小悬浮窗，把小说藏在代码、日志、工作文档里；按一下老板键，整屏瞬间变成一份正常的构建日志。

## 功能

| 功能 | 说明 |
| --- | --- |
| 四种外观 | **纯净便签**（正常看小说） / **代码注释**（伪装成深色 IDE 里的 Swift 代码 + 注释，带行号和语法高亮） / **终端日志**（伪装成滚动的 `npm run dev` 日志） / **工作文档**（伪装成一份工作笔记） |
| 老板键 | 默认 `⌥⌘M`：悬浮窗瞬间变成一份假的 **build.log 构建日志**，菜单栏文字也换成 `CPU xx% · MEM xx%`；再按一次恢复。可改为「完全隐藏」 |
| 鼠标悬停显隐 | 平时几乎全透明（默认 0.05），鼠标移入才浮现，移开变淡。悬停时仍可单击翻页 / 拖动 |
| 菜单栏小字 | 图标与小字在同一菜单栏项里；按像素宽度自动填满安全宽度（中英文按实际字宽测量，不加省略号截断），**翻页严格按当前显示的字数推进**，左键下一段、右键菜单，零跳字零重字 |
| 全局热键 | Carbon `RegisterEventHotKey`：**不需要辅助功能 / 输入监控权限**，全局生效。设置里点按钮就能重新录制组合键 |
| 本地 TXT | 自动识别 **UTF-8 / UTF-16 / GB18030(GBK) / Big5** 编码；自动识别「第 N 章 / Chapter N / 楔子 / 番外」等章节标题；识别不到时按 4000 字自动分节；带搜索的章节目录；自动保存阅读进度 |
| 书库 | 多本书管理、导入 / 删除、进度百分比；导入时把正文复制进书库（原文件移走也不影响阅读） |
| 原生轻量 | 无 Electron / 无第三方依赖；LSUIElement 无 Dock 图标；悬浮窗跨 Space、全屏可见、不抢焦点 |
| 隐私 | 100% 本地，无任何网络请求；不埋点、不上传 |

## 截图

| 纯净便签 | 代码注释 |
| --- | --- |
| ![纯净便签](docs/previews/01-plain.png) | ![代码注释](docs/previews/02-code.png) |

| 终端日志 | 工作文档 |
| --- | --- |
| ![终端日志](docs/previews/03-log.png) | ![工作文档](docs/previews/04-doc.png) |

**老板屏**（按下老板键后的假工作界面，和小说内容完全无关）：

![老板屏](docs/previews/05-boss.png)

> 预览图由 `scripts/render_previews.swift` 用真实渲染代码离屏生成，不是 P 的。

## 安装

### 方式一：下载预编译版（推荐）

到 [Releases](https://github.com/SFwiththewind/hidden-reader/releases/latest) 下载 `HiddenReader-*-macOS-arm64.zip`，解压后把 `隐阅.app` 拖进「应用程序（Applications）」。

因为安装包使用 ad-hoc 签名（没有 Apple 开发者公证），首次打开会被 Gatekeeper 拦一下，任选一种方式放行：

```bash
# A. 终端去掉隔离属性（推荐）
xattr -dr com.apple.quarantine /Applications/隐阅.app

# B. 或在 Finder 里右键 隐阅.app → 打开 → 再点「打开」
```

### 方式二：从源码构建

需要 macOS 13+ 与 **Command Line Tools**（`xcode-select --install`，不需要完整 Xcode）：

```bash
git clone https://github.com/SFwiththewind/hidden-reader.git
cd hidden-reader
bash scripts/build.sh      # 产出 dist/隐阅.app
bash scripts/run-tests.sh  # 跑核心逻辑测试
open dist/隐阅.app
```

构建完成把 `dist/隐阅.app` 拖进「应用程序」即可。卸载：`bash scripts/uninstall.sh`。

## 使用

- 启动后菜单栏会出现一本小书图标（没有 Dock 图标，`LSUIElement`）。
- 首次启动自动导入内置示例小说《三点半书肆》（8 章，约 2100 字）方便开箱试读；可以在菜单「书籍 → 导入 TXT…」里导入自己的小说。
- **菜单栏图标左键** = 主菜单；**悬浮窗右键**也能打开同一份主菜单。
- 悬浮窗：拖动移动；**单击下一页**（可在设置关闭）；滚轮不处理；窗口会记住位置。
- 关闭 / 退出：主菜单最下面的「退出隐阅」。卸载用 `bash scripts/uninstall.sh`。

### 默认快捷键

| 动作 | 默认组合键 |
| --- | --- |
| 老板键（伪装屏 / 恢复） | `⌥⌘M` |
| 下一页 | `⌥⌘.` |
| 上一页 | `⌥⌘,` |
| 鼠标悬停显隐 开关 | `⌥⌘H` |
| 菜单栏小字模式 开关 | `⌥⌘L` |

在「设置 → 快捷键」里点按钮后直接按新的组合键即可录制（必须含 `⌘ / ⌥ / ⌃`，Esc 取消；被占用会自动恢复原值）。

> ⚠️ 自定义时注意：像 `⌘←` / `⌘→` 这种组合会全局抢占系统文本编辑的「行首 / 行尾」快捷键，建议用带 `⌥` 的组合。

### 主菜单

- 开启菜单栏小字时：「上一段 / 下一段（按小字显示字数）」+「上一页（悬浮窗整页） / 下一页（悬浮窗整页）」；关闭时：「上一页 / 下一页」
- 上一章 / 下一章 / **章节列表…**（可搜索的目录窗口，双击或回车跳转）
- 书籍子菜单：切换已导入的书、「导入 TXT…」、「打开书库…」
- 显示悬浮窗 / 鼠标悬停显隐 / 菜单栏小字模式（打勾开关）
- 伪装外观：纯净便签 / 代码注释 / 终端日志 / 工作文档
- 老板键行为：伪装为工作屏幕（构建日志） / 完全隐藏窗口和菜单栏文字
- 设置… / 退出隐阅

### 设置窗口（三个标签页）

- **悬浮窗**：显示悬浮窗、悬停显隐、单击翻页、字号、每页字数、窗口宽度、不透明度、悬停时的淡淡透明度、便签配色（4 个预设 + 自定义背景 / 文字颜色）、重置悬浮窗位置
- **菜单栏与伪装**：菜单栏小字开关 / 自动按菜单栏宽度显示 / 每段字数上限 / 小字字号、默认伪装外观、老板键行为
- **快捷键**：5 个全局热键的录制与恢复默认

## 目录结构

```
hidden-reader/
├── Sources/
│   ├── Core/                  纯逻辑（Foundation，无 AppKit，可单测）
│   │   ├── TextCodec.swift      编码识别（BOM/UTF-8/UTF-16/GB18030/Big5）+ 规范化
│   │   ├── ChapterParser.swift  章节标题正则 + 4000 字 fallback 分节
│   │   ├── Paginator.swift      BookLayout：按字符预算 + 句末标点自然断页
│   │   ├── LibraryStore.swift   书库 JSON 索引 + 正文 UTF-8 副本 + 进度
│   │   ├── Disguise.swift       伪装引擎：代码/日志/文档/老板屏 + 语法高亮 + 折行
│   │   ├── KeyCombo.swift       快捷键模型 + 显示符号（⌥⌘M…）
│   │   ├── AppSettings.swift    UserDefaults 设置 + 默认值 + 配色预设
│   │   └── MenuTextPager.swift  菜单栏按像素宽切片 + MenuCursor（按段推进/回退历史栈）
│   └── App/                   AppKit 界面层
│       ├── main.swift
│       ├── AppDelegate.swift              启动、全局刷新 refreshAll()、热键分发
│       ├── ReaderController.swift         阅读状态机（页/章/游标/持久化）
│       ├── FloatingPanel.swift            无边框 NSPanel + 自绘 ReaderCanvasView
│       ├── ReaderStyle.swift              配色 / 字体 / NSColor(hex:)
│       ├── MenuBarController.swift        菜单栏单状态项（图标+小字合一）+ 自检 + 菜单
│       ├── HotKeyManager.swift            Carbon 全局热键封装
│       ├── SettingsWindowController.swift 设置窗口（3 个标签）
│       ├── LibraryWindowController.swift  书库表格窗口
│       ├── ChapterWindowController.swift  可搜索章节目录
│       └── AppPaths.swift                 ~/Library/Application Support/HiddenReader
├── Tests/                    极简测试 runner（CLT 没有 XCTest）
├── Resources/sample-book.txt 内置示例小说（原创）
├── scripts/
│   ├── build.sh              编译 → 生成 icns → 组装 .app → ad-hoc 签名
│   ├── run-tests.sh          跑核心测试
│   ├── make_icon.swift       画 1024 图标
│   ├── render_previews.swift 离屏渲染 docs/previews/*.png
│   └── uninstall.sh          卸载（App / 数据 / 偏好设置）
├── docs/previews/            5 张效果图
├── build/                   构建中间产物（可删）
└── dist/隐阅.app             构建好的成品（arm64，约 960 KB）
```

## 构建与测试

环境：macOS 13+，**Command Line Tools**（带 `swiftc`）即可，不需要 Xcode / SwiftPM 工程文件。

```bash
cd hidden-reader
bash scripts/build.sh        # → dist/隐阅.app（swiftc -O + iconutil + codesign --sign -）
bash scripts/run-tests.sh    # 10898 项断言：编码 / 章节 / 分页 / 书库 / 伪装 / 快捷键 / 设置 / 菜单栏按宽切分
```

> 这台机器的 CLT 里 SwiftPM 的 `PackageDescription` 链接损坏（`swift build` 报 undefined symbols），
> 且没有 XCTest.framework，所以构建脚本直接用 `swiftc` 把 `Sources/Core/*.swift Sources/App/*.swift`
> 一起编译，测试用自带的极简 runner（`Tests/main.swift` 的 `check/expectEqual`）。换一台标准
> Xcode 环境可以无缝改成 SwiftPM target。

开发 / 测试用的环境变量（正常使用不用管）：

| 变量 | 作用 |
| --- | --- |
| `HIDDENREADER_HOME` | 把数据目录指到别处（不影响正式书库） |
| `HIDDENREADER_SUITE` | 换一个 UserDefaults suite |
| `HIDDENREADER_NO_HOTKEYS=1` | 不注册全局热键（测试实例与正式实例并存时用） |
| `HIDDENREADER_TEST_OPEN=settings\|library\|chapters` | 启动后自动打开对应窗口 |
| `HIDDENREADER_TEST_TAB=0\|1\|2` | 设置窗口默认标签页 |
| `HIDDENREADER_TEST_BOSS=1` | 启动即处于老板屏状态 |

## 数据位置

- 书库索引 / 进度：`~/Library/Application Support/HiddenReader/library.json`
- 书库正文副本：`~/Library/Application Support/HiddenReader/books/<uuid>.txt`
- 热键注册诊断：`~/Library/Application Support/HiddenReader/hotkey-status.txt`
- 设置：`~/Library/Preferences/com.moyu.hiddenreader.plist`（UserDefaults suite `com.moyu.hiddenreader`）
- 卸载：`bash scripts/uninstall.sh`（或手动删 `/Applications/隐阅.app` + 上面两个目录 + `defaults delete com.moyu.hiddenreader`）

## 设计说明 & 已知限制

- **分页**：按「每页字数」预算（默认 130 字）切页，在预算后半段向左找 `。！？…；\n` 等句末标点作为自然断点（找不到就硬切）。页边界是游标位置的确定性函数，因此字号 / 宽度 / 每页字数变了也能通过字符游标回到原来的阅读位置；文字不会丢、不会重复（测试覆盖）。这是字符分页而不是像素排版分页，极端字号下可能多一行折行。
- **章节识别**：行首匹配「第 N 章/节/回/卷/部/集/篇」「序章/楔子/番外」「Chapter N」「卷 N」等，行长度 ≤ 48 字且不以句末标点结尾。误判 / 漏判可改用「章节列表」手动找；无标题的书按 4000 字左右在换行处分节。
- **悬浮窗**：无边框 `NSPanel`（`.nonactivatingPanel`），`level = .floating`，`collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]`，所以全屏 / 切换 Space 也能看到，并且点击不会抢走当前 App 的焦点。拖动时会限制在屏幕可见范围内（防止拖丢）。高度随内容自适应（保持上边缘不动），宽度由设置决定。
- **悬停显隐**：用 `NSTrackingArea(.activeAlways)` 检测鼠标进出，窗口 alpha 从 0.05 动画到设定不透明度；老板屏 / 老板键隐藏不受悬停影响。
- **全局热键**：`RegisterEventHotKey` 成功即无辅助功能权限；若组合被占用会注册失败，`hotkey-status.txt` 里能看到，设置窗口录制时会提示并恢复原值。
- **菜单栏小字（按菜单栏优化）**：
  - **同一个 `NSStatusItem` 内 `imagePosition = .imageLeft` 同时放图标与文字**：不把图标和文字拆成两个 item（拆开会先/后排在别的图标两边，被夹击挤压甚至整块隐藏）。
  - **按像素宽度切分（`MenuTextPager`）**：每段用字体 `size(withAttributes:)` 逐字测量宽度，累加到接近安全像素宽（约屏宽 22%，上限 ~410pt 文字宽）或「每段字数上限」（默认 40）为止；空白折叠为单个空格。不用省略号占位——**显示出的每一个字都是原文**。
  - **翻页粒度 = 显示字数（`MenuCursor`）**：菜单栏左键、主菜单「上一段 / 下一段」、翻页快捷键（`nextPage` / `previousPage`）都推进 `MenuCursor`：前进到刚显示那段的末尾（`nextOffset`），回退用历史位置栈精确回到上一次看到的段起点。显示 37 字就翻 37 字，绝不跳去 130 字外的下一页。阅读进度精确保存在 `book.cursor`（按精确字符偏移，不做页首对齐）。
  - **防系统隐藏自愈**：macOS 菜单栏空间不足时会**直接把过宽的状态项整块隐藏**（无省略号提示）。程序利用 `button.window.occlusionState.contains(.visible)` 延迟自检，发现被隐藏时把像素宽度上限收窄 15% 并重切当前段（**游标不动、字一个不丢**），直到稳定可见；字号 / 字数上限改动时重置学习值重新自适应。
  - 想按悬浮窗整页翻页时，用主菜单里的「上一页（悬浮窗整页） / 下一页（悬浮窗整页）」，或直接点悬浮窗。
- **老板键**：`disguiseScreen`（默认，显示随机假构建日志 + 菜单栏假 CPU/MEM 文字）或 `hideCompletely`（隐藏悬浮窗和菜单栏文字，托盘图标还在）。
- **构建目标**：`build.sh` 默认 `-target arm64-apple-macos13.0`（本机 Apple Silicon）。Intel 机器把 `-target` 改成 `x86_64-apple-macos13.0` 即可。
- 应用是 ad-hoc 签名（`codesign --sign -`），首次从「应用程序」双击如被 Gatekeeper 拦，右键打开即可。
- 示例小说为原创文本，仅作演示；自己导入的小说版权自负。本项目与 Thief 无关联，只是替代思路。

## 技术栈

Swift 5 语言模式 / AppKit / Carbon HIToolbox（热键）/ Foundation（编码、JSON）/ iconutil + sips（图标）/ 纯 `swiftc` 构建。无任何第三方依赖。

## 参与贡献

欢迎 Issue / PR！开始之前请先看 [CONTRIBUTING.md](CONTRIBUTING.md)，本项目遵循 [Contributor Covenant 行为准则](CODE_OF_CONDUCT.md)。

最需要帮忙的方向：

- 更多伪装模板（不同语言的注释风格、`kubectl` 日志、CI 输出、Excel/Word 味道的文档）
- Intel Mac / 更早 macOS 版本的兼容验证
- 排版细节（竖排、双栏、字体间距）
- 新的 TXT 编码样本（尤其是少见编码），用来加强自动识别

## 已知限制

- 只支持 **TXT**，暂不支持 EPUB / MOBI。
- 预编译包只提供 **arm64**（Apple Silicon）；Intel Mac 请按上面的「方式二」自行把 `-target` 改成 `x86_64-apple-macos13.0` 构建。
- 全局热键基于 Carbon，若与其它 App 冲突会注册失败，设置窗口会提示并回退原值。
- 本项目仅供个人摸鱼消遣，请遵守你所在公司的规章制度；示例小说为原创文本，导入的小说版权自负。

## 许可证

[MIT](LICENSE) © 2026 SFwiththewind
