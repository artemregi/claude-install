# Contributing

Thanks for helping beginners get Claude Code running.

## Reporting a failed installation

Run the installer with `--report` (Windows: `$env:CLAUDE_INSTALL_MODE='report'`) and open an
[Installation failed](https://github.com/artemregi/claude-install/issues/new?template=install-failed.yml) issue with the output.
The report has no keys or passwords; check it before posting anyway.

## Changing the scripts

- Every message exists in Russian and English: `m "русский" "english"` in `install.sh`, `M 'русский' 'english'` in `windows.ps1`.
- Keep the scripts safe to run many times: a step that already works must not change anything.
- In `--check` mode nothing on the machine may change.
- Never print secrets. The report only says whether a key is set.
- `windows.ps1` must stay without a BOM (a BOM breaks `irm | iex`) and must work in Windows PowerShell 5.1.
- A new check or fix needs a scenario in `tests/unix.sh` or `tests/windows.ps1`.

## Running the checks locally

```bash
shellcheck install.sh mac.sh tests/unix.sh
bash install.sh --check --lang en
```
```powershell
Invoke-ScriptAnalyzer -Path windows.ps1 -Settings ./PSScriptAnalyzerSettings.psd1
```

`tests/unix.sh` and `tests/windows.ps1` install and remove Claude Code, so run them on a throwaway machine or let GitHub Actions run them.

## Releases

Add the change to `CHANGELOG.md`, bump `VERSION` in `install.sh` and `$Version` in `windows.ps1`, tag `vX.Y.Z`.
