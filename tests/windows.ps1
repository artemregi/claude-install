# End-to-end scenarios for windows.ps1 on a clean Windows machine (GitHub Actions runner, Windows PowerShell 5.1).
# The script is run the way users run it: its text through Invoke-Expression, options through a scriptblock.
$ErrorActionPreference = 'Continue'
$script:Failed = $false
function Pass($t) { Write-Host "PASS $t" -ForegroundColor Green }
function Bad($t) { Write-Host "FAIL $t" -ForegroundColor Red; $script:Failed = $true }

$code = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot '..\windows.ps1')
$Bin = Join-Path $env:USERPROFILE '.local\bin'
$Claude = Join-Path $Bin 'claude.exe'
$env:CLAUDE_INSTALL_LANG = 'en'

function Invoke-Installer([hashtable]$Opts) {
    $sb = [scriptblock]::Create($code)
    $out = if ($Opts) { & $sb @Opts *>&1 | Out-String } else { Invoke-Expression $code *>&1 | Out-String }
    Write-Host $out
    return $out
}
function Get-UserPath { [Environment]::GetEnvironmentVariable('Path', 'User') }

# Start from a machine without Claude Code.
Remove-Item $Claude -Force -ErrorAction SilentlyContinue
[Environment]::SetEnvironmentVariable('Path', ((Get-UserPath) -split ';' | Where-Object { $_ -and $_ -ne $Bin }) -join ';', 'User')

Write-Host "== 1. -Check on a clean machine changes nothing and reports problems"
$out = Invoke-Installer @{ Check = $true }
if ($out -match 'Claude Code is not installed') { Pass 'reports missing Claude' } else { Bad "no 'not installed' message" }
if ($out -match 'problems: ') { Pass 'prints a report on problems' } else { Bad 'no report' }
if (-not (Test-Path $Claude)) { Pass 'nothing installed' } else { Bad '-Check installed something' }
if (((Get-UserPath) -split ';') -notcontains $Bin) { Pass 'PATH untouched' } else { Bad '-Check changed PATH' }

Write-Host "== 2. old copy from npm"
npm install -g '@anthropic-ai/claude-code' *> $null
npm ls -g --depth=0 '@anthropic-ai/claude-code' *> $null
if ($LASTEXITCODE -eq 0) { Pass 'npm copy installed' } else { Bad 'could not install npm copy' }

Write-Host "== 3. first install (irm | iex style)"
$out = Invoke-Installer
if ($out -match 'Done\.') { Pass 'finished with Done.' } else { Bad 'did not finish' }
$v = & $Claude --version 2>$null
if ($LASTEXITCODE -eq 0 -and $v) { Pass "claude runs: $v" } else { Bad 'claude does not run' }
npm ls -g --depth=0 '@anthropic-ai/claude-code' *> $null
if ($LASTEXITCODE -ne 0) { Pass 'npm copy removed' } else { Bad 'npm copy still there' }
if (((Get-UserPath) -split ';') -contains $Bin) { Pass 'user PATH has .local\bin' } else { Bad 'user PATH missing .local\bin' }
if ([Environment]::GetEnvironmentVariable('CLAUDE_CODE_GIT_BASH_PATH', 'User')) { Pass 'CLAUDE_CODE_GIT_BASH_PATH set' } else { Bad 'CLAUDE_CODE_GIT_BASH_PATH not set' }

Write-Host "== 4. second run is idempotent"
$out = Invoke-Installer
if ($out -match 'already installed') { Pass 'keeps existing install' } else { Bad 'rerun reinstalled' }
if ((((Get-UserPath) -split ';') | Where-Object { $_ -eq $Bin }).Count -eq 1) { Pass 'PATH entry not duplicated' } else { Bad 'PATH entry duplicated' }

Write-Host "== 5. broken PATH gets repaired"
[Environment]::SetEnvironmentVariable('Path', ((Get-UserPath) -split ';' | Where-Object { $_ -and $_ -ne $Bin }) -join ';', 'User')
$out = Invoke-Installer @{ Check = $true }
if ($out -match 'not in PATH') { Pass '-Check sees broken PATH' } else { Bad '-Check missed broken PATH' }
$out = Invoke-Installer
if (((Get-UserPath) -split ';') -contains $Bin) { Pass 'PATH repaired' } else { Bad 'PATH not repaired' }

Write-Host "== 6. report has no secrets"
$env:ANTHROPIC_API_KEY = 'sk-ant-test-SECRET-123'
$out = Invoke-Installer @{ Report = $true }
Remove-Item Env:ANTHROPIC_API_KEY
if ($out -notmatch 'SECRET-123') { Pass 'API key not printed' } else { Bad 'report leaked the API key' }
if ($out -match 'ANTHROPIC_API_KEY: set') { Pass 'key presence reported' } else { Bad 'key presence not reported' }
if ($out -match 'problems: none') { Pass 'no problems after install' } else { Bad 'report shows problems' }

Write-Host "== 7. environment variable mode and Russian"
$env:CLAUDE_INSTALL_MODE = 'check'; $env:CLAUDE_INSTALL_LANG = 'ru'
$out = Invoke-Expression $code *>&1 | Out-String
Remove-Item Env:CLAUDE_INSTALL_MODE; $env:CLAUDE_INSTALL_LANG = 'en'
# "Vsyo v poryadke" in Cyrillic: this file stays ASCII so Windows PowerShell 5.1 reads it correctly.
if ($out -match '\u0412\u0441\u0451 \u0432 \u043f\u043e\u0440\u044f\u0434\u043a\u0435') { Pass 'Russian check output' } else { Write-Host $out; Bad 'no Russian check output' }

if ($script:Failed) { exit 1 } else { exit 0 }
