# Claude Code на Windows: установка и починка одной командой.
# Запуск в PowerShell:
#   irm https://raw.githubusercontent.com/artemregi/claude-install/main/windows.ps1 | iex
# Запускать можно сколько угодно раз: что уже работает, скрипт не трогает, что сломано, чинит.

& {
    $ErrorActionPreference = 'Continue'
    $ProgressPreference = 'SilentlyContinue'
    # Старый PowerShell по умолчанию не умеет современное шифрование: ошибка «канал SSL/TLS».
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}

    function Step($t) { Write-Host ""; Write-Host $t -ForegroundColor White }
    function Ok($t)   { Write-Host "  [OK] $t" -ForegroundColor Green }
    function Warn($t) { Write-Host "  [!]  $t" -ForegroundColor Yellow }
    function Fail($t) { Write-Host "  [X]  $t" -ForegroundColor Red }
    function Say($t)  { Write-Host "       $t" }

    $Bin = Join-Path $env:USERPROFILE '.local\bin'
    $Claude = Join-Path $Bin 'claude.exe'

    function Refresh-Path {
        $m = [Environment]::GetEnvironmentVariable('Path', 'Machine')
        $u = [Environment]::GetEnvironmentVariable('Path', 'User')
        $env:Path = "$Bin;$m;$u"
    }

    function Claude-Version {
        if (-not (Test-Path $Claude)) { return $null }
        try {
            $v = & $Claude --version 2>$null
            if ($LASTEXITCODE -eq 0 -and $v) { return ($v | Select-Object -First 1) }
        } catch {}
        return $null
    }

    function Find-Bash {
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

    # ---------------------------------------------------------------
    Step "1/6 Проверяю Windows"
    if (-not [Environment]::Is64BitOperatingSystem) {
        Fail "Windows 32-битная. Claude Code работает только на 64-битной Windows 10 или 11."
        return
    }
    $build = [Environment]::OSVersion.Version.Build
    Ok "Windows, сборка $build, PowerShell $($PSVersionTable.PSVersion)"
    if ($build -lt 17763) {
        Warn "Windows 10 старше версии 1809: Claude Code может не запуститься. Обнови Windows через Центр обновления."
    }

    # ---------------------------------------------------------------
    Step "2/6 Проверяю интернет и доступ к Claude"
    $latest = $null
    try { $latest = [string](Invoke-RestMethod -Uri 'https://downloads.claude.ai/claude-code-releases/latest' -TimeoutSec 20) } catch {}
    if ($latest -match '^\d+\.\d+\.\d+') {
        Ok "сервер Claude отвечает, свежая версия $($latest.Trim())"
    } else {
        $net = $false
        try { Invoke-WebRequest -Uri 'https://www.google.com' -UseBasicParsing -TimeoutSec 15 | Out-Null; $net = $true } catch {}
        if ($net) {
            Fail "Интернет есть, но сервер Claude не отвечает."
            Say "Так бывает, если Claude недоступен в твоей стране или сеть его блокирует (рабочий, школьный Wi-Fi)."
            Say "Список стран: https://www.anthropic.com/supported-countries"
            Say "Попробуй другую сеть, например раздать интернет с телефона, и запусти команду ещё раз."
        } else {
            Fail "Нет интернета. Проверь подключение и запусти команду ещё раз."
        }
        return
    }

    # ---------------------------------------------------------------
    Step "3/6 Проверяю Git (Claude на Windows без него не работает)"
    $bash = Find-Bash
    if (-not $bash) {
        Say "Git не найден, ставлю. Это 1-3 минуты."
        # Сначала напрямую с GitHub только для этого пользователя: без прав администратора и без winget.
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
        } catch {}
        $bash = Find-Bash
        if (-not $bash -and (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
            Say "Пробую через winget. Если Windows спросит разрешение, нажми «Да»."
            winget install --id Git.Git -e --source winget --silent --accept-package-agreements --accept-source-agreements | Out-Null
            Refresh-Path
            $bash = Find-Bash
        }
    }
    if ($bash) {
        # Claude ищет Git сам, но не всегда находит. Указываем путь явно: лечит ошибку «requires git-bash».
        [Environment]::SetEnvironmentVariable('CLAUDE_CODE_GIT_BASH_PATH', $bash, 'User')
        $env:CLAUDE_CODE_GIT_BASH_PATH = $bash
        Ok "Git есть: $bash"
    } else {
        Fail "Git не поставился. Скачай его вручную: https://git-scm.com/download/win"
        Say "Установщик: везде жми Next. Потом запусти эту команду ещё раз."
    }

    # ---------------------------------------------------------------
    Step "4/6 Разрешаю запуск команд в PowerShell"
    # Без этого старые версии claude и npm падают с ошибкой «выполнение сценариев отключено в этой системе».
    $pol = Get-ExecutionPolicy
    if ($pol -in @('Restricted', 'AllSigned', 'Undefined')) {
        try {
            Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force -ErrorAction Stop
            Ok "разрешено (было $pol)"
        } catch {
            Warn "не получилось поменять настройку: ею управляет администратор компьютера. Обычно это не мешает."
        }
    } else {
        Ok "уже разрешено ($pol)"
    }

    # ---------------------------------------------------------------
    Step "5/6 Устанавливаю Claude Code"
    $v = Claude-Version
    if ($v) {
        Ok "уже установлен: $v"
        try { & $Claude update *> $null } catch {}
        $v2 = Claude-Version
        if ($v2) { Ok "обновления проверены: $v2" }
    } else {
        if (Test-Path $Claude) {
            Warn "старая установка не запускается, ставлю заново"
            Remove-Item $Claude -Force -ErrorAction SilentlyContinue
        }
        $tmp = Join-Path $env:TEMP 'claude-install.ps1'
        for ($try = 1; $try -le 2; $try++) {
            try {
                Invoke-WebRequest -Uri 'https://claude.ai/install.ps1' -OutFile $tmp -UseBasicParsing
                # Отдельным процессом: если установщик упадёт, это окно не закроется.
                powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; & (Join-Path `$env:TEMP 'claude-install.ps1'); exit `$LASTEXITCODE"
            } catch {
                Warn "ошибка загрузки: $($_.Exception.Message)"
            }
            if (Claude-Version) { break }
            if ($try -lt 2) { Warn "не получилось, пробую ещё раз"; Start-Sleep -Seconds 3 }
        }
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        $v = Claude-Version
        if ($v) {
            Ok "установлен: $v"
        } elseif (-not (Test-Path $Claude)) {
            Fail "Файл claude.exe не появился. Частая причина: антивирус удалил его."
            Say "Добавь в исключения антивируса папку $Bin и запусти команду ещё раз."
            return
        } else {
            Fail "Claude установлен, но не запускается. Пришли автору скриншот этого окна."
            return
        }
    }

    # Старая установка через npm мешает новой: команда claude запускает не ту версию.
    $npm = Get-Command npm.cmd -ErrorAction SilentlyContinue
    if ($npm) {
        & $npm.Source ls -g --depth=0 '@anthropic-ai/claude-code' *> $null
        if ($LASTEXITCODE -eq 0) {
            & $npm.Source uninstall -g '@anthropic-ai/claude-code' *> $null
            if ($LASTEXITCODE -eq 0) { Ok "убрал старую копию из npm" } else { Warn "старая копия из npm не удалилась" }
        }
    }

    # ---------------------------------------------------------------
    Step "6/6 Прописываю команду claude"
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (-not $userPath) { $userPath = '' }
    $parts = $userPath -split ';' | Where-Object { $_ -ne '' }
    if ($parts -contains $Bin) {
        Ok "уже прописано"
    } else {
        [Environment]::SetEnvironmentVariable('Path', ((@($Bin) + $parts) -join ';'), 'User')
        Ok "прописал"
    }
    Refresh-Path

    # Ключ API в переменных Windows перебивает подписку: Claude пишет «Invalid API key».
    if ([Environment]::GetEnvironmentVariable('ANTHROPIC_API_KEY', 'User') -or [Environment]::GetEnvironmentVariable('ANTHROPIC_API_KEY', 'Machine')) {
        Warn "В Windows задан ANTHROPIC_API_KEY. Если входишь по подписке Pro/Max, а Claude пишет «Invalid API key»,"
        Say "удали его командой:"
        Say "[Environment]::SetEnvironmentVariable('ANTHROPIC_API_KEY', `$null, 'User')"
    }

    # ---------------------------------------------------------------
    Write-Host ""
    Write-Host "Проверка" -ForegroundColor White
    $v = Claude-Version
    if ($v) { Ok "Claude Code: $v" } else { Fail "Claude Code не запускается" }
    if (Find-Bash) { Ok "Git есть" } else { Fail "Git нет" }
    if ((Get-Command claude -ErrorAction SilentlyContinue)) { Ok "команда claude работает" } else { Fail "команда claude не найдена" }

    Write-Host ""
    Write-Host "Готово." -ForegroundColor Green
    Write-Host "1. Закрой это окно: крестик в углу."
    Write-Host "2. Открой PowerShell заново: Пуск, набери PowerShell, Enter."
    Write-Host "3. Набери claude и нажми Enter."
    Write-Host ""
}
