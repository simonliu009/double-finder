# Project Progress

## 2026-12-05

- Intel builds now target macOS 10.15; Apple Silicon builds target macOS 11.
- Added compatibility paths for Catalina APIs and release-time checks for bundled binary deployment targets.
- Updated user and plugin developer documentation to describe architecture-specific macOS requirements.
- Replaced post-10.15.0 FileHandle and macOS 11/12-only calls with compatible fallbacks after CI exposed deployment-target availability errors.
- Added a Catalina 10.15.0-compatible FileHandle read path to the Plugin SDK sample after its SDK validation build exposed newer API calls.

## 2026-12-11

- Bundled the Swift concurrency runtime in distributable apps so Intel macOS 10.15+ and Apple Silicon macOS 11 can launch the app without a system-provided copy.
- Added release-package checks for the embedded Swift runtime and its minimum macOS deployment target.
- 增加按现有版本 tag 手动重建并发布的入口，避免移动已发布 tag。
- arm64 的 libswiftCore 未记录最低系统版本时，按 macOS 11 架构下限进行打包校验。
- 新增可关闭、记住显示状态的收藏夹第三列侧边栏，支持分组展示、跳转和添加当前目录。
- 左右面板标签栏常驻显示新建按钮，可在对应面板新建标签页。
- 更新 README 功能说明并准备发布 1.8.0。
- 增加 arm64 单架构恢复发布工作流，可复用同版本已验证的 x86_64、SDK 和 LGPL 源码包。
- arm64 hosted runner 未分配且 job 零 step 被取消时自动重试；实际打包失败不重试。

### feat

- 新增可拖动的侧栏分隔条，收藏夹和目录树宽度可在 140–420 pt 调整。
- 保存侧栏宽度设置，并纳入面板设置重置项。

## 2026-12-12

### feat

- 收藏夹侧边栏支持拖动排序收藏项和分组。

## 2026-12-13

### feat

- 空格和 ⌃Q 调用 macOS 原生 Quick Look 浮窗预览，上下键切换文件。

## 2026-12-15

### fix

- 修复 macOS 11 旧版 libarchive 创建 ZIP 时因 UTF-8 路径字段为空而闪退的问题。
