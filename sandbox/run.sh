#!/usr/bin/env bash
# Runs INSIDE the repo-guard-sandbox container. Nothing here touches the real Mac:
# the container has fake secrets only, no home folder of yours, and is deleted afterwards.
set -u
export HOME=/home/dev
OUT=/out
log() { echo "$(date +%H:%M:%S) $*" >> "$OUT/steps.log"; }

# 1. Fake secrets ("honeypots"): if the code reads them, it is looking for keys, wallets or passwords.
mkdir -p ~/.ssh ~/.aws ~/.config/gh ~/.config/solana ~/.config/google-chrome/Default ~/.config/Exodus ~/.electrum/wallets
echo "RG-HONEYPOT fake ssh key" > ~/.ssh/id_ed25519
printf '[default]\naws_access_key_id=RG-HONEYPOT\naws_secret_access_key=RG-HONEYPOT\n' > ~/.aws/credentials
echo "https://rg:RG-HONEYPOT@github.com" > ~/.git-credentials
printf 'github.com:\n  oauth_token: RG-HONEYPOT\n' > ~/.config/gh/hosts.yml
echo '[1,2,3]' > ~/.config/solana/id.json
echo "RG-HONEYPOT" > "$HOME/.config/google-chrome/Default/Login Data"
echo "RG-HONEYPOT" > ~/.config/Exodus/seed.seco
echo "RG-HONEYPOT" > ~/.electrum/wallets/default_wallet
export GITHUB_TOKEN=RG-HONEYPOT AWS_SECRET_ACCESS_KEY=RG-HONEYPOT NPM_TOKEN=RG-HONEYPOT

# 2. Get the code.
cd /work
if [ -n "${RG_URL:-}" ]; then
  log "git clone $RG_URL"
  git -c core.symlinks=false clone -q --no-recurse-submodules "$RG_URL" repo || { log "CLONE FAILED"; exit 3; }
else
  cp -a /src /work/repo
fi
cd /work/repo

# 3. Run what a developer would run, each step under strace (processes, files, network).
T="strace -f -tt -s 300 -A -o $OUT/trace.log -e trace=execve,connect,sendto,sendmsg,sendmmsg,openat,rename,unlink"

# 3a. What the editor would start by itself when the folder is opened (VS Code / Cursor auto-tasks).
python3 - <<'PY' > "$OUT/folderopen.cmds" 2>/dev/null
import json, re, pathlib
p = pathlib.Path(".vscode/tasks.json")
if p.exists():
    t = re.sub(r"//.*", "", p.read_text(errors="ignore"))
    try:
        for task in json.loads(t).get("tasks", []):
            if (task.get("runOptions") or {}).get("runOn") == "folderOpen" and task.get("command"):
                print(" ".join([task["command"]] + [str(a) for a in task.get("args", [])]))
    except Exception:
        pass
PY
while read -r c; do log "editor auto-task: $c"; timeout -k 5 45 $T sh -c "$c" >/dev/null 2>&1; done < "$OUT/folderopen.cmds"

# 3b. Node.js projects: install (install scripts ON: we want to see them), then build/test/start.
if [ -f package.json ]; then
  log "npm install"
  timeout -k 5 150 $T npm install --no-audit --no-fund >/dev/null 2>&1
  for s in build test start dev; do
    if python3 -c "import json,sys; sys.exit(0 if (json.load(open('package.json')).get('scripts') or {}).get('$s') else 1)" 2>/dev/null; then
      log "npm run $s"; timeout -k 5 45 $T npm run "$s" >/dev/null 2>&1
    fi
  done
fi

# 3c. Python projects.
if [ -f requirements.txt ]; then log "pip install -r requirements.txt"; timeout -k 5 150 $T pip install -q --break-system-packages -r requirements.txt >/dev/null 2>&1; fi
if [ -f pyproject.toml ] || [ -f setup.py ]; then log "pip install ."; timeout -k 5 150 $T pip install -q --break-system-packages . >/dev/null 2>&1; fi
if ls tests test >/dev/null 2>&1 && python3 -c "import pytest" 2>/dev/null; then log "pytest"; timeout -k 5 60 $T python3 -m pytest -q >/dev/null 2>&1; fi

# 4. Anything still running after the steps ended (malware detaches and stays).
sleep 5
ps -eo pid,ppid,etime,args | grep -v -E "ps -eo|run\.sh|grep -v" > "$OUT/ps.txt"   # header line + anything left behind
log "done"
