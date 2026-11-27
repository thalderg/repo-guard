#!/usr/bin/env bash
# Installs repo-guard for this user. Every step is undone by uninstall.sh.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
echo "1/5 command on the PATH (~/bin/repo-guard)"
mkdir -p "$HOME/bin" "$HOME/.repo-guard"
ln -sf "$ROOT/bin/repo-guard" "$HOME/bin/repo-guard"
echo "2/5 container images (Docker must be running)"
docker build -q -t repo-guard-scan -f "$ROOT/docker/scan.Dockerfile" "$ROOT/docker" >/dev/null
docker build -q -t repo-guard-sandbox -f "$ROOT/docker/sandbox.Dockerfile" "$ROOT/docker" >/dev/null
echo "3/5 git / gh clone shortcuts in ~/.zshrc"
LINE="[ -f \"$ROOT/shell/repo-guard.zsh\" ] && source \"$ROOT/shell/repo-guard.zsh\"  # repo-guard"
grep -qF "# repo-guard" "$HOME/.zshrc" 2>/dev/null || echo "$LINE" >> "$HOME/.zshrc"
echo "4/5 weekly Mac scan (launchd, Sundays 10:00)"
PL="$HOME/Library/LaunchAgents/com.repo-guard.weekly.plist"
sed -e "s#__ROOT__#$ROOT#g" -e "s#__HOME__#$HOME#g" "$ROOT/launchd/com.repo-guard.weekly.plist.template" > "$PL"
launchctl bootout "gui/$(id -u)" "$PL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PL"
echo "5/5 known-bad lists"
"$ROOT/bin/repo-guard" update-lists
echo "Done. Open a new terminal. Optional: osv-scanner (brew install osv-scanner); force-push protection: repo-guard protect-repos --apply"
