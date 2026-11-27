#!/usr/bin/env bash
# Tests the Linux install of repo-guard (and of the Claude Code hook) in a throwaway Ubuntu 24.04 container.
# Run on any machine with Docker:   bash tests/linux-test.sh [path to claude-skills, default ~/claude-skills]
# Both folders are mounted read-only; the container is removed at the end. Nothing on this machine changes.
# There is no Docker inside the container, so repository scans there stop with "NOT CHECKED" (3): that is checked too.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SK="$(cd "${1:-$HOME/claude-skills}" && pwd)"
docker run --rm -v "$ROOT:/src/repo-guard:ro" -v "$SK:/src/claude-skills:ro" ubuntu:24.04 bash -c '
  set -e
  apt-get update -qq >/dev/null && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq python3 git cron ca-certificates >/dev/null
  useradd -m -s /bin/bash tester
  cp -r /src/repo-guard /home/tester/repo-guard
  mkdir -p /home/tester/claude-skills && cp -r /src/claude-skills/hooks /home/tester/claude-skills/
  chown -R tester: /home/tester
  su - tester -c "bash /home/tester/repo-guard/tests/linux-checks.sh"
'
