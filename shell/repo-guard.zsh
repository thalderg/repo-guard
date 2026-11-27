# repo-guard shell shortcuts. Loaded from ~/.zshrc by install.sh.
# `git clone …` and `gh repo clone …` are checked first; skip once with: RG_SKIP=1 git clone …
export PATH="$HOME/code/repo-guard/bin:$PATH"
git() {
  if [[ "$1" == clone && -z "$RG_SKIP" ]]; then repo-guard clone-check "${@:2}" || return $?; fi
  command git "$@"
}
gh() {
  if [[ "$1" == repo && "$2" == clone && -z "$RG_SKIP" ]]; then repo-guard clone-check "${@:3}" || return $?; fi
  command gh "$@"
}
alias sandbox='repo-guard sandbox'
