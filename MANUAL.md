# repo-guard manual

**Protecting your machine and your GitHub repositories from poisoned code — by hand, with repo-guard, and with AI-agent hooks.**

Written 27 November 2026. Status of what is described: built and tested on this Mac (see "What was tested" at the end).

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

**PolinRider** is a malware campaign aimed at software developers, attributed (by OpenSourceMalware and Socket; no government statement) to North Korea's Lazarus Group. Researchers named it in March 2026; on 26–27 November 2026 it was reported to have poisoned **at least 7,609 GitHub repositories across 2,330 accounts** (Apiiro's count, early November), and it was still active.

**How a developer gets infected** (any one is enough):
- a fake job "take-home assignment" from a recruiter (names used: HuntRole, AccuraSoftHire);
- a poisoned package: hijacked releases of real npm packages, or look-alike packages imitating Tailwind CSS plugins;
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

### 3.6 Check your Mac

These commands only read (from the advisory). **Do not run `npm` on a machine you suspect**: if npm's own files are patched, any npm command restarts the malware.

```bash
ls -la ~/.node_modules/.npm-ws* 2>/dev/null
find / -xdev -path '*/npm/lib/cli.js' 2>/dev/null | xargs grep -l -E 'M260630A|NPM_WS_SHIM' 2>/dev/null
find ~ /Applications /usr/share \( -name '*.inz.cjs' -o -name '*.inz.orig' -o -name '*.inz.tmp' \) 2>/dev/null
ls -la /tmp/tmp7A863DD1.tmp /tmp/tmp7A863DD6.tmp 2>/dev/null
ps -axww -o pid,ppid,lstart,command | grep -E "_t_s|_H2|global\['r'\]=require" | grep -v grep
code --list-extensions | grep -i huntrole
```

No output means nothing found. **A hit on any of the first four lines means the machine is infected.** Then, in this order:
1. Stop the hidden process (`kill <pid>`), move the files away.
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

Steps (do it in VS Code, then the same in Cursor, which is built on VS Code):
1. Press **Cmd+Shift+P**.
2. Type **Preferences: Open User Settings (JSON)** and press Enter.
3. Inside the outer `{ }`, add (put a comma after the line before, if needed):
   ```json
   "task.allowAutomaticTasks": "off",
   "security.workspace.trust.enabled": true
   ```
4. Save (**Cmd+S**).
5. When you open an unknown folder, choose **"No, I don't trust the authors"** (Restricted Mode) until you have checked it.

## 4. The automated way: repo-guard

repo-guard (`~/code/repo-guard`) automates §3.1–3.8. One command, one set of rules, the same exit codes for you, your shell and AI agents.

### 4.1 Install

```bash
cd ~/code/repo-guard && ./install.sh
```

It: links `~/bin/repo-guard`; builds two container images (`repo-guard-scan`, `repo-guard-sandbox`); adds the git/gh shortcuts to `~/.zshrc` (backup: `~/.zshrc.bak-repo-guard`); registers the weekly job (launchd, Sundays 10:00); downloads the known-bad lists. Open a new terminal afterwards. Optional: `brew install osv-scanner`.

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

Skip once on purpose: `RG_SKIP=1 git clone …`. The shortcuts work in interactive zsh only (see §7).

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

### 4.6 Weekly Mac scan

launchd job `com.repo-guard.weekly`, Sundays at 10:00 (at the next wake-up if the Mac was asleep). It runs the six checks of §3.6 (in your home folder, `/opt/homebrew`, `/usr/local`, `/Applications`), and:
- **moves** what it finds to `~/.repo-guard/machine-quarantine/<date>/` with permissions removed (it does not delete: evidence is kept, and nothing is lost if it was a false alarm);
- stops the hidden process, uninstalls the fake editor extension;
- writes `~/security-alerts.log` (what was found, what was moved where, what to do now) and shows a macOS notification;
- logs every run (clean or not) to `~/.repo-guard/machine-scan.log`;
- refreshes the known-bad lists and, if you enabled it, switches force-push protection back on wherever it is off.

Run it now by hand: `repo-guard machine-scan` (read-only) or `repo-guard machine-scan --quarantine`.

### 4.7 Force-push protection for all your repositories

```bash
repo-guard protect-repos            # shows which repositories are not protected (changes nothing)
repo-guard protect-repos --apply    # adds the ruleset everywhere; the weekly job keeps it on and adds it to new repos
repo-guard protect-repos --disable-all   # switches it off everywhere and stops the weekly re-check
```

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

Installed from `~/claude-skills/hooks/repo-guard` (`install.sh`). It adds a `PreToolUse` hook on `Bash` in `~/.claude/settings.json`, next to your existing hooks, and the `repo-guard-sandbox` skill.

Before every shell command, the hook checks whether it downloads code (`git clone`, `gh repo clone`, `git submodule add`, `npm/pnpm/yarn/bun install|add <pkg>`, `npx`, `bunx`, `pip install`, `uv add`, `uvx`, `pipx`, `curl … | bash`). If it does, it runs `repo-guard check-command` and decides:

| repo-guard | Claude Code |
|---|---|
| 0 clean | the command runs, nothing shown |
| 1 odd | **ask**: you see the findings in the permission prompt and approve or refuse |
| 2 known bad | **deny**: blocked; Claude is told not to work around it |
| 3 not checked | **deny**: blocked; Claude is given the reason and what you can do |

Every other command passes untouched. Then the **skill** (`repo-guard-sandbox`) takes over: Claude explains each finding in plain words and asks "Run it in the sandbox first?". Only on your **yes** does it run `repo-guard sandbox <target>` and report what the code did, with the sandbox's limits. It never runs untrusted code outside the sandbox and never works around a block.

Turn it off for one session: `REPO_GUARD_HOOK_OFF=1` in the environment. Remove: `~/claude-skills/hooks/repo-guard/uninstall.sh`.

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
| Docker is not running (the check runs inside a container) | Start Docker Desktop (`open -a Docker`), wait until it is running, run the command again. |
| The container image could not be built | Check your internet connection, then run `~/code/repo-guard/install.sh`. |
| The repository was not found, is private, or needs a login (repo-guard downloads **without** your GitHub login, on purpose, so a malicious repository cannot use it) | Check the spelling. For a private repository you trust (yours, your team's): clone it yourself into a folder you do not open yet, then `repo-guard scan <that folder>`. |
| No internet, or a wrong host name | Check the connection and the URL; run it again. |
| The download timed out, or took longer than 15 minutes (very large repository, slow network) | Clone it yourself into a folder you do not open yet, then `repo-guard scan <that folder>`. |
| The check returned no result (often: the repository is too large for the container's memory) | Run again with `--keep`; if it fails again, inspect the copy in `~/.repo-guard/quarantine/` with the commands of §3.3. |
| Docker ran out of disk space | Free disk space for Docker in Docker Desktop (Settings → Resources). Do **not** use Docker prune commands on this Mac without checking first: they can remove data of other containers (n8n). |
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
- The shortcuts work in **interactive zsh** only. Scripts, other shells, GUI git clients (GitHub Desktop, the clone button in VS Code/Cursor) and browser downloads are **not** checked automatically: use `repo-guard scan <folder>` afterwards, before opening the folder.

**Sandbox**
- Some malware detects containers and sandboxes and stays quiet (PolinRider skips hosts whose names look like sandboxes or build runners). **A quiet sandbox lowers the risk; it does not prove the code is clean.**
- It runs the usual steps only (editor auto-tasks, install, build, test, start, dev, pip, pytest) for a limited time. Code that triggers on another action, a date, or after a long wait is not exercised.
- It is a Linux container: macOS-only or Windows-only payloads do not run there.
- With internet on (the default), the code can really contact its servers; it only finds fake secrets, but it uses your internet connection. Use `--offline` when in doubt (installs then fail, but connection attempts are still recorded).
- Container isolation on a Mac is strong (Docker Desktop runs containers in a Linux virtual machine), but container escapes have existed. For very hostile code, a throwaway cloud machine (Codespaces) or a full VM is safer.

**Weekly Mac scan**
- It looks only for PolinRider's known traces. It is **not** an antivirus.
- macOS privacy protection may stop a background job from reading `~/Desktop`, `~/Documents` and `~/Downloads` unless you grant Full Disk Access to it; some Library folders are skipped on purpose.
- Moving files stops the malware from starting again, but **cannot undo theft**: a hit means change every secret from a clean device and reinstall Node.js/npm (§3.6).

**AI hooks**
- The hook sees **shell commands** only. Code fetched by other tools (web fetch, MCP tools, files you drag in) is not checked.
- Hooks can be switched off in settings by whoever controls the machine; the hook protects against mistakes and against an agent that follows its rules, not against someone with full control.
- Detection only as good as repo-guard (above).

**Force-push protection**
- Protects the default branch only; one ruleset per repository (no account-wide switch on personal accounts); free on public repositories, needs a paid plan on private ones.
- A stolen token with admin rights could switch it off; the weekly job switches it back on, but not instantly.

**The tool itself**
- repo-guard is code that runs on your machine and talks to GitHub, OSV and raw.githubusercontent.com (for the lists). Read it before trusting it: `bin/repo-guard`, `sandbox/run.sh`, `docker/*.Dockerfile`.
- It does not replace keeping software updated (git, Node.js, your editor), two-factor authentication, and short-lived tokens.

## 8. Where everything lives, and how to undo it

| Part | Location | Undo |
|---|---|---|
| repo-guard code | `~/code/repo-guard` | delete the folder after `uninstall.sh` |
| command link | `~/bin/repo-guard` | `uninstall.sh` |
| container images | Docker: `repo-guard-scan`, `repo-guard-sandbox` | `uninstall.sh` |
| git/gh shortcuts | one line in `~/.zshrc` (ends with `# repo-guard`); backup `~/.zshrc.bak-repo-guard` | `uninstall.sh` |
| weekly job | `~/Library/LaunchAgents/com.repo-guard.weekly.plist` | `uninstall.sh` |
| state, reports, quarantine | `~/.repo-guard/` | delete by hand when no longer needed |
| alerts | `~/security-alerts.log` | delete by hand |
| Claude Code hook | entry in `~/.claude/settings.json`; script in `~/claude-skills/hooks/repo-guard/claude-code/` | `~/claude-skills/hooks/repo-guard/uninstall.sh` |
| skill | link `~/.claude/skills/repo-guard-sandbox` | same uninstall script |
| GitHub rulesets | each repository → Settings → Rules | `repo-guard protect-repos --disable-all` (before uninstalling) |
| OSV-Scanner | Homebrew | `brew uninstall osv-scanner` |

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
