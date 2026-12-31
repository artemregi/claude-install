# Does a user folder with Cyrillic letters and a space break installation?
# The runner user cannot be renamed, so the installer runs with USERPROFILE/HOME pointing to such a folder:
# the installer, Claude Code and its config all live under USERPROFILE.
$ErrorActionPreference = 'Continue'
$name = 'C:\Users\' + [string]::new([char[]](0x0418, 0x0432, 0x0430, 0x043D)) + ' ' + [string]::new([char[]](0x0422, 0x0435, 0x0441, 0x0442))   # "Ivan Test" in Cyrillic
New-Item -ItemType Directory -Force -Path $name | Out-Null
$env:USERPROFILE = $name; $env:HOME = $name
$env:CLAUDE_INSTALL_LANG = 'en'
Write-Host "USERPROFILE = $env:USERPROFILE"
$code = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot '..\windows.ps1')
$out = Invoke-Expression $code *>&1 | Out-String
Write-Host $out
$claude = Join-Path $name '.local\bin\claude.exe'
$failed = $false
if ($out -match 'spaces or non-Latin letters') { Write-Host 'PASS warns about the path' } else { Write-Host 'FAIL no path warning'; $failed = $true }
$v = & $claude --version 2>$null
if ($LASTEXITCODE -eq 0 -and $v) { Write-Host "PASS claude runs from a Cyrillic path: $v" } else { Write-Host 'FAIL claude does not run from a Cyrillic path'; $failed = $true }
$doc = & $claude doctor 2>&1 | Out-String
Write-Host $doc
if ($failed) { exit 1 } else { exit 0 }
