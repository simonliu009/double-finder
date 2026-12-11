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
