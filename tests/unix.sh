#!/bin/bash
# End-to-end scenarios for install.sh on a clean macOS or Linux machine (GitHub Actions runner).
# shellcheck disable=SC2015,SC2086,SC2181  # pass/bad always succeed; NEWSH is split on purpose
set -u
cd "$(dirname "$0")/.." || exit 1
FAILED=0
pass() { printf '\033[32mPASS\033[0m %s\n' "$*"; }
bad()  { printf '\033[31mFAIL\033[0m %s\n' "$*"; FAILED=1; }
run()  { bash install.sh --lang en "$@" 2>&1; }
if [ "$(uname -s)" = "Darwin" ]; then RCS="$HOME/.zshrc $HOME/.bash_profile"; NEWSH="zsh -ic"; else RCS="$HOME/.bashrc"; NEWSH="bash -ic"; fi

# Start from a machine without Claude Code.
rm -f "$HOME/.local/bin/claude"
for rc in $RCS; do [ -f "$rc" ] && sed -i.bak '/\.local\/bin/d' "$rc"; done

echo "== 1. --check on a clean machine changes nothing and reports problems"
out="$(run --check)"; rc=$?
[ "$rc" -ne 0 ] && pass "exit code $rc" || bad "--check should fail when Claude is missing"
echo "$out" | grep -q "Claude Code is not installed" && pass "reports missing Claude" || bad "no 'not installed' message"
[ ! -e "$HOME/.local/bin/claude" ] && pass "nothing installed" || bad "--check installed something"
for rc in $RCS; do grep -qs '\.local/bin' "$rc" && bad "--check wrote to $rc"; done

echo "== 2. old copy from npm"
npm install -g @anthropic-ai/claude-code >/dev/null 2>&1 && pass "npm copy installed" || bad "could not install npm copy"

echo "== 3. first install"
out="$(run)"; rc=$?
echo "$out" | tail -25
[ "$rc" -eq 0 ] && pass "exit code 0" || bad "install exit code $rc"
"$HOME/.local/bin/claude" --version >/dev/null 2>&1 && pass "claude runs: $("$HOME/.local/bin/claude" --version)" || bad "claude does not run"
npm ls -g --depth=0 @anthropic-ai/claude-code >/dev/null 2>&1 && bad "npm copy still there" || pass "npm copy removed"
for rc in $RCS; do grep -qs '\.local/bin' "$rc" && pass "$(basename "$rc") has PATH" || bad "$(basename "$rc") missing PATH"; done

echo "== 4. second run is idempotent"
out="$(run)"; rc=$?
[ "$rc" -eq 0 ] && pass "exit code 0" || bad "rerun exit code $rc"
echo "$out" | grep -q "already installed" && pass "keeps existing install" || bad "rerun reinstalled"
for rc in $RCS; do [ "$(grep -c '\.local/bin' "$rc")" -eq 1 ] && pass "$(basename "$rc"): PATH line not duplicated" || bad "$(basename "$rc"): PATH duplicated"; done

echo "== 5. broken PATH gets repaired"
for rc in $RCS; do sed -i.bak '/\.local\/bin/d' "$rc"; done
run --check >/dev/null; [ $? -ne 0 ] && pass "--check sees broken PATH" || bad "--check missed broken PATH"
out="$(run)"; rc=$?
[ "$rc" -eq 0 ] && pass "exit code 0" || bad "repair exit code $rc"
found="$(env -i HOME="$HOME" PATH=/usr/bin:/bin TERM=dumb $NEWSH 'command -v claude' 2>/dev/null | tail -1)"
[ "$found" = "$HOME/.local/bin/claude" ] && pass "new shell finds claude" || bad "new shell finds: '$found'"

echo "== 6. broken binary gets reinstalled"
rm -f "$HOME/.local/bin/claude"; printf '#!/bin/sh\nexit 1\n' > "$HOME/.local/bin/claude"; chmod +x "$HOME/.local/bin/claude"
out="$(run)"; rc=$?
[ "$rc" -eq 0 ] && "$HOME/.local/bin/claude" --version >/dev/null 2>&1 && pass "reinstalled a broken binary" || bad "broken binary not fixed (rc $rc)"

echo "== 7. report has no secrets"
out="$(ANTHROPIC_API_KEY=sk-ant-test-SECRET-123 bash install.sh --report --lang en 2>&1)"
echo "$out" | grep -q "SECRET-123" && bad "report leaked the API key" || pass "API key not printed"
echo "$out" | grep -q "ANTHROPIC_API_KEY: set" && pass "key presence reported" || bad "key presence not reported"
echo "$out" | grep -q "^problems: none" && pass "no problems after install" || bad "report shows problems"
echo "$out" | grep -q "$HOME" && bad "report contains the home path" || pass "home path hidden"

echo "== 8. Russian"
bash install.sh --check --lang ru 2>&1 | grep -q "Всё в порядке" && pass "Russian output" || bad "no Russian output"

exit $FAILED
