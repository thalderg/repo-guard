# repo-guard

Check a repository or a package **before** it reaches your machine, and keep checking the machine afterwards.
Built after the PolinRider campaign (North Korea-linked, 7,600+ poisoned GitHub repositories, November 2026), but the checks are general.

Every decision is plain code you can read (`bin/repo-guard`, Python standard library only). No AI model decides.

## Exit codes (the same everywhere: you, the shell shortcuts, AI hooks)

| Code | Verdict | What happens |
|---|---|---|
| 0 | CLEAN | nothing known-bad, nothing odd |
| 1 | ODD | something unusual (not proof of malware): you decide; a sandbox test is recommended |
| 2 | KNOWN BAD | matches a known campaign or a flagged package: blocked |
| 3 | NOT CHECKED | the check could not run: blocked, with the reason and what you can do |

## Commands

```bash
repo-guard scan owner/repo            # or a URL, or a local folder; --deep, --keep, --json
repo-guard sandbox owner/repo         # run its code in a throwaway container with fake secrets, report what it did; --offline
repo-guard check-command "npm i x"    # what AI hooks call: checks every clone/install in a shell command
repo-guard machine-scan               # check this computer for PolinRider traces; --quarantine moves them away
repo-guard trusted | trust <owner> | untrust <owner>
repo-guard update-lists               # refresh the known-bad lists (also done weekly)
```

### Force-push protection: you switch it

```bash
repo-guard protect-repos                               # STATUS: which of your repos are ON / OFF (changes nothing)
repo-guard protect-repos --apply                       # ON everywhere (and the weekly job keeps it on, also for new repos)
repo-guard protect-repos --disable-all                 # OFF everywhere (and the weekly job stops re-applying it)
repo-guard force-push-window owner/repo --reason "…"   # one force-push: OFF on one repo for 10 minutes, then ON again, logged
```

With the shell shortcuts installed, `git clone …` and `gh repo clone …` are checked automatically first (`RG_SKIP=1 git clone …` skips once).

## Install / remove

| System | Install | Remove | Weekly scan runs with | Shortcuts go to |
|---|---|---|---|---|
| macOS | `./install.sh` | `./uninstall.sh` | launchd | `~/.zshrc`, `~/.bashrc` |
| Linux (Ubuntu, Debian, Fedora, …) | `./install.sh` | `./uninstall.sh` | systemd user timer, else cron | `~/.bashrc`, `~/.zshrc` |
| Windows 10/11 | `powershell -ExecutionPolicy Bypass -File .\install.ps1` | `… -File .\uninstall.ps1` | Task Scheduler | PowerShell profiles, and `~/.bashrc` for Git Bash |

Every installer: puts `repo-guard` on the PATH (`~/bin`), builds the two container images (or later, at first use, if Docker is not running), adds the git/gh shortcuts, registers the weekly scan (Sundays 10:00), downloads the known-bad lists. No administrator rights. The uninstallers keep `~/.repo-guard` (reports, quarantine).

Needs: Python 3.9+, Git, Docker (Docker Desktop on macOS/Windows; Docker Engine or Docker Desktop on Linux, with your user allowed to use it), and `gh` logged in for the GitHub lookup and force-push protection. Optional: [OSV-Scanner](https://google.github.io/osv-scanner/installation/). Step-by-step per system: [MANUAL.md §4.1](MANUAL.md#41-install).

For AI coding agents: the Claude Code hook and the `repo-guard-sandbox` skill live in [thalderg/claude-skills → hooks/repo-guard](https://github.com/thalderg/claude-skills/tree/main/hooks/repo-guard).

**Read [MANUAL.md](MANUAL.md)**: why, the manual way step by step, the automated way, the hook way, what to do when something cannot be checked, all caveats and limitations, and all sources.

## Manual steps after install (not done by any installer)

1. **VS Code and Cursor settings**: stop tasks that run by themselves when a folder opens, and keep Workspace Trust on. In each editor: Cmd/Ctrl+Shift+P → *Preferences: Open User Settings (JSON)* → add
   ```json
   "task.allowAutomaticTasks": "off",
   "security.workspace.trust.enabled": true
   ```
   → save. Step by step, with checks and file locations: [MANUAL.md §3.8](MANUAL.md#38-editor-settings-vs-code-and-cursor).
2. **GitHub CLI login** (for the GitHub lookup and force-push protection): `gh auth login`.
3. **Force-push protection**, when you decide: `repo-guard protect-repos` (status), then `--apply`.
4. **Open a new terminal** so the git/gh shortcuts load.

## Tests

`tests/make-fixtures.sh <folder>` builds four throwaway test repositories with harmless planted markers (bad, odd, clean, sandbox-bad). Expected: bad → 2, odd → 1, clean → 0, `repo-guard sandbox <folder>/sandbox-bad` → 2.

`bash tests/linux-test.sh [path to claude-skills]` tests the Linux install, the machine scan, the uninstall and the Claude Code hook in a throwaway Ubuntu 24.04 container (needs Docker; changes nothing on your machine). It prints PASS/FAIL per check.
