# Changelog

All notable changes to this project are documented here. Versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added
- CI scenario: Windows user folder with Cyrillic letters and a space (`C:\Users\Иван Тест`). Installation and `claude --version` work; the script only warns.

## [1.0.0] - 2026-12-31

### Added
- `install.sh`: one installer for macOS, Linux and WSL. `mac.sh` stays and forwards to it, so old links keep working.
- `--check` / `-Check`: diagnose only, change nothing.
- `--report` / `-Report`: print a short support report without keys, passwords or home folder paths.
- English and Russian messages, picked from the system language; `--lang` / `-Lang` and `CLAUDE_INSTALL_LANG` to override.
- Windows options through environment variables (`CLAUDE_INSTALL_MODE`) so they work with `irm | iex`.
- New checks: free disk space, proxy, HTTPS interception by the network or an antivirus, HTTP 403/451 from the Claude server (country not supported), another copy of `claude` starting first, `ANTHROPIC_API_KEY` in the current session, old PowerShell, spaces or non-Latin letters in the Windows user folder, Windows npm inside WSL.
- On failure the script prints the report and a link to the "Installation failed" issue form instead of asking for a screenshot.
- GitHub Actions: end-to-end scenarios on clean macOS, Ubuntu and Windows (Windows PowerShell 5.1) on every push and weekly; ShellCheck and PSScriptAnalyzer.
- MIT license, English README, changelog, issue form, contributing guide.

## [0.1.0] - 2026-12-10

### Added
- First version: `mac.sh` and `windows.ps1` install Claude Code with the official installer and fix PATH, Git for Windows, PowerShell script policy, TLS 1.2, root-owned folders, an old npm copy and a conflicting `ANTHROPIC_API_KEY`. Russian guide with screenshots.

[1.0.0]: https://github.com/artemregi/claude-install/compare/v0.1.0...v1.0.0
[0.1.0]: https://github.com/artemregi/claude-install/releases/tag/v0.1.0
