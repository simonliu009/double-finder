# Project Progress

## 2026-12-05

- Intel builds now target macOS 10.15; Apple Silicon builds target macOS 11.
- Added compatibility paths for Catalina APIs and release-time checks for bundled binary deployment targets.
- Updated user and plugin developer documentation to describe architecture-specific macOS requirements.
- Replaced post-10.15.0 FileHandle and macOS 11/12-only calls with compatible fallbacks after CI exposed deployment-target availability errors.
- Added a Catalina 10.15.0-compatible FileHandle read path to the Plugin SDK sample after its SDK validation build exposed newer API calls.
