#!/usr/bin/env bash
# Removes everything install.sh added. Your reports and quarantine in ~/.repo-guard are kept.
set -uo pipefail
PL="$HOME/Library/LaunchAgents/com.repo-guard.weekly.plist"
launchctl bootout "gui/$(id -u)" "$PL" 2>/dev/null; rm -f "$PL"
rm -f "$HOME/bin/repo-guard"
sed -i '' '/# repo-guard$/d' "$HOME/.zshrc" 2>/dev/null
docker image rm repo-guard-scan repo-guard-sandbox >/dev/null 2>&1
echo "repo-guard removed. Kept: ~/.repo-guard (reports, quarantine). Force-push rules on GitHub stay until: repo-guard protect-repos --disable-all (run it before uninstalling)."
