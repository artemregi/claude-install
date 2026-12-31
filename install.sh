#!/bin/bash
# claude-install: install and repair Claude Code on macOS, Linux and WSL with one command.
# Установка и починка Claude Code на Mac, Linux и WSL одной командой.
#
#   curl -fsSL https://raw.githubusercontent.com/artemregi/claude-install/main/install.sh | bash
#
# Options (after `bash -s --`):
#   --check    only diagnose, change nothing
#   --report   diagnose and print a short report to send to support (no secrets)
#   --lang ru|en
#
# Safe to run any number of times: what works is left alone, what is broken gets fixed.

VERSION="1.0.0"
REPO_URL="https://github.com/artemregi/claude-install"

main() {
  set -u
  MODE="install"; REPORT=0; LANG_OPT="${CLAUDE_INSTALL_LANG:-}"
  while [ $# -gt 0 ]; do
    case "$1" in
      --check) MODE="check" ;;
      --report) MODE="check"; REPORT=1 ;;
      --lang) shift; LANG_OPT="${1:-}" ;;
      --lang=*) LANG_OPT="${1#--lang=}" ;;
      -h|--help) MODE="help" ;;
      *) ;;
    esac
    shift
  done

  # ---------- language ----------
  L="$LANG_OPT"
  if [ -z "$L" ]; then
    loc="${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}"
    if [ "$(uname -s)" = "Darwin" ]; then
      first="$(defaults read -g AppleLanguages 2>/dev/null </dev/null | sed -n '2p' | tr -d ' ",')"
      [ -n "$first" ] && loc="$first"
    fi
    case "$loc" in
      ru*|uk*|be*|kk*|ky*|uz*) L="ru" ;;
      *) L="en" ;;
    esac
  fi
  [ "$L" = "ru" ] || L="en"
  m() { if [ "$L" = "ru" ]; then printf '%s' "$1"; else printf '%s' "$2"; fi; }

  if [ -t 1 ]; then B=$'\033[1m'; G=$'\033[32m'; R=$'\033[31m'; Y=$'\033[33m'; N=$'\033[0m'; else B=""; G=""; R=""; Y=""; N=""; fi
  PROBLEMS=""; WARNS=""
  step() { printf "\n%s%s%s\n" "$B" "$*" "$N"; }
  ok()   { printf "  %s✅ %s%s\n" "$G" "$*" "$N"; }
  warn() { printf "  %s⚠️  %s%s\n" "$Y" "$*" "$N"; WARNS="$WARNS; $*"; }
  fail() { printf "  %s❌ %s%s\n" "$R" "$*" "$N"; PROBLEMS="$PROBLEMS; $*"; }
  say()  { printf "     %s\n" "$*"; }

  if [ "$MODE" = "help" ]; then
    m "claude-install $VERSION: установка и починка Claude Code.
  --check    только проверить, ничего не менять
  --report   проверить и напечатать отчёт для поддержки
  --lang ru|en
" "claude-install $VERSION: install and repair Claude Code.
  --check    only diagnose, change nothing
  --report   diagnose and print a support report
  --lang ru|en
"
    return 0
  fi

  OS="$(uname -s)"; ARCH="$(uname -m)"; ME="$(id -un)"
  BIN="$HOME/.local/bin"; CLAUDE="$BIN/claude"
  export PATH="$BIN:$PATH"
  WSL=0
  if [ "$OS" = "Linux" ] && grep -qsi microsoft /proc/version; then WSL=1; fi
  owner() { if [ "$OS" = "Darwin" ]; then stat -f %Su "$1"; else stat -c %U "$1"; fi; }
  tilde() { printf '%s' "$1" | sed "s#^$HOME#~#"; }
  cver() { "$CLAUDE" --version </dev/null 2>/dev/null | head -1; }

  [ "$MODE" = "check" ] && printf "%s%s%s\n" "$B" "$(m "Режим проверки: ничего не меняю." "Check mode: nothing will be changed.")" "$N"

  # ---------------------------------------------------------------
  step "1/6 $(m "Проверяю компьютер" "Checking the computer")"
  case "$OS" in
    Darwin)
      OSNAME="macOS $(sw_vers -productVersion)"
      ok "$OSNAME, $ARCH"
      MAJOR="$(sw_vers -productVersion | cut -d. -f1)"
      if [ "$MAJOR" -lt 13 ] 2>/dev/null; then
        warn "$(m "macOS старше 13: Claude Code может не запуститься. Если в конце будет ошибка, обнови macOS." "macOS older than 13: Claude Code may not start. If it fails at the end, update macOS.")"
      fi
      ;;
    Linux)
      OSNAME="Linux"
      # shellcheck disable=SC1091
      [ -r /etc/os-release ] && OSNAME="$(. /etc/os-release && printf '%s' "${PRETTY_NAME:-Linux}")"
      [ "$WSL" = 1 ] && OSNAME="$OSNAME (WSL)"
      ok "$OSNAME, $ARCH"
      ;;
    *)
      fail "$(m "Эта система не поддерживается. Для Windows команда в README: $REPO_URL" "This system is not supported. For Windows see the README: $REPO_URL")"
      return 1
      ;;
  esac
  if [ "$(id -u)" -eq 0 ]; then
    if [ "$OS" = "Darwin" ]; then
      fail "$(m "Запусти команду без sudo: просто вставь её в Терминал." "Run the command without sudo: just paste it into Terminal.")"
      return 1
    fi
    warn "$(m "Запущено от root: Claude поставится для root, а не для твоего пользователя." "Running as root: Claude will be installed for root, not for your user.")"
  fi
  FREE_MB="$(df -Pk "$HOME" 2>/dev/null | awk 'NR==2 {print int($4/1024)}')"
  if [ -n "$FREE_MB" ] && [ "$FREE_MB" -lt 1024 ] 2>/dev/null; then
    fail "$(m "На диске свободно ${FREE_MB} МБ, нужно хотя бы 1 ГБ. Освободи место и запусти команду ещё раз." "Only ${FREE_MB} MB free on disk, at least 1 GB is needed. Free up space and run again.")"
    [ "$MODE" = "install" ] && return 1
  else
    ok "$(m "свободно на диске" "free disk space"): $((${FREE_MB:-0} / 1024)) GB"
  fi
  if [ "$WSL" = 1 ]; then
    NPMP="$(command -v npm 2>/dev/null || true)"
    case "$NPMP" in
      /mnt/*)
        warn "$(m "В WSL найден npm из Windows ($NPMP). Он мешает Linux-программам. Это не мешает установке, но если что-то из npm сломается, поставь Node.js внутри WSL." "WSL is using npm from Windows ($NPMP). It conflicts with Linux tools. Installation still works, but install Node.js inside WSL if npm tools break.")" ;;
    esac
    case "$PWD" in
      /mnt/*) warn "$(m "Ты в папке Windows ($PWD). Claude работает быстрее в папках WSL, например ~." "You are in a Windows folder ($PWD). Claude is faster in WSL folders such as ~.")" ;;
    esac
  fi

  # ---------------------------------------------------------------
  step "2/6 $(m "Проверяю интернет и доступ к Claude" "Checking internet and access to Claude")"
  PROXY="no"
  if [ -n "${HTTPS_PROXY:-}${https_proxy:-}${ALL_PROXY:-}${all_proxy:-}" ]; then
    PROXY="yes"
    ok "$(m "используется прокси из настроек" "a proxy from your settings is used")"
  fi
  TMPF="$(mktemp 2>/dev/null || mktemp -t claude-install)"
  CODE="$(curl -sS -o "$TMPF" -w '%{http_code}' --max-time 20 https://downloads.claude.ai/claude-code-releases/latest 2>/dev/null </dev/null)"; CURL_RC=$?
  LATEST="$(head -c 40 "$TMPF" 2>/dev/null | tr -d '\r\n')"; rm -f "$TMPF"
  NET="ok"
  if printf '%s' "$LATEST" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+'; then
    ok "$(m "сервер Claude отвечает, свежая версия" "Claude server is reachable, latest version") $LATEST"
  else
    case "$CURL_RC" in
      35|51|58|59|60|77|83)
        NET="ssl"
        fail "$(m "Сеть подменяет защищённое соединение с Claude." "The network intercepts the secure connection to Claude.")"
        say "$(m "Так делают рабочие и школьные сети, а ещё антивирусы с «проверкой HTTPS»." "Work and school networks do this, as do antivirus apps with \"HTTPS scanning\".")"
        say "$(m "Попробуй другую сеть (раздай интернет с телефона) или выключи проверку HTTPS в антивирусе." "Try another network (phone hotspot) or turn off HTTPS scanning in your antivirus.")"
        ;;
      *)
        if [ "$CODE" = "403" ] || [ "$CODE" = "451" ]; then
          NET="blocked-$CODE"
          fail "$(m "Сервер Claude отказал в доступе (код $CODE)." "The Claude server refused access (code $CODE).")"
          say "$(m "Обычно это значит, что Claude недоступен в твоей стране." "Usually this means Claude is not available in your country.")"
          say "$(m "Список стран:" "Supported countries:") https://www.anthropic.com/supported-countries"
        elif curl -s --max-time 15 -o /dev/null https://www.google.com </dev/null; then
          NET="unreachable"
          fail "$(m "Интернет есть, но сервер Claude не отвечает." "Internet works, but the Claude server does not respond.")"
          say "$(m "Так бывает, если Claude недоступен в твоей стране или сеть его блокирует (рабочий, школьный Wi-Fi)." "This happens if Claude is not available in your country or the network blocks it (work, school Wi-Fi).")"
          say "$(m "Список стран:" "Supported countries:") https://www.anthropic.com/supported-countries"
          say "$(m "Попробуй другую сеть, например раздать интернет с телефона, и запусти команду ещё раз." "Try another network, for example a phone hotspot, and run the command again.")"
          [ "$PROXY" = "yes" ] && say "$(m "Ещё проверь прокси: он задан в переменных HTTPS_PROXY / ALL_PROXY." "Also check your proxy: it is set in HTTPS_PROXY / ALL_PROXY.")"
        else
          NET="offline"
          fail "$(m "Нет интернета. Проверь Wi-Fi и запусти команду ещё раз." "No internet. Check Wi-Fi and run the command again.")"
        fi
        ;;
    esac
    [ "$MODE" = "install" ] && { finish; return 1; }
  fi

  # ---------------------------------------------------------------
  step "3/6 $(m "Проверяю права на папки" "Checking folder permissions")"
  # Common breakage: something was installed with sudo once, folders now belong to root -> EACCES.
  BAD=""
  for p in "$HOME/.local" "$HOME/.claude" "$HOME/.claude.json" "$HOME/.zshrc" "$HOME/.bashrc" "$HOME/.bash_profile"; do
    if [ -e "$p" ] && [ "$(owner "$p")" != "$ME" ]; then BAD="$BAD $p"; fi
  done
  if [ -z "$BAD" ]; then
    ok "$(m "права в порядке" "permissions are fine")"
  elif [ "$MODE" = "check" ]; then
    fail "$(m "Эти файлы принадлежат другому пользователю:" "These files belong to another user:")$BAD"
  else
    warn "$(m "Эти файлы принадлежат другому пользователю:" "These files belong to another user:")$BAD"
    say "$(m "Сейчас попросит пароль от компьютера. Вводи, символы не видны, это нормально. Потом Enter." "You will be asked for your computer password. Characters are not shown, that is normal. Then press Enter.")"
    # shellcheck disable=SC2086,SC2024  # word splitting is intended; /dev/tty is for the password prompt
    if sudo chown -R "$ME" $BAD </dev/tty; then ok "$(m "права исправлены" "permissions fixed")"
    else fail "$(m "не получилось исправить права, Claude может не запуститься" "could not fix permissions, Claude may not start")"; fi
  fi

  # ---------------------------------------------------------------
  if [ "$MODE" = "check" ]; then step "4/6 $(m "Проверяю Claude Code" "Checking Claude Code")"; else step "4/6 $(m "Устанавливаю Claude Code" "Installing Claude Code")"; fi
  if [ -x "$CLAUDE" ] && "$CLAUDE" --version >/dev/null 2>&1 </dev/null; then
    ok "$(m "уже установлен" "already installed"): $(cver)"
    if [ "$MODE" = "install" ]; then
      "$CLAUDE" update </dev/null >/dev/null 2>&1 && ok "$(m "обновления проверены" "updates checked"): $(cver)"
    fi
  elif [ "$MODE" = "check" ]; then
    if [ -e "$CLAUDE" ] || [ -L "$CLAUDE" ]; then fail "$(m "Claude Code установлен, но не запускается" "Claude Code is installed but does not start")"
    else fail "$(m "Claude Code не установлен" "Claude Code is not installed")"; fi
  else
    if [ -e "$CLAUDE" ] || [ -L "$CLAUDE" ]; then
      warn "$(m "старая установка не запускается, ставлю заново" "the old installation does not start, reinstalling")"
      rm -f "$CLAUDE"
    fi
    TRY=1
    INSTALLER="$(mktemp 2>/dev/null || mktemp -t claude-install)"
    while :; do
      if curl -fsSL https://claude.ai/install.sh -o "$INSTALLER" </dev/null && bash "$INSTALLER" </dev/null; then
        rm -f "$INSTALLER"; break
      fi
      if [ "$TRY" -ge 2 ]; then
        rm -f "$INSTALLER"
        fail "$(m "Установка не прошла." "Installation failed.")"
        finish; return 1
      fi
      TRY=$((TRY + 1))
      warn "$(m "не получилось, пробую ещё раз" "did not work, trying again")"
      sleep 3
    done
    if "$CLAUDE" --version >/dev/null 2>&1 </dev/null; then
      ok "$(m "установлен" "installed"): $(cver)"
    else
      fail "$(m "Claude установлен, но не запускается." "Claude is installed but does not start.")"
      finish; return 1
    fi
  fi

  # ---------------------------------------------------------------
  if [ "$MODE" = "check" ]; then step "5/6 $(m "Ищу старые копии Claude" "Looking for old copies of Claude")"; else step "5/6 $(m "Убираю старые копии Claude" "Removing old copies of Claude")"; fi
  # An old npm install shadows the native one: `claude` starts the wrong version.
  NPM_COPY="no"
  if command -v npm >/dev/null 2>&1 && npm ls -g --depth=0 @anthropic-ai/claude-code >/dev/null 2>&1 </dev/null; then
    NPM_COPY="yes"
    if [ "$MODE" = "check" ]; then
      warn "$(m "есть старая копия из npm: она может запускаться вместо новой" "there is an old copy from npm: it may start instead of the new one")"
    elif npm uninstall -g @anthropic-ai/claude-code >/dev/null 2>&1 </dev/null; then
      ok "$(m "убрал старую копию из npm" "removed the old copy from npm")"; NPM_COPY="removed"
    else
      warn "$(m "старая копия из npm не удалилась, но новая всё равно будет запускаться первой" "could not remove the old npm copy, but the new one will still start first")"
    fi
  else
    ok "$(m "старых копий нет" "no old copies")"
  fi
  if command -v brew >/dev/null 2>&1 && brew list --cask claude-code >/dev/null 2>&1 </dev/null; then
    warn "$(m "есть ещё копия из Homebrew. Не мешает, первой запускается основная." "there is also a Homebrew copy. It does no harm, the main one starts first.")"
  fi

  # ---------------------------------------------------------------
  if [ "$MODE" = "check" ]; then step "6/6 $(m "Проверяю команду claude" "Checking the claude command")"; else step "6/6 $(m "Прописываю команду claude" "Adding the claude command to your shell")"; fi
  # shellcheck disable=SC2016  # written literally into the shell config
  LINE='export PATH="$HOME/.local/bin:$PATH"'
  if [ "$OS" = "Darwin" ]; then RCS="$HOME/.zshrc $HOME/.bash_profile"; else RCS="$HOME/.bashrc"; fi
  case "${SHELL:-}" in */zsh) case " $RCS " in *"/.zshrc "*) ;; *) RCS="$RCS $HOME/.zshrc" ;; esac ;; esac
  case "${SHELL:-}" in */fish) warn "$(m "У тебя fish: добавь ~/.local/bin в PATH командой fish_add_path ~/.local/bin" "You use fish: add ~/.local/bin to PATH with fish_add_path ~/.local/bin")" ;; esac
  RC_STATE=""
  for rc in $RCS; do
    name="$(basename "$rc")"
    if grep -qs '\.local/bin' "$rc"; then
      ok "$name: $(m "уже прописано" "already set")"; RC_STATE="$RC_STATE $name=yes"
    elif [ "$MODE" = "check" ]; then
      fail "$name: $(m "команда claude не прописана" "the claude command is not set")"; RC_STATE="$RC_STATE $name=no"
    elif { [ -e "$rc" ] || touch "$rc"; } 2>/dev/null && printf '\n# Claude Code\n%s\n' "$LINE" >> "$rc" 2>/dev/null; then
      ok "$name: $(m "прописал" "added")"; RC_STATE="$RC_STATE $name=added"
    else
      fail "$name: $(m "не получилось записать" "could not write")"; RC_STATE="$RC_STATE $name=error"
    fi
  done
  # Which `claude` does a new terminal start? If it is not ours, an old copy shadows it.
  FIRST="$(command -v claude 2>/dev/null || true)"
  if [ -n "$FIRST" ] && [ "$FIRST" != "$CLAUDE" ]; then
    warn "$(m "первой запускается другая копия claude:" "another copy of claude starts first:") $(tilde "$FIRST")"
  fi
  # An API key in the shell overrides a Pro/Max subscription: Claude says "Invalid API key".
  KEY="not set"
  if grep -qs 'ANTHROPIC_API_KEY' "$HOME/.zshrc" "$HOME/.bash_profile" "$HOME/.bashrc" "$HOME/.zprofile" "$HOME/.profile" || [ -n "${ANTHROPIC_API_KEY:-}" ]; then
    KEY="set"
    warn "$(m "Задан ANTHROPIC_API_KEY. Если входишь по подписке Pro/Max, а Claude пишет «Invalid API key», удали эту строку из файла:" "ANTHROPIC_API_KEY is set. If you sign in with a Pro/Max subscription and Claude says \"Invalid API key\", remove that line from:")"
    if [ "$OS" = "Darwin" ]; then say "open -e ~/.zshrc"; else say "nano ~/.bashrc"; fi
  fi

  finish
  [ -z "$PROBLEMS" ]
}

finish() {
  if [ "$MODE" = "install" ] && [ -z "$PROBLEMS" ]; then
    printf "\n%s%s%s%s\n" "$G" "$B" "$(m "Готово." "Done.")" "$N"
    if [ "$OS" = "Darwin" ]; then
      m "1. Закрой Терминал: Cmd + Q.
2. Открой заново: Cmd + пробел, набери «Терминал», Enter.
3. Набери claude и нажми Enter.
" "1. Quit Terminal: Cmd + Q.
2. Open it again: Cmd + Space, type \"Terminal\", Enter.
3. Type claude and press Enter.
"
    else
      m "1. Закрой терминал и открой заново.
2. Набери claude и нажми Enter.
" "1. Close the terminal and open it again.
2. Type claude and press Enter.
"
    fi
  elif [ "$MODE" = "check" ] && [ -z "$PROBLEMS" ]; then
    printf "\n%s%s%s%s\n" "$G" "$B" "$(m "Всё в порядке." "Everything is fine.")" "$N"
  elif [ -n "$PROBLEMS" ]; then
    printf "\n%s%s%s%s\n" "$R" "$B" "$(m "Есть проблемы." "There are problems.")" "$N"
    [ "$MODE" = "check" ] && [ "$REPORT" = 0 ] && say "$(m "Чтобы всё починить, запусти команду без --check." "To fix everything, run the command without --check.")"
    REPORT=1
    say "$(m "Скопируй отчёт ниже целиком и пришли тому, кто помогает с установкой, или создай issue:" "Copy the whole report below and send it to whoever helps you, or open an issue:")"
    say "$REPO_URL/issues/new?template=install-failed.yml"
  fi
  [ "$REPORT" = 1 ] && report
  echo
}

report() {
  first="$(command -v claude 2>/dev/null || true)"
  printf "\n----- claude-install report -----\n"
  printf "claude-install %s | mode: %s | lang: %s\n" "$VERSION" "$MODE" "$L"
  printf "os: %s | arch: %s | shell: %s\n" "${OSNAME:-$OS}" "$ARCH" "$(basename "${SHELL:-unknown}")"
  printf "disk free: %s MB | proxy: %s\n" "${FREE_MB:-?}" "${PROXY:-?}"
  printf "network: %s | latest: %s | http: %s | curl: %s\n" "${NET:-?}" "${LATEST:-?}" "${CODE:-?}" "${CURL_RC:-?}"
  printf "claude: %s | first in PATH: %s\n" "$(cver || true)" "$(tilde "${first:-none}")"
  printf "npm copy: %s | shell config:%s\n" "${NPM_COPY:-?}" "${RC_STATE:- ?}"
  printf "ANTHROPIC_API_KEY: %s\n" "${KEY:-?}"
  if [ -n "$PROBLEMS" ]; then printf "problems: %s\n" "$(printf '%s' "${PROBLEMS#; }" | sed "s#$HOME#~#g")"; else printf "problems: none\n"; fi
  [ -n "$WARNS" ] && printf "warnings: %s\n" "$(printf '%s' "${WARNS#; }" | sed "s#$HOME#~#g")"
  printf -- "---------------------------------\n"
  return 0
}

main "$@"
