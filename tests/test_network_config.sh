#!/usr/bin/env bash
# Validate the host binding used by the documented Docker and Podman commands.
set -uo pipefail

SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
cd "$(dirname "$SCRIPT_DIR")" || exit 2

FAILS=0
pass() { printf '  \033[32mPASS\033[0m %s\n' "$*"; }
fail() { printf '  \033[31mFAIL\033[0m %s\n' "$*"; FAILS=$((FAILS + 1)); }

if grep -Eq '^[[:space:]]*-[[:space:]]*"0\.0\.0\.0:8848:8888"[[:space:]]*$' docker-compose.yml; then
  pass "Compose publishes Jupyter on all host interfaces"
else
  fail "docker-compose.yml must explicitly publish 0.0.0.0:8848:8888"
fi

if grep -Eq -- '-p 0\.0\.0\.0:8848:8888' README.md; then
  pass "README docker run command publishes Jupyter on all host interfaces"
else
  fail "README docker run command must use -p 0.0.0.0:8848:8888"
fi

if grep -q 'podman compose up -d' README.md && grep -q 'default_host_ips' README.md; then
  pass "README documents Podman Compose and localhost-only defaults"
else
  fail "README must document Podman Compose and the default_host_ips workaround"
fi

if [[ $FAILS == 0 ]]; then
  printf '\033[32mNETWORK CONFIG TESTS PASSED\033[0m\n'
  exit 0
else
  printf '\033[31mNETWORK CONFIG TESTS FAILED (%d failure(s))\033[0m\n' "$FAILS"
  exit 1
fi
