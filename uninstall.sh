#!/usr/bin/env bash
# Removes everything install.sh added (macOS or Linux). Your reports and quarantine in ~/.repo-guard are kept.
set -uo pipefail
TAG="# repo-guard"
drop_tagged() { [ -f "$1" ] || return 0; grep -v "$TAG\$" "$1" > "$1.rg-tmp"; cat "$1.rg-tmp" > "$1"; rm -f "$1.rg-tmp"; }

if [ "$(uname -s)" = Darwin ]; then
  PL="$HOME/Library/LaunchAgents/com.repo-guard.weekly.plist"
  launchctl bootout "gui/$(id -u)" "$PL" 2>/dev/null; rm -f "$PL"
else
  if command -v systemctl >/dev/null; then
    systemctl --user disable --now repo-guard-weekly.timer >/dev/null 2>&1
    rm -f "$HOME/.config/systemd/user/repo-guard-weekly.service" "$HOME/.config/systemd/user/repo-guard-weekly.timer"
    systemctl --user daemon-reload >/dev/null 2>&1
  fi
  if command -v crontab >/dev/null && crontab -l 2>/dev/null | grep -q "$TAG\$"; then
    crontab -l | grep -v "$TAG\$" | crontab -
  fi
fi
rm -f "$HOME/bin/repo-guard"
drop_tagged "$HOME/.zshrc"
drop_tagged "$HOME/.bashrc"
docker image rm repo-guard-scan repo-guard-sandbox >/dev/null 2>&1
echo "repo-guard removed. Kept: ~/.repo-guard (reports, quarantine)."
echo "Force-push rules on GitHub stay until: repo-guard protect-repos --disable-all (run it before uninstalling)."
