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
repo-guard machine-scan               # check this Mac for PolinRider traces; --quarantine moves them away
repo-guard trusted | trust <owner> | untrust <owner>
repo-guard protect-repos [--apply | --disable-all]     # block force-pushes on the default branch of all your repos
repo-guard force-push-window owner/repo --reason "…"   # owner only: allow a force-push for 10 minutes, logged
repo-guard update-lists               # refresh the known-bad lists (also done weekly)
```

With the shell shortcuts installed, `git clone …` and `gh repo clone …` are checked automatically first (`RG_SKIP=1 git clone …` skips once).

## Install / remove

```bash
./install.sh     # ~/bin link, container images, git/gh shortcuts in ~/.zshrc, weekly launchd job, lists
./uninstall.sh   # removes all of it (keeps ~/.repo-guard reports and quarantine)
```

Needs: macOS, Python 3, Docker Desktop running, `gh` logged in (for the GitHub lookup and force-push protection). Optional: `brew install osv-scanner`.

For AI coding agents: the Claude Code hook and the `repo-guard-sandbox` skill live in [thalderg/claude-skills → hooks/repo-guard](https://github.com/thalderg/claude-skills/tree/main/hooks/repo-guard).

**Read [MANUAL.md](MANUAL.md)**: why, the manual way step by step, the automated way, the hook way, what to do when something cannot be checked, all caveats and limitations, and all sources.

## Tests

`tests/make-fixtures.sh <folder>` builds four throwaway test repositories with harmless planted markers (bad, odd, clean, sandbox-bad). Expected: bad → 2, odd → 1, clean → 0, `repo-guard sandbox <folder>/sandbox-bad` → 2.
