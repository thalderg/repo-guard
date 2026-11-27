# repo-guard manual

**Protecting your machine and your GitHub repositories from poisoned code — by hand, with repo-guard, and with AI-agent hooks.**

Written 27 November 2026. Works on **macOS, Linux and Windows**. Built and tested on macOS; the Linux and Windows installers were added the same day (what was tested on which system: §9).

---

## Contents

1. [Why: what happened](#1-why-what-happened)
2. [The idea: four layers](#2-the-idea-four-layers)
3. [The manual way, step by step](#3-the-manual-way-step-by-step)
4. [The automated way: repo-guard](#4-the-automated-way-repo-guard)
5. [The hook way: AI coding agents (Claude Code and others)](#5-the-hook-way-ai-coding-agents)
6. [When repo-guard cannot check (code 3): why, and what you can do](#6-when-repo-guard-cannot-check-code-3)
7. [Caveats and limitations](#7-caveats-and-limitations)
8. [Where everything lives, and how to undo it](#8-where-everything-lives-and-how-to-undo-it)
9. [What was tested](#9-what-was-tested)
10. [Sources](#10-sources)

---

## 1. Why: what happened

**PolinRider** is a malware campaign aimed at software developers, attributed (by OpenSourceMalware and Socket; no government statement) to North Korea's Lazarus Group. **It is not new, but it is active right now:** the earliest known samples are from May 2025 and researchers named it in March 2026. The news of 26–27 November 2026 is about a **new wave** in October and November 2026, and it was still going on when this manual was written.

**Timeline** (from the ThreatDefence advisory of 27 November 2026, which collects the researchers' reports; §10):

| Date | What happened |
|---|---|
| May 4, 2025 | Hijacked npm packages (`itsa…`) published: the earliest known samples. (Q-Pulse traces the Python loader back to February 2025.) |
| November 2025 | A developer first reports the hidden code in a repository. |
| March 8, 2026 | OpenSourceMalware names the campaign PolinRider: 675 infected repositories. |
| April 2026 | New tricks: the VS Code task that runs when a folder is opened, and fake font files. OpenSourceMalware: 1,951 repositories (April 11). |
| June–July 2026 | Spreads to Go modules and PHP (Packagist). 4,367 repositories (July 9). July 25: the loader starts reading its server address from Ethereum transactions. |
| September 18, 2026 | US, Japanese, Australian and German agencies warn about the North Korean group behind "Contagious Interview" (fake job interviews): at least 30,000 devices infected in 100+ countries from December 2025 to July 2026. That advisory does not name PolinRider. |
| **October 19, 2026** | **New wave starts:** poisoned commits force-pushed into open pull requests of real projects (AsyncAPI, CircuitVerse, Open Food Facts). |
| October 21, 2026 | A fake "HuntRole" VS Code extension is published on the marketplace (removed by November 24). |
| November 3–4, 2026 | Hijacked maintainer accounts publish 12 poisoned npm releases; npm removes them within about 22 hours. |
| November 9, 2026 | Apiiro counts **at least 7,609 infected repositories across 2,330 accounts**. |
| November 12–13, 2026 | npm replaces the look-alike Tailwind packages (fake recruiter "AccuraSoftHire") with security placeholders. |
| November 24, 2026 | SafeDep finds a new Python version of the loader in 375 repositories (370 pushed in November). |
| **November 25, 2026** | GitHub suspends the account behind the poisoned pull requests; CircuitVerse deletes 40 installers built from them. **The attacker posts a new server address, and new poisoned packages appear on November 25 and 26.** |
| November 26–27, 2026 | StepSecurity, The Hacker News and ThreatDefence publish: this is the news that reached Claude Checks (story #214). |

**What this means for you:** the old lists (March–July) do not contain the November wave, and the attacker was still publishing on November 25–26. Apiiro also found 1,949 repositories infected **again** after they had been cleaned and publicly listed. This is why repo-guard checks the content of every repository, not only the lists, and why the lists must be refreshed (`repo-guard update-lists`, also weekly).

**How a developer gets infected** (any one is enough):
- a fake job "take-home assignment" from a recruiter (names used: HuntRole, AccuraSoftHire);
- a poisoned package: hijacked releases of real npm packages, or look-alike packages imitating Tailwind CSS plugins. The code runs when the package is **loaded**, not when it is installed, so `npm install --ignore-scripts` does **not** stop it;
- building, testing or **opening** an already infected repository, fork or pull request.

**Where the loader hides** (built to pass a quick code review):
- on the last line of a build config file (`postcss.config.mjs`, `tailwind.config.js`, `eslint.config.mjs`, `next.config.mjs`, `vite.config.js`, `babel.config.js`, `jest.config.js`, `webpack.config.js`), after 250–2,000 spaces, so it is off the right edge of the screen;
- in fake font files that are really JavaScript (`fa-solid-400.woff2`, `fa-brands-400.ttf`, `.llf`, `.lkf`, `.orc`);
- in `init` or `api.js`, with `node init &&` added in front of the `package.json` scripts;
- in `.vscode/tasks.json`, as a task that runs **when the folder is opened**;
- in Python projects, as a 58-line file in `utils/` (`session.py`, `transport.py`, `clients.py`, `http_session.py`, `net.py`), or in `conftest.py`, which pytest runs automatically.

**What it does:** steals environment variables (cloud keys, tokens), browser passwords and cookies, wallet and password-manager extensions, `~/.git-credentials`, the GitHub CLI token, `~/.npmrc`, SSH keys, AWS credentials, the macOS keychain; installs a remote-access backdoor; survives by patching **npm's own `lib/cli.js`** (every npm command restarts it) and editor/Discord startup files; reads its server address from **Ethereum transactions**, which cannot be taken down.

**How it spreads:** a script (`temp_auto_push.bat`) sets the clock back, rewrites your latest commit with `git commit --amend --no-verify`, and **force-pushes** it with your saved GitHub login. The poisoned commit keeps your name and the original date, so your history looks untouched. Everyone who builds your repository next is infected.

**Why it matters for AI coding agents:** an agent that clones a repository and runs `npm install`, `npm run dev` or `pytest` does exactly what the loader needs, on a machine full of keys.

## 2. The idea: four layers

| Layer | Question it answers | By hand | Automated |
|---|---|---|---|
| **1. Check before download** | Is this repository or package known-bad or odd? | §3.1–3.4 | `repo-guard scan`, the git/gh shortcuts, the AI hook |
| **2. Run untrusted code only in isolation** | If it is bad in a way nobody knows yet, can it reach my keys? | §3.5 | `repo-guard sandbox` |
| **3. Check the machine regularly** | Did something get through? | §3.6 | weekly `repo-guard machine-scan` |
| **4. Protect your own repositories** | Can stolen logins rewrite my history? | §3.7–3.8 | `repo-guard protect-repos`, editor settings |

The checks (layer 1) catch what is **known**. The sandbox (layer 2) protects against what is **not** known, but only when you **run** code. They complement each other: neither replaces the other.

## 3. The manual way, step by step

This is what a careful developer does without any tool. repo-guard automates exactly these steps, so this section is also the explanation of what it checks.

### 3.1 Before you download: look at the repository on GitHub

1. **The owner.** Open the owner's profile. A new account (weeks old), few followers, a name close to a famous one (`anthropic` instead of `anthropics`) are warning signs. Recruiter companies you cannot verify are a warning sign on their own.
2. **Known-bad lists.** Search the owner and the repository in OpenSourceMalware's lists (CSV files in https://github.com/OpenSourceMalware/PolinRider). "Not listed" proves nothing: the lists lag behind.
3. **Rewritten history.** On the repository page, open **Insights → Activity** (or `https://github.com/<owner>/<repo>/activity`) and filter for force pushes. Recent force-pushes on the main branch are how PolinRider hides its commits. They are also normal for some owners.
4. **File names**, in the file list on GitHub: `temp_auto_push.bat`, `config.bat`, `branch_structure.json` (PolinRider's spreading scripts), font files named like `fa-solid-400.woff2` in a project that should not need them, `.vscode/tasks.json`.

### 3.2 Download safely

1. Clone into a separate folder that your editor does **not** open, for example `~/untrusted/`.
2. Do **not** open the folder in VS Code or Cursor yet, do **not** run `npm install`, `npm run …`, `pip install`, `pytest` or anything else in it.
3. Clone without submodules (the default). If `.gitmodules` exists, check those repositories too.
4. Background: even `git clone` itself has had security holes (CVE-2024-32002: a malicious repository with submodules could run code during the clone, on Macs too; fixed in git 2.45.1 and later). Keep git up to date (`git --version`).

### 3.3 Read before you run (the advisory's own commands)

Run these in the root of the cloned repository. They **only read**.

```bash
# code hidden after a long run of spaces or tabs, on every branch
git grep -nE ';[[:blank:]]{200,}[^[:space:]]' $(git for-each-ref --format='%(refname)' refs/heads refs/remotes) -- '*.js' '*.mjs' '*.cjs' '*.ts' init
# a start hook in package.json
grep -rnE '"(build|dev|start|test)":[[:space:]]*"node (api\.js|init) &&' --include=package.json .
# editor tasks that start by themselves
grep -rl '"runOn": *"folderOpen"' --include=tasks.json .
# fake fonts
find . -path '*/fonts/*' \( -name '*.lkf' -o -name '*.lfk' -o -name '*.orc' -o -name '*.llf' \)
# the spreading scripts in the history
git log --all --oneline -- branch_structure.json temp_auto_push.bat
# the Python loader
grep -rniE '0x3b1574417524c11a7403c4b232cacbb320ccebc6|getAddressTransactions|eth_getTransactionByHash' --include='*.py' .
grep -rnE '^import utils\.(net|clients|http_session|transport|session)\b' --include='*.py' .
find . -name conftest.py -exec grep -l 'NamedTemporaryFile' {} +
```

Then look for things that are not PolinRider-specific but are common in malware:
- `package.json` scripts that run on install: `preinstall`, `install`, `postinstall`, `prepare`;
- a README that tells you to paste `curl … | bash` or a PowerShell `iex` command;
- very long lines in source files (`awk 'length > 3000 {print FILENAME": line "FNR}' $(git ls-files '*.js' '*.ts' '*.py')`);
- large encoded blocks, `eval(atob(…))`, `new Function(…)`, `exec(base64.b64decode(…))`;
- calls to public blockchain services (`api.ethplorer.io`, `*.publicnode.com`, `api.trongrid.io`…) in a project that has nothing to do with crypto;
- program files (`.exe`, `.dll`, `.so`, `.dylib`, Mach-O/ELF binaries) inside a source repository.

### 3.4 Check the packages

1. Look up the packages in the lockfile (`package-lock.json`, `yarn.lock`, `pnpm-lock.yaml`, `requirements.txt`) on https://osv.dev. Entries whose id starts with `MAL-` are malicious packages (they come from the OpenSSF Malicious Packages project).
2. Or install the free scanner: `brew install osv-scanner`, then `osv-scanner scan source -r <folder>`.
3. Also compare with the advisory's list of hijacked versions and look-alike packages (§10): on 27 November 2026, 3 of the 19 PolinRider packages I sampled were **not yet** in OSV.

### 3.5 Run unknown code only in isolation

Two ways that are not painful:

- **GitHub Codespaces (easiest):** on the repository page, **Code → Codespaces → Create codespace on main**. A full VS Code opens in the browser, on a throwaway cloud machine with none of your keys. Personal accounts get free monthly hours (see the billing page in §10). Best for take-home assignments. The codespace has its own GitHub token, limited to that repository.
- **A local container:** `docker run --rm -it --network none -v "$PWD":/src:ro node:22 bash`, then copy `/src` somewhere inside the container and work there. No access to your home folder, no internet. (repo-guard's `sandbox` does this for you, with monitoring; §4.4.)

Never run take-home assignments or code from strangers on a machine that holds work access, wallets or production keys.

### 3.6 Check your computer

These commands only read. **Do not run `npm` on a machine you suspect**: if npm's own files are patched, any npm command restarts the malware.

**macOS and Linux** (the advisory's own checks; on Linux, editors and Discord live in `/usr/share` or `/opt` instead of `/Applications`):

```bash
ls -la ~/.node_modules/.npm-ws* 2>/dev/null
find / -xdev -path '*/npm/lib/cli.js' 2>/dev/null | xargs grep -l -E 'M260630A|NPM_WS_SHIM' 2>/dev/null
find ~ /Applications /usr/share /opt \( -name '*.inz.cjs' -o -name '*.inz.orig' -o -name '*.inz.tmp' \) 2>/dev/null
ls -la /tmp/tmp7A863DD1.tmp /tmp/tmp7A863DD6.tmp 2>/dev/null
ps axww -o pid,ppid,lstart,command | grep -E "_t_s|_H2|global\['r'\]=require" | grep -v grep
code --list-extensions | grep -i huntrole
```

**Windows** (PowerShell; the same checks translated to Windows paths. The advisory describes macOS and Linux, so the Windows paths are an assumption, not confirmed):

```powershell
Get-ChildItem "$HOME\.node_modules" -Filter '.npm-ws*' -Force -ErrorAction SilentlyContinue
Get-ChildItem "$env:APPDATA\npm", "$env:ProgramFiles\nodejs" -Recurse -Filter cli.js -ErrorAction SilentlyContinue | Where-Object FullName -like '*\npm\lib\cli.js' | Select-String 'M260630A|NPM_WS_SHIM' -List
Get-ChildItem $HOME, $env:ProgramFiles -Recurse -Force -Include *.inz.cjs, *.inz.orig, *.inz.tmp -ErrorAction SilentlyContinue
Get-ChildItem $env:TEMP -Filter 'tmp7A863DD*.tmp' -ErrorAction SilentlyContinue
Get-CimInstance Win32_Process | Where-Object CommandLine -match "_t_s|_H2|global\['r'\]=require"
code --list-extensions | Select-String huntrole
```

No output means nothing found. **A hit on any of the first four lines means the machine is infected.** Then, in this order:
1. Stop the hidden process (`kill <pid>`; Windows: `Stop-Process -Id <pid> -Force`), move the files away.
2. Remove Node.js and npm and reinstall them (a patched `cli.js` cannot be trusted).
3. **From a clean device**, change and revoke everything the machine could read: GitHub password, personal access tokens, SSH keys, OAuth and GitHub App grants, npm tokens, cloud and database credentials, every `.env` value, browser-saved passwords; move crypto to new wallets.
4. Clean your repositories **from a clean machine** or GitHub's web editor (a fix pushed from an infected machine gets overwritten: researchers saw 9 of 16 cleanup commits overwritten).
5. Tell collaborators and fork owners.

### 3.7 Protect your repositories: block force-pushes

The malware spreads by force-pushing with your saved login. A **ruleset** on GitHub blocks that on the main branch. **Normal pushes are not affected**; only rewriting history (`git push --force` after `--amend` or a rebase) on the protected branch is blocked.

By hand, for each repository (free on public repositories; on private ones it needs GitHub Pro or a paid plan):
1. Repository → **Settings → Rules → Rulesets → New ruleset → New branch ruleset**.
2. Name: `no force-push on main`. Enforcement status: **Active**.
3. Target branches: **Add target → Include default branch**.
4. Rules: tick **Restrict deletions** and **Block force pushes**.
5. **Create**.

When you really need a force-push (removing a leaked secret from history, cleaning commits): set the ruleset's enforcement to **Disabled**, push with `git push --force-with-lease`, set it back to **Active**. Do not add yourself to a bypass list: the malware pushes with *your* login, so any exception for you is an exception for it.

Limits: GitHub has no account-wide setting for personal accounts (one ruleset per repository); a stolen token with admin rights could switch the rule off; other branches stay unprotected.

### 3.8 Editor settings (VS Code and Cursor)

What you lose: **nothing you normally use.** Tasks still run when you start them; only tasks that start **by themselves** when a folder opens are stopped. Workspace Trust asks once per new folder "Do you trust the authors?"; until you say yes, tasks, debugging and some extensions are paused in that folder only.

**This step is manual on every system: no installer does it.** Why: the editors' settings file may contain comments and your own settings, and the editor rewrites it while it is open; an automatic edit could break it. It takes two minutes, once per editor.

Steps (do it in VS Code, then the same in Cursor, which is built on VS Code):
1. Open the editor.
2. Press **Cmd+Shift+P** (Windows and Linux: **Ctrl+Shift+P**).
3. Type **Preferences: Open User Settings (JSON)** and press Enter. A file named `settings.json` opens.
4. Look for `task.allowAutomaticTasks` and `security.workspace.trust.enabled` in it (Cmd+F / Ctrl+F).
   - If a line is already there: change only its value to the value below.
   - If not: add the line inside the outer `{ }`.
   ```json
   "task.allowAutomaticTasks": "off",
   "security.workspace.trust.enabled": true
   ```
   Every line except the last needs a comma at its end. If the file was empty, it must look like this:
   ```json
   {
     "task.allowAutomaticTasks": "off",
     "security.workspace.trust.enabled": true
   }
   ```
5. Save (**Cmd+S**; Windows and Linux: **Ctrl+S**). If the editor underlines something in red, a comma is missing or extra: fix it and save again.
6. Check: open Settings (**Cmd+,** / **Ctrl+,**), search `allowAutomaticTasks`: it shows **off**. Search `workspace trust enabled`: it is ticked.
7. Repeat steps 1–6 in Cursor.
8. From now on, when you open an unknown folder, choose **"No, I don't trust the authors"** (Restricted Mode) until you have checked it (`repo-guard scan <folder>`).

Where the file is, if you prefer to edit it directly (close the editor first):

| | VS Code | Cursor |
|---|---|---|
| macOS | `~/Library/Application Support/Code/User/settings.json` | `~/Library/Application Support/Cursor/User/settings.json` |
| Linux | `~/.config/Code/User/settings.json` | `~/.config/Cursor/User/settings.json` |
| Windows | `%APPDATA%\Code\User\settings.json` | `%APPDATA%\Cursor\User\settings.json` |

Undo: delete the two lines, or set `"task.allowAutomaticTasks": "on"`.

## 4. The automated way: repo-guard

repo-guard (`~/code/repo-guard`) automates §3.1–3.8. One command, one set of rules, the same exit codes for you, your shell and AI agents.

### 4.1 Install

No administrator rights are needed on any system. Every installer does the same five steps:
1. puts `repo-guard` on your PATH (`~/bin`);
2. builds the two container images `repo-guard-scan` and `repo-guard-sandbox` (if Docker is not running yet, they are built at first use);
3. adds the git/gh clone shortcuts (§4.3);
4. registers the weekly machine scan, Sundays at 10:00 (§4.6);
5. downloads the known-bad lists.

Running it again is safe: it replaces its own lines and does not add them twice.

**macOS**
1. Install Docker Desktop (https://docs.docker.com/desktop/setup/install/mac-install/) and start it.
2. Install and log in to the GitHub CLI: `brew install gh`, then `gh auth login`.
3. Download repo-guard and install it:
   ```bash
   git clone https://github.com/thalderg/repo-guard ~/code/repo-guard
   cd ~/code/repo-guard && ./install.sh
   ```
4. Open a new terminal.

**Linux (Ubuntu, Debian, Fedora, …)**
1. Install Python 3 and Git: `sudo apt install python3 git` (Fedora: `sudo dnf install python3 git`).
2. Install Docker Engine (https://docs.docker.com/engine/install/) or Docker Desktop for Linux, and allow your user to use it: `sudo usermod -aG docker $USER`, then log out and in. Check: `docker info` works without `sudo`.
3. Install and log in to the GitHub CLI (https://github.com/cli/cli/blob/trunk/docs/install_linux.md), then `gh auth login`.
4. Download repo-guard and install it (same commands as macOS).
5. Open a new terminal.

The weekly scan uses a **systemd user timer** (check: `systemctl --user list-timers`); without systemd it uses **cron** (check: `crontab -l`). A systemd user timer runs only while you are logged in; to run it also when you are logged out: `sudo loginctl enable-linger $USER`.

**Windows 10/11**
1. Install the requirements (in PowerShell; or download them from their websites):
   ```powershell
   winget install Python.Python.3.12
   winget install Git.Git
   winget install GitHub.cli
   winget install Docker.DockerDesktop
   ```
   Start Docker Desktop once (it uses WSL 2; follow its first-start steps). Then `gh auth login` in a new PowerShell.
2. Download repo-guard and install it:
   ```powershell
   git clone https://github.com/thalderg/repo-guard $HOME\code\repo-guard
   cd $HOME\code\repo-guard
   powershell -ExecutionPolicy Bypass -File .\install.ps1
   ```
3. Open a new PowerShell (or Git Bash) window.

On Windows the installer writes `~\bin\repo-guard.cmd` (for PowerShell and cmd) and `~/bin/repo-guard` (for Git Bash), and adds `~\bin` to your user PATH. The shortcuts go into your PowerShell profiles. If PowerShell blocks profile scripts on your computer (execution policy `Restricted`, the Windows default), the installer tells you; allowing your own local scripts is your decision: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.

**After the installer, on every system, by hand:** the VS Code / Cursor settings (§3.8; no installer changes editor settings), and, when you decide, force-push protection (`repo-guard protect-repos --apply`, §4.7).

Optional on every system: OSV-Scanner for wider package checks (https://google.github.io/osv-scanner/installation/; macOS: `brew install osv-scanner`).

### 4.2 `repo-guard scan` — check before download

```bash
repo-guard scan owner/repo        # or https://github.com/owner/repo, or a local folder
```

What happens, in order; it stops at the first known-bad result:

1. **Lookup, nothing downloaded** (GitHub API through `gh`): the repository and owner against OpenSourceMalware's lists (refreshed daily); the owner account's age; every file **name** on the default branch (spreading scripts, fake-font names); force-pushes in the last month.
2. **Download and read inside a throwaway container** (`repo-guard-scan`: no capabilities, no access to your home folder, memory and process limits; git clone without submodules and without symlinks). Then the content checks:

   | Known bad → **2** | Odd → **1** |
   |---|---|
   | PolinRider loader signatures, on every branch | install scripts in `package.json` (`preinstall/install/postinstall/prepare`) |
   | code hidden after 200+ spaces, on every branch | editor tasks that start when the folder opens |
   | a "font" file that contains JavaScript | a README that pipes a download into a shell |
   | `node init &&` / `node api.js &&` start hooks | code that decodes hidden text and runs it, or starts detached processes |
   | the spreading scripts, in the files or the history | large encoded blocks; very long lines |
   | `config.bat` hidden in `.gitignore` | calls to public blockchain services |
   | the Python loader (Ethereum lookups, the wallet address) | program files in a source repository; submodules (not downloaded) |
   | | the Python `utils` import names; `conftest.py` writing temp files; a font that does not start like a font |

3. **Packages** from the lockfiles: the advisory's list (`data/known-bad-packages.txt`) and the OSV malicious-package database (`MAL-` entries). A package whose *every* version is malicious (look-alikes) → 2; a package where only some versions were bad and no version is pinned → 1.

The result shows each finding with the file and the reason, the owner (trusted or not), and a report saved in `~/.repo-guard/reports/`. `--json` for programs, `--deep` for stricter limits, `--keep` to keep the checked copy.

### 4.3 Automatic check on every clone (shell shortcuts)

After install, in any new terminal, `git clone …` and `gh repo clone …` first run `repo-guard clone-check`:
- 0 → the real clone runs;
- 1 → the findings are shown and you are asked "Continue with the download anyway? [y/N]";
- 2 or 3 → nothing is downloaded.

Skip once on purpose: `RG_SKIP=1 git clone …` (PowerShell: `$env:RG_SKIP=1; git clone …; $env:RG_SKIP=$null`). The shortcuts work in interactive **zsh and bash** (macOS, Linux, Git Bash on Windows) and in **PowerShell** (Windows); see §7 for what they do not cover.

### 4.4 `repo-guard sandbox` — run it and watch what it does

```bash
repo-guard sandbox owner/repo           # internet on, fake secrets only
repo-guard sandbox owner/repo --offline # no internet at all
```

1. A deep static scan first. If it already finds known-bad code, the sandbox does not run (unless `--force`).
2. A throwaway container (`repo-guard-sandbox`: Node 22, Python 3, strace; no capabilities except tracing; 2 GB RAM, 2 CPUs; deleted afterwards) gets **fake secrets** ("honeypots"): an SSH key, AWS credentials, `.git-credentials`, a GitHub CLI token, a Solana key, Chrome "Login Data", Exodus and Electrum wallets, and fake tokens in the environment.
3. It does what a developer would do, each step traced (programs started, files opened, network connections and name lookups): the editor's auto-start tasks; `npm install` (install scripts **on**, on purpose), then `npm run build/test/start/dev` if they exist; `pip install -r requirements.txt` / `pip install .`; `pytest` if available.
4. It reports:
   - **2** if the code read a fake secret, contacted a blockchain service PolinRider uses, or wrote a PolinRider persistence file;
   - **1** for connections to servers an install does not need, files written outside the project, odd programs (`curl`, `wget`, `nc`, `osascript`, `node -e`…), or processes left running after the steps ended.
5. Time: about 10–60 seconds for a normal repository; up to about 3 minutes when the code leaves a process behind (each step has a time limit).

### 4.5 Trusted owners

`repo-guard trusted` lists them; `repo-guard trust <owner>` / `untrust <owner>`. Starting list: `thalderg` and 13 GitHub-verified organizations (anthropics, openai, google, microsoft, n8n-io, nodejs, python, vercel, docker, github, huggingface, ollama, modelcontextprotocol). **Trusted only removes the "use the sandbox" reminder; the full scan always runs.** Exact names only; look-alikes are not trusted.

### 4.6 Weekly machine scan

Sundays at 10:00, or at the next start if the computer was off or asleep:

| System | Runs with | Folders searched |
|---|---|---|
| macOS | launchd job `com.repo-guard.weekly` | home folder, `/opt/homebrew`, `/usr/local`, `/Applications`, `/usr/share` |
| Linux | systemd user timer `repo-guard-weekly.timer`, else a cron line | home folder, `/usr/local`, `/usr/lib`, `/usr/share`, `/opt` |
| Windows | Task Scheduler task `repo-guard weekly scan` | home folder (with AppData), `Program Files`, `Program Files (x86)` |

It runs the six checks of §3.6, and:
- **moves** what it finds to `~/.repo-guard/machine-quarantine/<date>/` with permissions removed (it does not delete: evidence is kept, and nothing is lost if it was a false alarm);
- stops the hidden process, uninstalls the fake editor extension;
- writes `~/security-alerts.log` (what was found, what was moved where, what to do now) and shows a notification (macOS: Notification Center; Linux: `notify-send` if your desktop has it; Windows: a message box);
- logs every run (clean or not) to `~/.repo-guard/machine-scan.log`;
- refreshes the known-bad lists and, if you enabled it, switches force-push protection back on wherever it is off.

Run it now by hand: `repo-guard machine-scan` (read-only) or `repo-guard machine-scan --quarantine`.

### 4.7 Force-push protection for all your repositories: you switch it

repo-guard never switches it by itself the first time: **you** decide, with one command, on any system.

```bash
repo-guard protect-repos                 # STATUS: which repositories are ON and which are OFF (changes nothing)
repo-guard protect-repos --apply         # ON everywhere; from then on the weekly job keeps it on and adds it to new repositories
repo-guard protect-repos --disable-all   # OFF everywhere; the weekly job stops re-applying it
```

The status looks like this:

```text
thalderg: 12 repositories (archived ones are skipped).
ON  (force-push blocked) 0: none
OFF (force-push allowed) 12: thalderg/business-card; thalderg/claude-skills; …
Switch ON everywhere: repo-guard protect-repos --apply
```

Needs the GitHub CLI logged in as the owner (`gh auth login`). Archived repositories are skipped (GitHub does not allow changes to them).

When **you** need a force-push on one repository:

```bash
repo-guard force-push-window owner/repo --reason "remove leaked .env from history"
```

It switches the rule off on that repository only, writes the reason to `~/.repo-guard/force-push-windows.log`, waits until you press Enter (or 10 minutes, `--minutes N`), and switches it back on. If the window is somehow left open, the weekly job closes it.

### 4.8 Reports and logs

| What | Where |
|---|---|
| every scan and sandbox report (JSON) | `~/.repo-guard/reports/` |
| machine-scan alerts | `~/security-alerts.log` |
| machine-scan history | `~/.repo-guard/machine-scan.log` |
| quarantined files | `~/.repo-guard/machine-quarantine/` |
| force-push windows | `~/.repo-guard/force-push-windows.log` |
| trusted owners | `~/.repo-guard/trusted-owners.txt` |

## 5. The hook way: AI coding agents

An AI coding agent runs shell commands on your behalf. A **hook** is a program the agent's tool runs automatically before (or after) each action. Unlike an instruction or a skill, a hook does not depend on the model remembering it.

### 5.1 Claude Code

Installed from `~/claude-skills/hooks/repo-guard`: `./install.sh` on macOS and Linux, `powershell -ExecutionPolicy Bypass -File .\install.ps1` on Windows (install repo-guard first). It adds a `PreToolUse` hook on `Bash` in `~/.claude/settings.json`, next to your existing hooks, and the `repo-guard-sandbox` skill.

Before every shell command, the hook checks whether it downloads code (`git clone`, `gh repo clone`, `git submodule add`, `npm/pnpm/yarn/bun install|add <pkg>`, `npx`, `bunx`, `pip install`, `uv add`, `uvx`, `pipx`, `curl … | bash`). If it does, it runs `repo-guard check-command` and decides:

| repo-guard | Claude Code |
|---|---|
| 0 clean | the command runs, nothing shown |
| 1 odd | **ask**: you see the findings in the permission prompt and approve or refuse |
| 2 known bad | **deny**: blocked; Claude is told not to work around it |
| 3 not checked | **deny**: blocked; Claude is given the reason and what you can do |

Every other command passes untouched. Then the **skill** (`repo-guard-sandbox`) takes over: Claude explains each finding in plain words and asks "Run it in the sandbox first?". Only on your **yes** does it run `repo-guard sandbox <target>` and report what the code did, with the sandbox's limits. It never runs untrusted code outside the sandbox and never works around a block.

Turn it off for one session: `REPO_GUARD_HOOK_OFF=1` in the environment. Remove: `uninstall.sh` (Windows: `uninstall.ps1`) in the same folder. On Windows the hook entry is `"<python.exe>" "<…>/pretooluse.py"` with forward slashes, so it works whether Claude Code runs it through cmd or Git Bash; the skill is linked with a directory junction (no administrator rights needed).

### 5.2 Any other AI tool with hooks

The decision is a plain command, not tied to Claude:

```bash
repo-guard check-command --json "<the shell command the agent wants to run>"
# exit 0 allow · 1 ask the user · 2 block · 3 block (could not check)
# JSON: for every repository/package checked: verdict, findings with "why", and "fix" when it could not check
```

To wire it into another tool:
1. Find its "before shell command" hook in its documentation (Cursor: https://cursor.com/docs/agent/hooks).
2. Write a small adapter (copy `claude-code/pretooluse.py`): read the command the tool sends, call `repo-guard check-command --json`, and answer in the tool's own format: 0 → allow, 1 → ask, 2 and 3 → deny, with the findings as the message.
3. Field names and file locations differ between tools and versions: check the tool's own documentation.

## 6. When repo-guard cannot check (code 3)

"Could not check" is never treated as "probably fine": the download is blocked and nothing is put in your folders. Each result says **why** and **what you can do**, so you can decide whether a workaround is worth it.

| Why | What you can do |
|---|---|
| Docker is not running (the check runs inside a container) | macOS: start Docker Desktop (`open -a Docker`). Windows: start Docker Desktop from the Start menu. Linux: `sudo systemctl start docker`, and make sure your user may use it (`sudo usermod -aG docker $USER`, then log out and in). Wait until it is running, run the command again. |
| The container image could not be built | Check your internet connection, then run the installer again (`install.sh`, or `install.ps1` on Windows). |
| The repository was not found, is private, or needs a login (repo-guard downloads **without** your GitHub login, on purpose, so a malicious repository cannot use it) | Check the spelling. For a private repository you trust (yours, your team's): clone it yourself into a folder you do not open yet, then `repo-guard scan <that folder>`. |
| No internet, or a wrong host name | Check the connection and the URL; run it again. |
| The download timed out, or took longer than 15 minutes (very large repository, slow network) | Clone it yourself into a folder you do not open yet, then `repo-guard scan <that folder>`. |
| The check returned no result (often: the repository is too large for the container's memory) | Run again with `--keep`; if it fails again, inspect the copy in `~/.repo-guard/quarantine/` with the commands of §3.3. |
| Docker ran out of disk space | Free disk space for Docker (Docker Desktop: Settings → Resources; Linux: `docker system df` shows what uses it). Do **not** use Docker prune commands without checking first: on a machine that runs other containers (here: n8n) they can remove their data. |
| An unexpected error | Run the same command again; if it repeats, keep the message and report it. |

Two lookups can fail **without** blocking; the report says so:
- **GitHub lookup skipped** (API rate limit, often when `gh` is not logged in): the content check still runs. Fix: `gh auth login`.
- **OSV lookup failed** (network): the advisory's package list was still checked, OSV was not. Fix: run it again later.

## 7. Caveats and limitations

Be clear about what this protects against and what it does not.

**Detection**
- The known-bad checks (code 2) catch **known** campaigns and markers. PolinRider changes its file names and markers often; a new variant may pass as clean or odd.
- The odd checks (code 1) are heuristics: they produce **false alarms** (install scripts are common in honest packages) and they miss things that are hidden well.
- The lists **lag**: OpenSourceMalware's public lists date from April and July 2026; Apiiro's November list of 7,600 repositories is not public; on 27 November, 3 of the 19 PolinRider packages I sampled were missing from OSV. The advisory's package list is built into `data/known-bad-packages.txt` and must be **updated by hand** when new advisories appear.
- There is no general look-alike (typosquat) detection: only the listed names are caught.
- Fully scanned: the default branch. On **all** branches: only hidden code, the loader signatures and the spreading scripts in the history.
- Files over 2 MB are skipped; repositories with over 60,000 files are only partly read.
- Submodules are not downloaded or checked (they are reported as odd).
- Non-GitHub hosts (GitLab, Bitbucket, self-hosted): the lookup step (lists, owner age, force-pushes, file names) is skipped; the content and package checks still run.
- Package checks read lockfiles (`package-lock.json`, `yarn.lock`, `pnpm-lock.yaml`, pinned `requirements*.txt`). A project **without** a lockfile is not package-checked; `npm install` with no package name (installing what `package.json` lists) is not checked by the hook.

**Downloads**
- The shell shortcut checks, then lets `git clone` download again. In the seconds between, the repository could change (a "time-of-check to time-of-use" gap).
- Private repositories are not downloaded by repo-guard (no credentials in the container, by design): they get code 3.
- The shortcuts work in **interactive zsh, bash and PowerShell** only. Scripts, cmd.exe, other shells, GUI git clients (GitHub Desktop, the clone button in VS Code/Cursor) and browser downloads are **not** checked automatically: use `repo-guard scan <folder>` afterwards, before opening the folder.

**Sandbox**
- Some malware detects containers and sandboxes and stays quiet (PolinRider skips hosts whose names look like sandboxes or build runners). **A quiet sandbox lowers the risk; it does not prove the code is clean.**
- It runs the usual steps only (editor auto-tasks, install, build, test, start, dev, pip, pytest) for a limited time. Code that triggers on another action, a date, or after a long wait is not exercised.
- It is a Linux container: macOS-only or Windows-only payloads do not run there.
- With internet on (the default), the code can really contact its servers; it only finds fake secrets, but it uses your internet connection. Use `--offline` when in doubt (installs then fail, but connection attempts are still recorded).
- Container isolation on macOS and Windows is strong (Docker Desktop runs containers in a Linux virtual machine), but container escapes have existed. On **Linux with Docker Engine**, containers share your computer's kernel: isolation is weaker. For very hostile code, a throwaway cloud machine (Codespaces) or a full VM is safer.
- On macOS and Linux the containers run under **your** user id (so the files they leave in `~/.repo-guard` stay yours), with no extra rights; on Windows under the image's own user.

**Weekly machine scan**
- It looks only for PolinRider's known traces. It is **not** an antivirus.
- macOS privacy protection may stop a background job from reading `~/Desktop`, `~/Documents` and `~/Downloads` unless you grant Full Disk Access to it; some Library folders are skipped on purpose.
- Linux: a systemd user timer runs only while you are logged in (unless "linger" is on, §4.1); the notification needs a desktop with `notify-send`.
- Windows: the advisory describes macOS and Linux traces only; the Windows checks use the same file names in Windows folders, which is an assumption. The task runs only while you are logged in, and a console window opens briefly. Temp, recycle-bin and app-package folders are skipped (the loader's temp files are checked by name).
- Moving files stops the malware from starting again, but **cannot undo theft**: a hit means change every secret from a clean device and reinstall Node.js/npm (§3.6).

**AI hooks**
- The hook sees **shell commands** only. Code fetched by other tools (web fetch, MCP tools, files you drag in) is not checked.
- Hooks can be switched off in settings by whoever controls the machine; the hook protects against mistakes and against an agent that follows its rules, not against someone with full control.
- Detection only as good as repo-guard (above).

**Force-push protection**
- Protects the default branch only; one ruleset per repository (no account-wide switch on personal accounts); free on public repositories, needs a paid plan on private ones.
- A stolen token with admin rights could switch it off; the weekly job switches it back on, but not instantly.

**Windows and Linux support**
- The Linux installer is tested by `tests/linux-test.sh` in a throwaway Ubuntu 24.04 container (without Docker inside it); the Windows installer has **not** been run on a real Windows machine yet (§9). Report anything that fails.

**The tool itself**
- repo-guard is code that runs on your machine and talks to GitHub, OSV and raw.githubusercontent.com (for the lists). Read it before trusting it: `bin/repo-guard`, `sandbox/run.sh`, `docker/*.Dockerfile`.
- It does not replace keeping software updated (git, Node.js, your editor), two-factor authentication, and short-lived tokens.

## 8. Where everything lives, and how to undo it

| Part | Location | Undo |
|---|---|---|
| repo-guard code | `~/code/repo-guard` | delete the folder after `uninstall.sh` |
| command | `~/bin/repo-guard` (link); Windows: `~\bin\repo-guard.cmd` and `~/bin/repo-guard` (Git Bash) | `uninstall.sh` / `uninstall.ps1` |
| container images | Docker: `repo-guard-scan`, `repo-guard-sandbox` | `uninstall.sh` / `uninstall.ps1` |
| git/gh shortcuts | one line ending with `# repo-guard` in `~/.zshrc` and/or `~/.bashrc`; Windows: in both PowerShell profiles (`Documents\WindowsPowerShell\…` and `Documents\PowerShell\Microsoft.PowerShell_profile.ps1`) and in `~/.bashrc` for Git Bash | `uninstall.sh` / `uninstall.ps1` |
| weekly job | macOS: `~/Library/LaunchAgents/com.repo-guard.weekly.plist`; Linux: `~/.config/systemd/user/repo-guard-weekly.{service,timer}` or a cron line ending with `# repo-guard`; Windows: Task Scheduler task `repo-guard weekly scan` | `uninstall.sh` / `uninstall.ps1` |
| state, reports, quarantine | `~/.repo-guard/` | delete by hand when no longer needed |
| alerts | `~/security-alerts.log` | delete by hand |
| Claude Code hook | entry in `~/.claude/settings.json` (backup `settings.json.bak-repo-guard`); script in `~/claude-skills/hooks/repo-guard/claude-code/` | `uninstall.sh` / `uninstall.ps1` in `~/claude-skills/hooks/repo-guard` |
| skill | link (Windows: junction) `~/.claude/skills/repo-guard-sandbox` | same uninstall script |
| GitHub rulesets | each repository → Settings → Rules | `repo-guard protect-repos --disable-all` (before uninstalling) |
| OSV-Scanner (optional) | where you installed it (macOS: Homebrew) | macOS: `brew uninstall osv-scanner`; else as installed |

## 9. What was tested

On this Mac, 27 November 2026, with real runs:
- your repository `thalderg/business-card`: clean (11 seconds);
- a repository on OpenSourceMalware's infected list: blocked at the lookup step, nothing downloaded;
- planted test repositories (`tests/make-fixtures.sh`): "bad" → known bad with 9 rules firing; "odd" → odd with 6 rules; "clean" → clean;
- the hook entry point on 9 typical commands (clone, gh clone, look-alike package, partly-bad package, normal packages, `pip -r`, `curl | bash`, `npx`, plain commands): all correct;
- the sandbox on a fake-stealer test repository (it reads a fake SSH key, looks up a blockchain service, writes the persistence file, leaves a process running): all four caught, known bad; on the clean test repository: clean, no false alarm;
- the weekly scan with planted fake leftovers in a test home folder: found, moved to quarantine, alert written; a real read-only scan of this Mac: clean;
- the Claude Code hook live: a look-alike package install was blocked before npm ran; the hook installer and uninstaller on a test home folder;
- the git clone shortcut: a clean clone goes through, the infected repository is refused.

After the Linux/Windows changes, again on this Mac (27 November 2026): the installer (run twice: one shortcut line each in `~/.zshrc` and `~/.bashrc`, launchd job reloaded); the git/gh shortcuts in new zsh and bash shells; the test repositories (bad → 2, odd → 1, clean → 0); the sandbox, now under your user id (fake stealer → 2 with all four behaviours caught; clean → 0); the weekly scan with planted traces in a test home folder (found, moved, alert written; clean afterwards); the Windows file search and quarantine names, simulated on the Mac; the new hook installer (adds one entry, keeps other hooks and settings, run twice without a duplicate; uninstall removes only its entry); the hook live (a known-bad install denied); `protect-repos` status (read only).

**Linux:** `tests/linux-test.sh` is ready but has **not** been run yet (it starts a container, which you run yourself). **Windows:** not run on a Windows machine; the PowerShell scripts have not even been syntax-checked (no PowerShell on this Mac).

Not tested live: the force-push protection (`protect-repos --apply` changes your GitHub repositories, so it waits for your go-ahead), the "ask" prompt in Claude Code for odd results, and the Cursor adapter (not written; §5.2 describes it).

## 10. Sources

Checked on 27 November 2026 (all links opened; two sites refuse automated checks and are marked).

**The campaign**
- ThreatDefence — *PolinRider Supply Chain Malware: Detection and Hunting* (27 Nov 2026; IOCs, repository and machine checks, remediation): https://threatdefence.com/article/polinrider-north-korea-github-npm-malware-hunting
- OpenSourceMalware — PolinRider dossier, `polinrider-scanner.sh`, lists of compromised repositories and owners: https://github.com/OpenSourceMalware/PolinRider
- The Hacker News — *North Korea-linked PolinRider poisons GitHub repositories* (26 Nov 2026; refuses automated checks, opens in a browser): https://thehackernews.com/2026/11/north-korea-linked-polinrider-poisons.html
- Quasar Cybertech Q-Pulse — PolinRider / NullReceiver, 7,600 GitHub repositories (26 Nov 2026): https://qpulse.quasarcybertech.com/news/9281/polinrider-nullreceiver-7-600-github
- Socket — public tracker of poisoned packages (refuses automated checks): https://socket.dev
- Claude Checks story #214 (27 Nov 2026 07:00 report and the bot conversation of 09:19), which started this work.

**Package and repository checks**
- OSV, the open source vulnerability database: https://osv.dev
- OSV-Scanner (Google, Apache-2.0): https://github.com/google/osv-scanner — documentation: https://google.github.io/osv-scanner/
- OpenSSF Malicious Packages (source of the `MAL-` entries): https://github.com/ossf/malicious-packages
- git CVE-2024-32002 (code run during clone): https://nvd.nist.gov/vuln/detail/CVE-2024-32002 — git advisory: https://github.com/git/git/security/advisories/GHSA-8h77-4q3w-gfgv

**GitHub**
- About rulesets: https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets
- Repositories REST API (includes "List repository activities", used for force-pushes): https://docs.github.com/en/rest/repos/repos
- Codespaces: https://docs.github.com/en/codespaces — billing and free usage: https://docs.github.com/en/billing/managing-billing-for-your-products/managing-billing-for-github-codespaces/about-billing-for-github-codespaces

**Editors**
- VS Code Workspace Trust: https://code.visualstudio.com/docs/editor/workspace-trust
- VS Code tasks (including automatic tasks): https://code.visualstudio.com/docs/editor/tasks

**AI agent hooks**
- Claude Code hooks: https://code.claude.com/docs/en/hooks
- Cursor hooks: https://cursor.com/docs/agent/hooks

**Tools used inside repo-guard**
- strace (how the sandbox sees programs, files and connections): https://man7.org/linux/man-pages/man1/strace.1.html
- macOS scheduled jobs with launchd: https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/ScheduledJobs.html
