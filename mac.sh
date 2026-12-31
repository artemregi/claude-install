#!/bin/bash
# Kept so that old links keep working. The installer now lives in install.sh (macOS, Linux, WSL).
# Оставлен, чтобы старые ссылки работали. Установщик теперь в install.sh (Mac, Linux, WSL).
#   curl -fsSL https://raw.githubusercontent.com/artemregi/claude-install/main/mac.sh | bash
curl -fsSL https://raw.githubusercontent.com/artemregi/claude-install/main/install.sh | bash -s -- "$@"
