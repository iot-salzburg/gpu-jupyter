#!/usr/bin/env bash
# Tests generate-Dockerfile.sh: CLI flags, exit codes and the content of each variant.
# Needs network access (the generator pulls jupyter/docker-stacks). Takes about a minute.
# Afterwards .build/ is regenerated as the committed python-only variant.
#
# Usage: tests/test_generate.sh
set -uo pipefail

SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
cd "$(dirname "$SCRIPT_DIR")" || exit 2
DF=.build/Dockerfile

FAILS=0
pass() { printf '  \033[32mPASS\033[0m %s\n' "$*"; }
fail() { printf '  \033[31mFAIL\033[0m %s\n' "$*"; FAILS=$((FAILS + 1)); }

restore() {
  ./generate-Dockerfile.sh --python-only >/dev/null 2>&1 || echo "WARNING: could not regenerate the python-only Dockerfile"
}
trap restore EXIT

HEADER_FROM="$(awk '/^FROM[ \t]/ {print "FROM " $2; exit}' custom/header.Dockerfile)"

# run_case <description> <expected exit code> <expected output substring> -- <generator args...>
run_case() {
  local desc="$1" want_rc="$2" want_out="$3"; shift 4
  local out rc
  out="$(./generate-Dockerfile.sh "$@" 2>&1)"; rc=$?
  if [[ $rc == "$want_rc" && "$out" == *"$want_out"* ]]; then pass "$desc (exit $rc)"; return 0; fi
  fail "$desc: exit $rc (expected $want_rc), output must contain '$want_out'"
  echo "$out" | tail -n 5 | sed 's/^/      /'
  return 1
}

# assert_variant <description> <datascience 0|1> <useful 0|1>
assert_variant() {
  local desc="$1" want_ds="$2" want_useful="$3" ds=0 useful=0
  grep -q 'Dependency: jupyter/datascience-notebook' "$DF" && ds=1
  grep -q 'Useful packages' "$DF" && useful=1
  [[ $ds == "$want_ds" ]] || fail "$desc: datascience-notebook section present=$ds, expected $want_ds"
  [[ $useful == "$want_useful" ]] || fail "$desc: useful packages section present=$useful, expected $want_useful"
  grep -q 'Dependency: gpulibs' "$DF" || fail "$desc: gpulibs section missing"
  local plain last
  plain="$(grep -E '^FROM[[:space:]]' "$DF" | grep -viE '[[:space:]]as[[:space:]]+[A-Za-z0-9_.-]+[[:space:]]*$')"
  last="$(grep -E '^FROM[[:space:]]' "$DF" | tail -n 1)"
  [[ "$plain" == "$HEADER_FROM" && "$last" == "$HEADER_FROM" ]] || fail "$desc: final stage is not '$HEADER_FROM'"
  ! grep -qE '^(ARG|ENV)[[:space:]]+JUPYTER_TOKEN' "$DF" || fail "$desc: JUPYTER_TOKEN must not be an ARG/ENV (a token would be stored in the image)"
  [[ $ds == "$want_ds" && $useful == "$want_useful" ]] && pass "$desc: variant content and stage structure"
}

echo "Testing generate-Dockerfile.sh"
run_case "-h shows help" 21 "Help for ./generate-Dockerfile.sh" -- -h
run_case "--help shows help" 21 "Help for ./generate-Dockerfile.sh" -- --help
run_case "unknown parameter is rejected" 21 "Unknown parameter passed: --unknown-param" -- --unknown-param
run_case "invalid docker-stacks commit is rejected" 2 "invalid" -- -c 0000000000000000000000000000000000000000
run_case "removed password option is rejected" 2 "password option was removed" -- --password test-password
run_case "removed -p option is rejected" 2 "password option was removed" -- -p test-password

run_case "default (full)" 0 "generated successfully" -- && assert_variant "full" 1 1
run_case "--no-useful-packages" 0 "generated successfully" -- --no-useful-packages && assert_variant "no-useful-packages" 1 0
run_case "--no-datascience-notebook" 0 "generated successfully" -- --no-datascience-notebook && assert_variant "no-datascience-notebook" 0 1
run_case "-s" 0 "generated successfully" -- -s && assert_variant "-s" 0 0
run_case "--slim" 0 "generated successfully" -- --slim && assert_variant "slim" 0 0
run_case "--python-only" 0 "generated successfully" -- --python-only && assert_variant "python-only" 0 1

echo
if [[ $FAILS == 0 ]]; then printf '\033[32mGENERATOR TESTS PASSED\033[0m\n'; exit 0
else printf '\033[31mGENERATOR TESTS FAILED (%d failure(s))\033[0m\n' "$FAILS"; exit 1; fi
