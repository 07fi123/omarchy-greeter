# Tiny test helpers for the bash tests.
# shellcheck shell=bash
# shellcheck disable=SC2034  # used by the tests that source this
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0 passes=0
ok() { passes=$((passes + 1)); }
fail() { fails=$((fails + 1)); echo "  FAIL: $*"; }
check() {  # check <description> <command...>
  local what=$1; shift
  if "$@" >/dev/null 2>&1; then ok; else fail "$what"; fi
}
check_not() {
  local what=$1; shift
  if "$@" >/dev/null 2>&1; then fail "$what"; else ok; fi
}
equal() {  # equal <description> <expected> <actual>
  if [[ $2 == "$3" ]]; then ok; else fail "$1: expected [$2], got [$3]"; fi
}
finish() {
  echo "  $passes passed, $fails failed"
  (( fails == 0 ))
}

# Nothing a test runs may act on this machine: commands with real effects
# that the scripts take from the environment default to a refusing stand-in
# here (a test that means to check one points it at its own fake).
export OMARCHY_GREETER_LOGOUT="$REPO/tests/refuse logout"
export OMARCHY_GREETER_DATA=$TMP/data
