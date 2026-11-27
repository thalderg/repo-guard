# repo-guard shell shortcuts for bash and zsh (macOS, Linux, Git Bash on Windows).
# Loaded from ~/.zshrc and/or ~/.bashrc by install.sh (install.ps1 adds it to ~/.bashrc for Git Bash).
# `git clone …` and `gh repo clone …` are checked first; skip once with: RG_SKIP=1 git clone …
command -v repo-guard >/dev/null 2>&1 || export PATH="${REPO_GUARD_ROOT:-$HOME/code/repo-guard}/bin:$PATH"
git() {
  if [[ "$1" == clone && -z "$RG_SKIP" ]]; then repo-guard clone-check "${@:2}" || return $?; fi
  command git "$@"
}
gh() {
  if [[ "$1" == repo && "$2" == clone && -z "$RG_SKIP" ]]; then repo-guard clone-check "${@:3}" || return $?; fi
  command gh "$@"
}
alias sandbox='repo-guard sandbox'
