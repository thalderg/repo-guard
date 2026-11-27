#!/usr/bin/env bash
# Runs INSIDE the throwaway container started by tests/linux-test.sh (as a normal user). Do not run it on your own machine:
# it installs and uninstalls repo-guard for the current user.
set -u
RG="$HOME/repo-guard"; HK="$HOME/claude-skills/hooks/repo-guard"
pass=0; fail=0
check() { if eval "$2" >/dev/null 2>&1; then echo "PASS  $1"; pass=$((pass+1)); else echo "FAIL  $1"; fail=$((fail+1)); fi; }
export REPO_GUARD_NO_NOTIFY=1

echo "--- install.sh"
bash "$RG/install.sh" > /tmp/install.log 2>&1; rc=$?
cat /tmp/install.log
check "install.sh finishes" "[ $rc = 0 ]"
check "~/bin/repo-guard link" "[ -L $HOME/bin/repo-guard ]"
check "shell line in ~/.bashrc" "grep -q '# repo-guard\$' $HOME/.bashrc"
check "weekly job in cron (no systemd user session here)" "crontab -l | grep -q 'machine-scan --quarantine --weekly'"
check "install.sh run twice keeps ONE shell line" "bash $RG/install.sh && [ \$(grep -c '# repo-guard\$' $HOME/.bashrc) = 1 ]"
check "git is checked in a new bash" "bash -ic 'type git' 2>/dev/null | grep -q function"

echo "--- checks"
export PATH="$HOME/bin:$PATH"
repo-guard check-command "npm install tailwind-autoanimation" >/dev/null 2>&1; rc=$?
check "known-bad npm package → 2 (blocked)" "[ $rc = 2 ]"
out="$(repo-guard scan octocat/Hello-World 2>&1)"; rc=$?
check "scan without Docker → 3 (not checked)" "[ $rc = 3 ]"
check "… and says what to do on Linux (docker group)" "echo \"\$out\" | grep -q usermod"

echo "--- machine scan with planted traces"
mkdir -p "$HOME/.node_modules" "$HOME/.config/Code/resources"
echo test > "$HOME/.node_modules/.npm-ws-test"
echo test > "$HOME/.config/Code/resources/main.inz.cjs"
repo-guard machine-scan --quarantine >/tmp/ms.log 2>&1; rc=$?
cat /tmp/ms.log
check "machine-scan finds them → 2" "[ $rc = 2 ]"
check "persistence file moved away" "[ ! -e $HOME/.node_modules/.npm-ws-test ]"
check "injected file moved away" "[ ! -e $HOME/.config/Code/resources/main.inz.cjs ]"
check "alert file written" "grep -q 'FOUND' $HOME/security-alerts.log"
check "machine-scan clean afterwards → 0" "repo-guard machine-scan"

echo "--- Claude Code hook"
mkdir -p "$HOME/.claude"
echo '{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"/other/hook.py"}]}]}}' > "$HOME/.claude/settings.json"
check "hook install.sh" "bash $HK/install.sh"
check "settings: our hook added, the other hook kept" "grep -q pretooluse.py $HOME/.claude/settings.json && grep -q /other/hook.py $HOME/.claude/settings.json"
check "hook install twice keeps ONE entry" "bash $HK/install.sh && [ \$(grep -c pretooluse.py $HOME/.claude/settings.json) = 1 ]"
check "skill linked" "[ -f $HOME/.claude/skills/repo-guard-sandbox/SKILL.md ]"
check "hook denies a known-bad install" "echo '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"npm install tailwind-autoanimation\"}}' | $HK/claude-code/pretooluse.py | grep -q '\"deny\"'"
check "hook lets a normal command through (no output)" "[ -z \"\$(echo '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"ls -la\"}}' | $HK/claude-code/pretooluse.py)\" ]"
check "hook uninstall.sh removes only ours" "bash $HK/uninstall.sh && ! grep -q pretooluse.py $HOME/.claude/settings.json && grep -q /other/hook.py $HOME/.claude/settings.json"

echo "--- uninstall.sh"
bash "$RG/uninstall.sh" >/dev/null 2>&1
check "shell line removed" "! grep -q '# repo-guard\$' $HOME/.bashrc"
check "cron job removed" "! crontab -l 2>/dev/null | grep -q repo-guard"
check "~/bin/repo-guard removed" "[ ! -e $HOME/bin/repo-guard ]"

echo; echo "RESULT: $pass passed, $fail failed"
[ "$fail" = 0 ]
