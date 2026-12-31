# claude-install: install and repair Claude Code on Windows with one command.
# Установка и починка Claude Code на Windows одной командой.
#
#   irm https://raw.githubusercontent.com/artemregi/claude-install/main/windows.ps1 | iex
#
# Options:
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/artemregi/claude-install/main/windows.ps1))) -Check
#   -Check     only diagnose, change nothing
#   -Report    diagnose and print a short report to send to support (no secrets)
#   -Lang ru|en
# The same via environment variables: $env:CLAUDE_INSTALL_MODE = 'check' or 'report', $env:CLAUDE_INSTALL_LANG = 'en'.
#
# Safe to run any number of times: what works is left alone, what is broken gets fixed.
param([switch]$Check, [switch]$Report, [string]$Lang = '')

& {
    param([bool]$CheckOpt, [bool]$ReportOpt, [string]$LangOpt)
    $ErrorActionPreference = 'Continue'
    $ProgressPreference = 'SilentlyContinue'
    # Old PowerShell does not enable TLS 1.2 by default: "could not create SSL/TLS secure channel".
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { $null = $_ }

    $Version = '1.0.0'
    $RepoUrl = 'https://github.com/artemregi/claude-install'
    $envMode = "$env:CLAUDE_INSTALL_MODE".ToLower()
    $Mode = if ($CheckOpt -or $ReportOpt -or $envMode -in @('check', 'report')) { 'check' } else { 'install' }
    $script:WantReport = $ReportOpt -or $envMode -eq 'report'

    # ---------- language ----------
    $L = if ($LangOpt) { $LangOpt } elseif ($env:CLAUDE_INSTALL_LANG) { $env:CLAUDE_INSTALL_LANG } else {
        $c = (Get-UICulture).TwoLetterISOLanguageName
        if ($c -in @('ru', 'uk', 'be', 'kk', 'ky', 'uz')) { 'ru' } else { 'en' }
    }
    if ($L -ne 'ru') { $L = 'en' }
    function M($ru, $en) { if ($L -eq 'ru') { $ru } else { $en } }

    $script:Problems = @()
    $script:Warns = @()
    function Step($t) { Write-Host ""; Write-Host $t -ForegroundColor White }
    function Ok($t) { Write-Host "  [OK] $t" -ForegroundColor Green }
    function Warn($t) { Write-Host "  [!]  $t" -ForegroundColor Yellow; $script:Warns += $t }
    function Fail($t) { Write-Host "  [X]  $t" -ForegroundColor Red; $script:Problems += $t }
    function Say($t) { Write-Host "       $t" }

    $Bin = Join-Path $env:USERPROFILE '.local\bin'
    $Claude = Join-Path $Bin 'claude.exe'
    $info = @{ os = '?'; disk = '?'; proxy = 'no'; net = '?'; latest = '?'; npm = 'no'; path = '?'; key = 'not set'; git = '?'; profile = 'ok' }

    function Sync-SessionPath {
        $m = [Environment]::GetEnvironmentVariable('Path', 'Machine')
        $u = [Environment]::GetEnvironmentVariable('Path', 'User')
        $env:Path = "$Bin;$m;$u"
    }

    function Get-ClaudeVersion {
        if (-not (Test-Path $Claude)) { return $null }
        try {
            $v = & $Claude --version 2>$null
            if ($LASTEXITCODE -eq 0 -and $v) { return ($v | Select-Object -First 1) }
        } catch { $null = $_ }
        return $null
    }

    function Find-GitBash {
        $c = @(
            "$env:ProgramFiles\Git\bin\bash.exe",
            "${env:ProgramFiles(x86)}\Git\bin\bash.exe",
            "$env:LOCALAPPDATA\Programs\Git\bin\bash.exe"
        )
        $g = Get-Command git.exe -ErrorAction SilentlyContinue
        if ($g) { $c += Join-Path (Split-Path (Split-Path $g.Source)) 'bin\bash.exe' }
        foreach ($p in $c) { if ($p -and (Test-Path $p)) { return $p } }
        return $null
    }

    function Hide-Home($s) { "$s".Replace($env:USERPROFILE, '~') }

    function Write-Report {
        $first = Get-Command claude -ErrorAction SilentlyContinue | Select-Object -First 1
        Write-Host ""
        Write-Host "----- claude-install report -----"
        Write-Host "claude-install $Version | mode: $Mode | lang: $L"
        Write-Host "os: $($info.os) | powershell: $($PSVersionTable.PSVersion) | user profile: $($info.profile)"
        Write-Host "disk free: $($info.disk) MB | proxy: $($info.proxy)"
        Write-Host "network: $($info.net) | latest: $($info.latest)"
        Write-Host "claude: $(Get-ClaudeVersion) | first in PATH: $(if ($first) { Hide-Home $first.Source } else { 'none' })"
        Write-Host "git bash: $(Hide-Home $info.git) | npm copy: $($info.npm) | user PATH: $($info.path)"
        Write-Host "ANTHROPIC_API_KEY: $($info.key)"
        if ($script:Problems.Count) { Write-Host "problems: $(Hide-Home ($script:Problems -join '; '))" } else { Write-Host "problems: none" }
        if ($script:Warns.Count) { Write-Host "warnings: $(Hide-Home ($script:Warns -join '; '))" }
        Write-Host "---------------------------------"
    }

    function Complete-Run {
        Write-Host ""
        if (-not $script:Problems.Count) {
            if ($Mode -eq 'install') {
                Write-Host (M 'Готово.' 'Done.') -ForegroundColor Green
                Write-Host (M '1. Закрой это окно: крестик в углу.' '1. Close this window: the X in the corner.')
                Write-Host (M '2. Открой PowerShell заново: Пуск, набери PowerShell, Enter.' '2. Open PowerShell again: Start, type PowerShell, Enter.')
                Write-Host (M '3. Набери claude и нажми Enter.' '3. Type claude and press Enter.')
            } else {
                Write-Host (M 'Всё в порядке.' 'Everything is fine.') -ForegroundColor Green
            }
        } else {
            Write-Host (M 'Есть проблемы.' 'There are problems.') -ForegroundColor Red
            if ($Mode -eq 'check' -and -not $script:WantReport) { Say (M 'Чтобы всё починить, запусти команду без -Check.' 'To fix everything, run the command without -Check.') }
            $script:WantReport = $true
            Say (M 'Скопируй отчёт ниже целиком и пришли тому, кто помогает с установкой, или создай issue:' 'Copy the whole report below and send it to whoever helps you, or open an issue:')
            Say "$RepoUrl/issues/new?template=install-failed.yml"
        }
        if ($script:WantReport) { Write-Report }
        Write-Host ""
    }

    if ($Mode -eq 'check') { Write-Host (M 'Режим проверки: ничего не меняю.' 'Check mode: nothing will be changed.') -ForegroundColor White }

    # ---------------------------------------------------------------
    Step ("1/6 " + (M 'Проверяю Windows' 'Checking Windows'))
    if (-not [Environment]::Is64BitOperatingSystem) {
        Fail (M 'Windows 32-битная. Claude Code работает только на 64-битной Windows 10 или 11.' 'Windows is 32-bit. Claude Code needs 64-bit Windows 10 or 11.')
        Complete-Run; return
    }
    $build = [Environment]::OSVersion.Version.Build
    $info.os = "Windows build $build $env:PROCESSOR_ARCHITECTURE"
    Ok ((M 'Windows, сборка' 'Windows, build') + " $build, PowerShell $($PSVersionTable.PSVersion)")
    if ($build -lt 17763) {
        Warn (M 'Windows 10 старше версии 1809: Claude Code может не запуститься. Обнови Windows через Центр обновления.' 'Windows 10 older than 1809: Claude Code may not start. Update Windows via Windows Update.')
    }
    if ($PSVersionTable.PSVersion.Major -lt 5) {
        Fail (M 'PowerShell старше 5.1. Установи Windows Management Framework 5.1 или обнови Windows.' 'PowerShell is older than 5.1. Install Windows Management Framework 5.1 or update Windows.')
        Complete-Run; return
    }
    try {
        $drive = (Split-Path -Qualifier $env:USERPROFILE).TrimEnd(':')
        $free = [math]::Floor((Get-PSDrive $drive).Free / 1MB)
        $info.disk = $free
        if ($free -lt 1024) {
            Fail ((M 'На диске свободно' 'Only') + " $free " + (M 'МБ, нужно хотя бы 1 ГБ. Освободи место и запусти команду ещё раз.' 'MB free on disk, at least 1 GB is needed. Free up space and run again.'))
            if ($Mode -eq 'install') { Complete-Run; return }
        } else {
            Ok ((M 'свободно на диске' 'free disk space') + ": $([math]::Floor($free / 1024)) GB")
        }
    } catch { $null = $_ }
    # Cyrillic letters or spaces in the user folder break some Git and Node tools on Windows.
    if ($env:USERPROFILE -match '[^\x21-\x7E\\:]') {
        $info.profile = 'non-ascii-or-space'
        Warn ((M 'В пути к папке пользователя есть пробел или не латинские буквы:' 'The user folder path contains spaces or non-Latin letters:') + " $env:USERPROFILE")
        Say (M 'Обычно Claude работает, но если будут странные ошибки путей, пришли отчёт (-Report).' 'Claude usually works, but if you get strange path errors, send a report (-Report).')
    }

    # ---------------------------------------------------------------
    Step ("2/6 " + (M 'Проверяю интернет и доступ к Claude' 'Checking internet and access to Claude'))
    try {
        $px = [Net.WebRequest]::GetSystemWebProxy().GetProxy([Uri]'https://downloads.claude.ai')
        if ($px -and $px.Host -ne 'downloads.claude.ai') { $info.proxy = 'yes'; Ok (M 'используется системный прокси' 'a system proxy is used') }
    } catch { $null = $_ }
    $latest = $null; $err = $null
    try { $latest = [string](Invoke-RestMethod -Uri 'https://downloads.claude.ai/claude-code-releases/latest' -TimeoutSec 20) } catch { $err = $_ }
    if ($latest -match '^\d+\.\d+\.\d+') {
        $info.net = 'ok'; $info.latest = $latest.Trim()
        Ok ((M 'сервер Claude отвечает, свежая версия' 'Claude server is reachable, latest version') + " $($latest.Trim())")
    } else {
        $code = $null
        try { $code = [int]$err.Exception.Response.StatusCode } catch { $null = $_ }
        $msg = "$($err.Exception.Message) $($err.Exception.InnerException.Message)"
        if ($code -in @(403, 451)) {
            $info.net = "blocked-$code"
            Fail ((M 'Сервер Claude отказал в доступе (код' 'The Claude server refused access (code') + " $code).")
            Say (M 'Обычно это значит, что Claude недоступен в твоей стране.' 'Usually this means Claude is not available in your country.')
            Say ((M 'Список стран:' 'Supported countries:') + ' https://www.anthropic.com/supported-countries')
        } elseif ($msg -match 'SSL|TLS|certificate|сертификат|trust') {
            $info.net = 'ssl'
            Fail (M 'Сеть подменяет защищённое соединение с Claude.' 'The network intercepts the secure connection to Claude.')
            Say (M 'Так делают рабочие и школьные сети, а ещё антивирусы с «проверкой HTTPS».' 'Work and school networks do this, as do antivirus apps with "HTTPS scanning".')
            Say (M 'Попробуй другую сеть (раздай интернет с телефона) или выключи проверку HTTPS в антивирусе.' 'Try another network (phone hotspot) or turn off HTTPS scanning in your antivirus.')
        } else {
            $net = $false
            try { Invoke-WebRequest -Uri 'https://www.google.com' -UseBasicParsing -TimeoutSec 15 | Out-Null; $net = $true } catch { $null = $_ }
            if ($net) {
                $info.net = 'unreachable'
                Fail (M 'Интернет есть, но сервер Claude не отвечает.' 'Internet works, but the Claude server does not respond.')
                Say (M 'Так бывает, если Claude недоступен в твоей стране или сеть его блокирует (рабочий, школьный Wi-Fi).' 'This happens if Claude is not available in your country or the network blocks it (work, school Wi-Fi).')
                Say ((M 'Список стран:' 'Supported countries:') + ' https://www.anthropic.com/supported-countries')
                Say (M 'Попробуй другую сеть, например раздать интернет с телефона, и запусти команду ещё раз.' 'Try another network, for example a phone hotspot, and run the command again.')
            } else {
                $info.net = 'offline'
                Fail (M 'Нет интернета. Проверь подключение и запусти команду ещё раз.' 'No internet. Check the connection and run the command again.')
            }
        }
        if ($Mode -eq 'install') { Complete-Run; return }
    }

    # ---------------------------------------------------------------
    Step ("3/6 " + (M 'Проверяю Git (Claude на Windows без него не работает)' 'Checking Git (Claude on Windows needs it)'))
    $bash = Find-GitBash
    if (-not $bash -and $Mode -eq 'install') {
        Say (M 'Git не найден, ставлю. Это 1-3 минуты.' 'Git not found, installing. This takes 1-3 minutes.')
        # First straight from GitHub for this user only: no admin rights, no winget.
        try {
            $rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/git-for-windows/git/releases/latest' -TimeoutSec 30
            $pat = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { '^Git-[\d.]+-arm64\.exe$' } else { '^Git-[\d.]+-64-bit\.exe$' }
            $asset = $rel.assets | Where-Object { $_.name -match $pat } | Select-Object -First 1
            if ($asset) {
                $exe = Join-Path $env:TEMP $asset.name
                Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $exe -UseBasicParsing
                Start-Process -FilePath $exe -ArgumentList '/VERYSILENT', '/NORESTART', '/NOCANCEL', '/SP-', '/SUPPRESSMSGBOXES', '/CURRENTUSER' -Wait
                Remove-Item $exe -Force -ErrorAction SilentlyContinue
            }
        } catch { $null = $_ }
        $bash = Find-GitBash
        if (-not $bash -and (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
            Say (M 'Пробую через winget. Если Windows спросит разрешение, нажми «Да».' 'Trying winget. If Windows asks for permission, click "Yes".')
            winget install --id Git.Git -e --source winget --silent --accept-package-agreements --accept-source-agreements | Out-Null
            Sync-SessionPath
            $bash = Find-GitBash
        }
    }
    if ($bash) {
        $info.git = $bash
        if ($Mode -eq 'install') {
            # Claude looks for Git itself but does not always find it. Setting the path fixes "requires git-bash".
            [Environment]::SetEnvironmentVariable('CLAUDE_CODE_GIT_BASH_PATH', $bash, 'User')
            $env:CLAUDE_CODE_GIT_BASH_PATH = $bash
        }
        Ok ((M 'Git есть' 'Git found') + ": $bash")
    } else {
        $info.git = 'none'
        Fail (M 'Git не найден. Скачай его вручную: https://git-scm.com/download/win' 'Git not found. Download it manually: https://git-scm.com/download/win')
        Say (M 'Установщик: везде жми Next. Потом запусти эту команду ещё раз.' 'In the installer click Next everywhere. Then run this command again.')
    }

    # ---------------------------------------------------------------
    Step ("4/6 " + (M 'Проверяю разрешение запуска команд в PowerShell' 'Checking the PowerShell script policy'))
    # Without it old claude and npm versions fail with "running scripts is disabled on this system".
    $pol = Get-ExecutionPolicy
    if ($pol -notin @('Restricted', 'AllSigned', 'Undefined')) {
        Ok ((M 'уже разрешено' 'already allowed') + " ($pol)")
    } elseif ($Mode -eq 'check') {
        Warn ((M 'запуск сценариев запрещён' 'running scripts is disabled') + " ($pol)")
    } else {
        try {
            Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force -ErrorAction Stop
            Ok ((M 'разрешено (было' 'allowed (was') + " $pol)")
        } catch {
            Warn (M 'не получилось поменять настройку: ею управляет администратор компьютера. Обычно это не мешает.' 'could not change the setting: it is managed by an administrator. Usually this is not a problem.')
        }
    }

    # ---------------------------------------------------------------
    if ($Mode -eq 'check') { Step ("5/6 " + (M 'Проверяю Claude Code' 'Checking Claude Code')) } else { Step ("5/6 " + (M 'Устанавливаю Claude Code' 'Installing Claude Code')) }
    $v = Get-ClaudeVersion
    if ($v) {
        Ok ((M 'уже установлен' 'already installed') + ": $v")
        if ($Mode -eq 'install') {
            try { & $Claude update *> $null } catch { $null = $_ }
            $v2 = Get-ClaudeVersion
            if ($v2) { Ok ((M 'обновления проверены' 'updates checked') + ": $v2") }
        }
    } elseif ($Mode -eq 'check') {
        if (Test-Path $Claude) { Fail (M 'Claude Code установлен, но не запускается' 'Claude Code is installed but does not start') }
        else { Fail (M 'Claude Code не установлен' 'Claude Code is not installed') }
    } else {
        if (Test-Path $Claude) {
            Warn (M 'старая установка не запускается, ставлю заново' 'the old installation does not start, reinstalling')
            Remove-Item $Claude -Force -ErrorAction SilentlyContinue
        }
        $tmp = Join-Path $env:TEMP 'claude-install.ps1'
        for ($try = 1; $try -le 2; $try++) {
            try {
                Invoke-WebRequest -Uri 'https://claude.ai/install.ps1' -OutFile $tmp -UseBasicParsing
                # In a separate process: if the installer crashes, this window stays open.
                powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; & (Join-Path `$env:TEMP 'claude-install.ps1'); exit `$LASTEXITCODE"
            } catch {
                Warn ((M 'ошибка загрузки' 'download error') + ": $($_.Exception.Message)")
            }
            if (Get-ClaudeVersion) { break }
            if ($try -lt 2) { Warn (M 'не получилось, пробую ещё раз' 'did not work, trying again'); Start-Sleep -Seconds 3 }
        }
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        $v = Get-ClaudeVersion
        if ($v) {
            Ok ((M 'установлен' 'installed') + ": $v")
        } elseif (-not (Test-Path $Claude)) {
            Fail (M 'Файл claude.exe не появился. Частая причина: антивирус удалил его.' 'claude.exe did not appear. A common cause: the antivirus removed it.')
            Say ((M 'Добавь в исключения антивируса папку' 'Add this folder to the antivirus exclusions:') + " $Bin" + (M ' и запусти команду ещё раз.' ' and run the command again.'))
            Complete-Run; return
        } else {
            Fail (M 'Claude установлен, но не запускается. Возможно, его блокирует антивирус.' 'Claude is installed but does not start. The antivirus may be blocking it.')
            Complete-Run; return
        }
    }

    # An old npm install shadows the native one: `claude` starts the wrong version.
    $npm = Get-Command npm.cmd -ErrorAction SilentlyContinue
    if ($npm) {
        & $npm.Source ls -g --depth=0 '@anthropic-ai/claude-code' *> $null
        if ($LASTEXITCODE -eq 0) {
            $info.npm = 'yes'
            if ($Mode -eq 'check') {
                Warn (M 'есть старая копия из npm: она может запускаться вместо новой' 'there is an old copy from npm: it may start instead of the new one')
            } else {
                & $npm.Source uninstall -g '@anthropic-ai/claude-code' *> $null
                if ($LASTEXITCODE -eq 0) { $info.npm = 'removed'; Ok (M 'убрал старую копию из npm' 'removed the old copy from npm') }
                else { Warn (M 'старая копия из npm не удалилась' 'could not remove the old npm copy') }
            }
        }
    }

    # ---------------------------------------------------------------
    if ($Mode -eq 'check') { Step ("6/6 " + (M 'Проверяю команду claude' 'Checking the claude command')) } else { Step ("6/6 " + (M 'Прописываю команду claude' 'Adding the claude command')) }
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (-not $userPath) { $userPath = '' }
    $parts = $userPath -split ';' | Where-Object { $_ -ne '' }
    if ($parts -contains $Bin) {
        $info.path = 'yes'
        Ok (M 'уже прописано' 'already set')
    } elseif ($Mode -eq 'check') {
        $info.path = 'no'
        Fail (M 'команда claude не прописана в PATH' 'the claude command is not in PATH')
    } else {
        [Environment]::SetEnvironmentVariable('Path', ((@($Bin) + $parts) -join ';'), 'User')
        $info.path = 'added'
        Ok (M 'прописал' 'added')
    }
    if ($Mode -eq 'install') { Sync-SessionPath }
    $first = Get-Command claude -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($first -and $first.Source -ne $Claude -and $Mode -eq 'install') {
        Warn ((M 'первой запускается другая копия claude:' 'another copy of claude starts first:') + " $(Hide-Home $first.Source)")
    }

    # An API key in Windows variables overrides a Pro/Max subscription: Claude says "Invalid API key".
    if ([Environment]::GetEnvironmentVariable('ANTHROPIC_API_KEY', 'User') -or [Environment]::GetEnvironmentVariable('ANTHROPIC_API_KEY', 'Machine') -or $env:ANTHROPIC_API_KEY) {
        $info.key = 'set'
        Warn (M 'В Windows задан ANTHROPIC_API_KEY. Если входишь по подписке Pro/Max, а Claude пишет «Invalid API key», удали его командой:' 'ANTHROPIC_API_KEY is set in Windows. If you sign in with a Pro/Max subscription and Claude says "Invalid API key", remove it with:')
        Say "[Environment]::SetEnvironmentVariable('ANTHROPIC_API_KEY', `$null, 'User')"
    }

    Complete-Run
} $Check.IsPresent $Report.IsPresent $Lang
