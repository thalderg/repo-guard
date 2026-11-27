#!/usr/bin/env bash
# Installs repo-guard for this user on macOS or Linux (Ubuntu, Debian, Fedora, ...). Every step is undone by uninstall.sh.
# Windows: use install.ps1.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
OS="$(uname -s)"
TAG="# repo-guard"

need() { command -v "$1" >/dev/null || { echo "Needed first: $1. $2"; exit 1; }; }
if [ "$OS" = Darwin ]; then
  need python3 "Install it: xcode-select --install (or brew install python)"
  need git "Install it: xcode-select --install"
else
  need python3 "Ubuntu/Debian: sudo apt install python3 · Fedora: sudo dnf install python3"
  need git "Ubuntu/Debian: sudo apt install git · Fedora: sudo dnf install git"
fi

# removes our tagged line from a file, keeps everything else (works with GNU and BSD tools)
drop_tagged() { [ -f "$1" ] || return 0; grep -v "$TAG\$" "$1" > "$1.rg-tmp" || true; cat "$1.rg-tmp" > "$1"; rm -f "$1.rg-tmp"; }

echo "1/5 command on the PATH (~/bin/repo-guard)"
mkdir -p "$HOME/bin" "$HOME/.repo-guard"
chmod +x "$ROOT/bin/repo-guard"
ln -sf "$ROOT/bin/repo-guard" "$HOME/bin/repo-guard"

echo "2/5 container images"
if command -v docker >/dev/null && docker info >/dev/null 2>&1; then
  docker build -q -t repo-guard-scan -f "$ROOT/docker/scan.Dockerfile" "$ROOT/docker" >/dev/null
  docker build -q -t repo-guard-sandbox -f "$ROOT/docker/sandbox.Dockerfile" "$ROOT/docker" >/dev/null
else
  echo "   Docker is not reachable now. The images are built at first use. Until Docker runs, scans stop with 'NOT CHECKED'."
  [ "$OS" = Darwin ] && echo "   Start Docker Desktop: open -a Docker" \
    || echo "   Linux: install Docker Engine (https://docs.docker.com/engine/install/), then: sudo usermod -aG docker \$USER, log out and in."
fi

echo "3/5 git / gh clone shortcuts (bash and zsh)"
LINE="export REPO_GUARD_ROOT=\"$ROOT\"; [ -f \"$ROOT/shell/repo-guard.sh\" ] && . \"$ROOT/shell/repo-guard.sh\"  $TAG"
added=""
for rc in "$HOME/.zshrc" "$HOME/.bashrc"; do
  sh_name="$(basename "$rc" | sed 's/^\.//; s/rc$//')"
  if [ -f "$rc" ] || [ "$(basename "${SHELL:-}")" = "$sh_name" ]; then
    drop_tagged "$rc"; echo "$LINE" >> "$rc"; added="$added $rc"
  fi
done
echo "   added to:${added:- (none: add the line above to your shell start file by hand)}"

echo "4/5 weekly machine scan (Sundays 10:00)"
if [ "$OS" = Darwin ]; then
  PL="$HOME/Library/LaunchAgents/com.repo-guard.weekly.plist"
  mkdir -p "$HOME/Library/LaunchAgents"
  sed -e "s#__ROOT__#$ROOT#g" -e "s#__HOME__#$HOME#g" "$ROOT/launchd/com.repo-guard.weekly.plist.template" > "$PL"
  launchctl bootout "gui/$(id -u)" "$PL" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$PL"
  echo "   launchd job: $PL"
elif command -v systemctl >/dev/null && systemctl --user show-environment >/dev/null 2>&1; then
  U="$HOME/.config/systemd/user"; mkdir -p "$U"
  sed -e "s#__ROOT__#$ROOT#g" -e "s#__HOME__#$HOME#g" "$ROOT/systemd/repo-guard-weekly.service.template" > "$U/repo-guard-weekly.service"
  cp "$ROOT/systemd/repo-guard-weekly.timer" "$U/repo-guard-weekly.timer"
  systemctl --user daemon-reload
  systemctl --user enable --now repo-guard-weekly.timer >/dev/null
  echo "   systemd user timer: repo-guard-weekly.timer (check: systemctl --user list-timers)"
  echo "   It runs while you are logged in. To run it also when you are logged out: sudo loginctl enable-linger \$USER"
elif command -v crontab >/dev/null; then
  CRON="0 10 * * 0 \"$ROOT/bin/repo-guard\" machine-scan --quarantine --weekly >> \"$HOME/.repo-guard/weekly.out.log\" 2>&1  $TAG"
  { crontab -l 2>/dev/null | grep -v "$TAG\$" || true; echo "$CRON"; } | crontab -
  echo "   cron job added (check: crontab -l)"
else
  echo "   No launchd, systemd user session or cron found. Run this once a week yourself:"
  echo "   repo-guard machine-scan --quarantine --weekly"
fi

echo "5/5 known-bad lists"
"$ROOT/bin/repo-guard" update-lists || echo "   Could not download the lists now (no internet?). The weekly job retries."

echo
echo "Done. Open a new terminal."
case ":$PATH:" in *":$HOME/bin:"*) ;; *) echo "Note: ~/bin is not on your PATH yet; the new terminal adds repo-guard through the shell line." ;; esac
echo "Optional: OSV-Scanner for wider package checks: https://google.github.io/osv-scanner/installation/"
echo "Force-push protection (you switch it): repo-guard protect-repos   (status) · --apply (ON) · --disable-all (OFF)"
