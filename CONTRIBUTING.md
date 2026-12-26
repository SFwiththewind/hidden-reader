# 参与贡献 · Contributing to HiddenReader

感谢你愿意花时间改进这个项目！下面是让 PR 顺利合并的几个要点。

## 先开 Issue 再动手

- **Bug / 功能想法**：先开 [Issue](https://github.com/SFwiththewind/hidden-reader/issues/new/choose) 描述清楚，避免重复劳动。
- **小的修正**（错别字、注释、文档）可以直接提 PR，不必先开 Issue。

## 开发环境

- macOS 13 或更新版本
- **Command Line Tools** 即可（`xcode-select --install`）。本项目用纯 `swiftc` 构建，不需要 Xcode 工程或 SwiftPM
- 不需要安装任何第三方依赖

```bash
git clone https://github.com/SFwiththewind/hidden-reader.git
cd hidden-reader
bash scripts/run-tests.sh   # 先跑一遍，确认基线是绿的
bash scripts/build.sh      # 产出 dist/隐阅.app
```

## 代码约定

- `Sources/Core/` 放**纯逻辑**（只用 Foundation，禁止 import AppKit），这样能被测试覆盖；UI 相关一律放 `Sources/App/`。
- 新增核心逻辑必须补测试到 `Tests/CoreTests.swift`（用项目自带的极简 runner：`suite` / `check` / `expectEqual`）。测试数量目前约 1 万条断言，跑一遍只需几秒。
- 提交前请确保：
  ```bash
  bash scripts/run-tests.sh   # 0 failed
  bash scripts/build.sh       # 无 error、无新增 warning
  ```
- 保持「无第三方依赖」：这是本项目的核心卖点之一，请勿引入 SwiftPM/CocoaPods 依赖。
- 文案与注释用中文或英文都可以，但**代码标识符用英文**。
- 不要提交 `build/`、`dist/`（已在 `.gitignore` 中）。

## 提交信息

采用 [Conventional Commits](https://www.conventionalcommits.org/) 风格，一行说清「改了什么」：

```
feat: 新增 kubectl 日志伪装模板
fix: 修复菜单栏小字在 4K 屏上被系统隐藏
docs: 更新 README 的构建说明
test: 补充 Big5 编码样本
chore: 升级 CI runner
```

## PR 检查清单

- [ ] `bash scripts/run-tests.sh` 全部通过
- [ ] `bash scripts/build.sh` 构建成功
- [ ] 新增/修改的行为有测试覆盖
- [ ] 没有引入第三方依赖、没有提交构建产物
- [ ] 描述里写清楚**动机**和**验证方式**（最好附截图）

## 关于「摸鱼」这件事

本项目的定位是让阅读这件事在不打扰工作的前提下更轻松一点。**请不要**提交用于规避公司监控、窃取数据或其它违规用途的功能；这类 PR 会被拒绝。使用者请自行遵守所在公司的规章制度与当地法律。
