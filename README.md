# claude-install

**English** · [Русский](README.ru.md)

[![test](https://github.com/artemregi/claude-install/actions/workflows/test.yml/badge.svg)](https://github.com/artemregi/claude-install/actions/workflows/test.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

One command that installs [Claude Code](https://docs.anthropic.com/en/docs/claude-code) and repairs the things that usually break on real machines. Built for people who have never opened a terminal: small business owners, bloggers, students.

![claude-install --check](img/demo.gif)

## Install

**macOS, Linux, WSL** (Terminal):
```bash
curl -fsSL https://raw.githubusercontent.com/artemregi/claude-install/main/install.sh | bash
```

**Windows 10/11** (PowerShell, not Command Prompt):
```powershell
irm https://raw.githubusercontent.com/artemregi/claude-install/main/windows.ps1 | iex
```

Then close the window, open it again and type `claude`.

You need a Claude Pro or Max subscription (Claude Code does not work on the free plan) and a country where [Claude is available](https://www.anthropic.com/supported-countries).

## Why not just the official installer?

The installer used here *is* the official one (`claude.ai/install.sh` / `install.ps1`). What this project adds is everything around it that beginners get stuck on:

| Checks and fixes | macOS | Linux / WSL | Windows |
|---|:-:|:-:|:-:|
| Free disk space | ✅ | ✅ | ✅ |
| Access to the Claude server: tells apart "no internet", "country not supported (403)", "network intercepts HTTPS", proxy | ✅ | ✅ | ✅ |
| Installs Claude Code with the official installer, retries once | ✅ | ✅ | ✅ |
| Already installed: checks that it starts, updates it, reinstalls a broken binary | ✅ | ✅ | ✅ |
| Adds `claude` to `PATH` (`.zshrc`, `.bash_profile`, `.bashrc`, user `Path`) | ✅ | ✅ | ✅ |
| Removes an old npm copy that shadows the native one | ✅ | ✅ | ✅ |
| Warns when another copy of `claude` starts first | ✅ | ✅ | ✅ |
| Warns when `ANTHROPIC_API_KEY` overrides the subscription ("Invalid API key") | ✅ | ✅ | ✅ |
| Fixes folders owned by root after an install with `sudo` (EACCES) | ✅ | ✅ | |
| Installs Git for Windows per user, no admin, sets `CLAUDE_CODE_GIT_BASH_PATH` | | | ✅ |
| Allows scripts in PowerShell ("running scripts is disabled") | | | ✅ |
| Enables TLS 1.2 on old PowerShell ("could not create SSL/TLS secure channel") | | | ✅ |
| Detects claude.exe removed by an antivirus | | | ✅ |
| Warns about spaces or non-Latin letters in the user folder path | | | ✅ |
| Warns about Windows npm leaking into WSL and working in `/mnt/c` | | ✅ | |

Safe to run again and again: what works is left alone. Messages are in English or Russian, picked from the system language.

## Check only, and a report for support

Nothing is changed; the script shows what is broken and prints a short report. The report contains no keys, passwords or home folder paths, so it is safe to paste into a chat or an issue.

```bash
curl -fsSL https://raw.githubusercontent.com/artemregi/claude-install/main/install.sh | bash -s -- --report
```
```powershell
$env:CLAUDE_INSTALL_MODE='report'; irm https://raw.githubusercontent.com/artemregi/claude-install/main/windows.ps1 | iex
```

```
----- claude-install report -----
claude-install 1.0.0 | mode: check | lang: en
os: macOS 26.3.1 | arch: arm64 | shell: zsh
disk free: 11398 MB | proxy: no
network: ok | latest: 2.1.358 | http: 200 | curl: 0
claude: 2.1.358 (Claude Code) | first in PATH: ~/.local/bin/claude
npm copy: no | shell config: .zshrc=yes .bash_profile=yes
ANTHROPIC_API_KEY: not set
problems: none
---------------------------------
```

| Option | macOS / Linux (`bash -s -- …`) | Windows |
|---|---|---|
| Only diagnose | `--check` | `-Check` or `$env:CLAUDE_INSTALL_MODE='check'` |
| Diagnose and print a report | `--report` | `-Report` or `$env:CLAUDE_INSTALL_MODE='report'` |
| Language | `--lang en` / `--lang ru` | `-Lang en` or `$env:CLAUDE_INSTALL_LANG='en'` |

On Windows, options other than environment variables need the scriptblock form:
```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/artemregi/claude-install/main/windows.ps1))) -Check -Lang en
```

Installation failed? Open an [Installation failed issue](https://github.com/artemregi/claude-install/issues/new?template=install-failed.yml) and paste the report.

## Tested on every change

[GitHub Actions](.github/workflows/test.yml) runs the installer on clean macOS, Ubuntu and Windows (Windows PowerShell 5.1) machines on every push and every Monday, so a new Claude Code release that breaks installation shows up within a week. Scenarios:

1. `--check` on a clean machine reports problems and changes nothing
2. First install over an old npm copy: Claude runs, npm copy removed, `PATH` set
3. Second run: nothing reinstalled, `PATH` not duplicated
4. Broken `PATH` is detected by `--check` and repaired; a fresh shell finds `claude`
5. Broken binary is reinstalled (macOS, Linux)
6. The report never contains the API key or the home folder
7. Russian output

Scripts are linted with [ShellCheck](https://www.shellcheck.net/) and [PSScriptAnalyzer](https://github.com/PowerShell/PSScriptAnalyzer).

## First launch

1. Type `claude` and press Enter.
2. "Choose the text style": press Enter.
3. "Select login method": **1. Claude account with subscription**, Enter. Sign in in the browser and click **Authorize**.
4. "Accessing workspace": the cursor starts on **No, exit**. Press **↓** to **Yes, I trust this folder**, then Enter. This is where most beginners get stuck: Enter right away closes Claude.

Screenshots of every step are in the [Russian guide](README.ru.md#шаг-2-первый-запуск-и-вход--5-минут).

## Common errors

| Error | What to do |
|---|---|
| `command not found: claude` / `'claude' is not recognized` | Run the install command again, then fully close the terminal (Cmd + Q on Mac) and open it again |
| `Claude Code on Windows requires git-bash` | Run the command: it installs Git and tells Claude where it is |
| `running scripts is disabled on this system` | Run the command, or `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force` |
| `403`, `not available in your region`, server does not respond | Claude is not available in your country or the network blocks it. Try another network |
| `EACCES`, `permission denied` (Mac) | Run the command: it asks for your Mac password and fixes folder owners |
| `Invalid API key · Please run /login` | `ANTHROPIC_API_KEY` overrides your subscription; the command shows where it is set |
| Antivirus removed `claude.exe` | Add `%USERPROFILE%\.local\bin` to the antivirus exclusions and run the command |

More errors with explanations: [Russian guide](README.ru.md#если-что-то-не-работает).

## Uninstall

```bash
rm -rf ~/.local/bin/claude ~/.local/share/claude ~/.claude ~/.claude.json
```
```powershell
Remove-Item -Recurse -Force "$env:USERPROFILE\.local\bin\claude.exe", "$env:USERPROFILE\.local\share\claude", "$env:USERPROFILE\.claude", "$env:USERPROFILE\.claude.json" -ErrorAction SilentlyContinue
```

## Contributing

Found a machine where it fails? Open an issue with the `--report` output. Pull requests that add a new check need a test scenario in [`tests/`](tests). See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE). Not affiliated with Anthropic. Claude and Claude Code are trademarks of Anthropic.
