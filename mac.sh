#!/bin/bash
# Claude Code на Mac: установка и починка одной командой.
# Запуск в Терминале:
#   curl -fsSL https://raw.githubusercontent.com/artemregi/claude-install/main/mac.sh | bash
# Запускать можно сколько угодно раз: что уже работает, скрипт не трогает, что сломано, чинит.

main() {
  set -u
  B=$'\033[1m'; G=$'\033[32m'; R=$'\033[31m'; Y=$'\033[33m'; N=$'\033[0m'
  step() { printf "\n${B}%s${N}\n" "$*"; }
  ok()   { printf "  ${G}✅ %s${N}\n" "$*"; }
  warn() { printf "  ${Y}⚠️  %s${N}\n" "$*"; }
  fail() { printf "  ${R}❌ %s${N}\n" "$*"; }

  BIN="$HOME/.local/bin"
  CLAUDE="$BIN/claude"
  ME="$(id -un)"
  export PATH="$BIN:$PATH"

  if [ "$(uname -s)" != "Darwin" ]; then
    fail "Этот скрипт для Mac. Для Windows команда в README."
    return 1
  fi
  if [ "$(id -u)" -eq 0 ]; then
    fail "Запусти команду без sudo: просто вставь её в Терминал."
    return 1
  fi

  # ---------------------------------------------------------------
  step "1/6 Проверяю Mac"
  VER="$(sw_vers -productVersion)"
  MAJOR="${VER%%.*}"
  ok "macOS $VER, процессор $(uname -m)"
  if [ "$MAJOR" -lt 13 ] 2>/dev/null; then
    warn "macOS старше 13: Claude Code может не запуститься. Если в конце будет ошибка, обнови macOS."
  fi

  # ---------------------------------------------------------------
  step "2/6 Проверяю интернет и доступ к Claude"
  LATEST="$(curl -fsSL --max-time 20 https://downloads.claude.ai/claude-code-releases/latest 2>/dev/null </dev/null)"
  if printf '%s' "$LATEST" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+'; then
    ok "сервер Claude отвечает, свежая версия $LATEST"
  else
    if curl -s --max-time 15 -o /dev/null https://www.google.com </dev/null; then
      fail "Интернет есть, но сервер Claude не отвечает."
      echo "     Так бывает, если Claude недоступен в твоей стране или сеть его блокирует (рабочий, школьный Wi-Fi)."
      echo "     Список стран: https://www.anthropic.com/supported-countries"
      echo "     Попробуй другую сеть, например раздать интернет с телефона, и запусти команду ещё раз."
    else
      fail "Нет интернета. Проверь Wi-Fi и запусти команду ещё раз."
    fi
    return 1
  fi

  # ---------------------------------------------------------------
  step "3/6 Проверяю права на папки"
  # Частая поломка: когда-то ставили через sudo, и папки стали принадлежать root.
  # Тогда Claude пишет EACCES / permission denied.
  BAD=""
  for p in "$HOME/.local" "$HOME/.claude" "$HOME/.claude.json" "$HOME/.zshrc" "$HOME/.bash_profile"; do
    if [ -e "$p" ] && [ "$(stat -f %Su "$p")" != "$ME" ]; then
      BAD="$BAD $p"
    fi
  done
  if [ -n "$BAD" ]; then
    warn "Эти файлы принадлежат другому пользователю:$BAD"
    echo "     Сейчас попросит пароль от Mac. Вводи, символы не видны, это нормально. Потом Enter."
    # shellcheck disable=SC2086
    if sudo chown -R "$ME" $BAD </dev/tty; then
      ok "права исправлены"
    else
      fail "не получилось исправить права, Claude может не запуститься"
    fi
  else
    ok "права в порядке"
  fi

  # ---------------------------------------------------------------
  step "4/6 Устанавливаю Claude Code"
  if [ -x "$CLAUDE" ] && "$CLAUDE" --version >/dev/null 2>&1 </dev/null; then
    ok "уже установлен: $("$CLAUDE" --version </dev/null 2>/dev/null)"
    "$CLAUDE" update </dev/null >/dev/null 2>&1 && ok "обновления проверены: $("$CLAUDE" --version </dev/null 2>/dev/null)"
  else
    if [ -e "$CLAUDE" ] || [ -L "$CLAUDE" ]; then
      warn "старая установка не запускается, ставлю заново"
      rm -f "$CLAUDE"
    fi
    TRY=1
    INSTALLER="$(mktemp -t claude-install)"
    while :; do
      if curl -fsSL https://claude.ai/install.sh -o "$INSTALLER" </dev/null && bash "$INSTALLER" </dev/null; then
        rm -f "$INSTALLER"
        break
      fi
      if [ "$TRY" -ge 2 ]; then
        fail "Установка не прошла. Пришли автору скриншот этого окна."
        return 1
      fi
      TRY=$((TRY + 1))
      warn "не получилось, пробую ещё раз"
      sleep 3
    done
    if "$CLAUDE" --version >/dev/null 2>&1 </dev/null; then
      ok "установлен: $("$CLAUDE" --version </dev/null 2>/dev/null)"
    else
      fail "Claude установлен, но не запускается. Пришли автору скриншот этого окна."
      return 1
    fi
  fi

  # ---------------------------------------------------------------
  step "5/6 Убираю старые копии Claude"
  # Старая установка через npm мешает новой: команда claude запускает не ту версию.
  if command -v npm >/dev/null 2>&1 && npm ls -g --depth=0 @anthropic-ai/claude-code >/dev/null 2>&1 </dev/null; then
    if npm uninstall -g @anthropic-ai/claude-code >/dev/null 2>&1 </dev/null; then
      ok "убрал старую копию из npm"
    else
      warn "старая копия из npm не удалилась, но новая всё равно будет запускаться первой"
    fi
  else
    ok "старых копий нет"
  fi
  if command -v brew >/dev/null 2>&1 && brew list --cask claude-code >/dev/null 2>&1 </dev/null; then
    warn "есть ещё копия из Homebrew. Не мешает, первой запускается основная."
  fi

  # ---------------------------------------------------------------
  step "6/6 Прописываю команду claude в Терминал"
  LINE='export PATH="$HOME/.local/bin:$PATH"'
  for rc in "$HOME/.zshrc" "$HOME/.bash_profile"; do
    [ -e "$rc" ] || touch "$rc"
    if grep -qs '\.local/bin' "$rc"; then
      ok "$(basename "$rc"): уже прописано"
    elif printf '\n# Claude Code\n%s\n' "$LINE" >> "$rc" 2>/dev/null; then
      ok "$(basename "$rc"): прописал"
    else
      fail "$(basename "$rc"): не получилось записать"
    fi
  done
  # Ключ API в настройках Терминала перебивает подписку: Claude пишет «Invalid API key».
  if grep -qs 'ANTHROPIC_API_KEY' "$HOME/.zshrc" "$HOME/.bash_profile" "$HOME/.zprofile" "$HOME/.profile"; then
    warn "В настройках Терминала есть ANTHROPIC_API_KEY. Если входишь по подписке Pro/Max,"
    echo "     а Claude пишет «Invalid API key», удали эту строку: открой файл командой"
    echo "     open -e ~/.zshrc"
  fi

  # ---------------------------------------------------------------
  printf "\n${B}Проверка${N}\n"
  "$CLAUDE" --version >/dev/null 2>&1 </dev/null && ok "Claude Code: $("$CLAUDE" --version </dev/null 2>/dev/null)" || fail "Claude Code не запускается"
  grep -qs '\.local/bin' "$HOME/.zshrc" && ok "команда claude прописана" || fail "команда claude не прописана"

  printf "\n${G}${B}Готово.${N}\n"
  echo "1. Закрой Терминал: Cmd + Q."
  echo "2. Открой заново: Cmd + пробел, набери «Терминал», Enter."
  echo "3. Набери claude и нажми Enter."
  echo
}

main "$@"
