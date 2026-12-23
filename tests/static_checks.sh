#!/usr/bin/env bash
# Static checks that need no image build (a few seconds). Run them before every build and in CI.
#
# Usage: tests/static_checks.sh [--release]
#   --release  stricter checks right before pushing images: the docker-stacks submodule is committed at
#              HEAD_COMMIT, the committed .build/Dockerfile is the python-only variant, and README.md and
#              extra/README-versions.md mention the release branch.
set -uo pipefail

SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
cd "$(dirname "$SCRIPT_DIR")" || exit 2
RELEASE=0
case "${1:-}" in
  --release) RELEASE=1;;
  "") ;;
  *) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 2;;
esac

FAILS=0; WARNS=0
pass()    { printf '  \033[32mPASS\033[0m %s\n' "$*"; }
fail()    { printf '  \033[31mFAIL\033[0m %s\n' "$*"; FAILS=$((FAILS + 1)); }
warn()    { printf '  \033[33mWARN\033[0m %s\n' "$*"; WARNS=$((WARNS + 1)); }
strict()  { if [[ $RELEASE == 1 ]]; then fail "$*"; else warn "$*"; fi; }
section() { printf '\n== %s\n' "$*"; }
indent()  { sed 's/^/      /'; }

# tracked and new (not ignored) files of this repo, without the docker-stacks submodule
repo_files() { git ls-files --cached --others --exclude-standard -- "$@" | grep -v '^\.build/docker-stacks' ; }

section "Shell scripts"
mapfile -t SCRIPTS < <(repo_files '*.sh')
syntax_ok=1
for s in "${SCRIPTS[@]}"; do
  [[ -f "$s" ]] || continue
  if ! out="$(bash -n "$s" 2>&1)"; then fail "syntax error in $s"; echo "$out" | indent; syntax_ok=0; fi
done
[[ $syntax_ok == 1 ]] && pass "bash -n: ${#SCRIPTS[@]} scripts"
# scripts that are run directly must be executable (editing over \\wsl$ from Windows drops the bit)
exec_ok=1
for s in generate-Dockerfile.sh build_push_all.sh tests/*.sh scripts/*; do
  [[ -f "$s" ]] || continue
  mode="$(git ls-files -s -- "$s" | awk '{print $1}')"
  if [[ ! -x "$s" ]]; then fail "$s is not executable (chmod +x $s)"; exec_ok=0
  elif [[ -n "$mode" && "$mode" != 100755 ]]; then fail "$s has git mode $mode, expected 100755 (git add --chmod=+x $s)"; exec_ok=0; fi
done
[[ $exec_ok == 1 ]] && pass "executable bits set"
if command -v shellcheck >/dev/null 2>&1; then
  sc_files=(build_push_all.sh tests/*.sh scripts/*.sh)
  existing=(); for f in "${sc_files[@]}"; do [[ -f "$f" ]] && existing+=("$f"); done
  if out="$(shellcheck -S warning "${existing[@]}" 2>&1)" && out2="$(shellcheck -S error generate-Dockerfile.sh 2>&1)"; then
    pass "shellcheck"
  else fail "shellcheck:"; printf '%s\n%s\n' "${out:-}" "${out2:-}" | head -n 40 | indent; fi
else
  warn "shellcheck not installed, skipped"
fi

section "Line endings"
crlf=()
while IFS= read -r -d '' f; do
  [[ -f "$f" ]] && grep -Iq $'\r' "$f" && crlf+=("$f")
done < <(git ls-files -z --cached --others --exclude-standard | grep -zv '^\.build/docker-stacks')
if [[ ${#crlf[@]} == 0 ]]; then pass "no CRLF line endings"; else fail "CRLF line endings (break bash scripts): ${crlf[*]}"; fi

section "Version consistency"
HEADER_FROM="$(awk '/^FROM[ \t]/ {print $2; exit}' custom/header.Dockerfile)"
if [[ "$HEADER_FROM" =~ ^nvidia/cuda:([0-9]+)\.([0-9]+)\.([0-9]+)-cudnn-runtime-ubuntu([0-9]+\.[0-9]+)$ ]]; then
  CUDA_MAJOR="${BASH_REMATCH[1]}"; CUDA_MINOR="${BASH_REMATCH[2]}"; UBUNTU="${BASH_REMATCH[4]}"
  CUDA_MM="$CUDA_MAJOR.$CUDA_MINOR"
  pass "base image $HEADER_FROM (CUDA $CUDA_MM, Ubuntu $UBUNTU)"
else
  fail "cannot parse the base image in custom/header.Dockerfile: '$HEADER_FROM'"; CUDA_MAJOR=0; CUDA_MINOR=0; CUDA_MM="?"; UBUNTU="?"
fi
BRANCH="${GITHUB_HEAD_REF:-$(git symbolic-ref -q --short HEAD || true)}"
if [[ "$BRANCH" =~ ^v[0-9]+\.[0-9]+_cuda-([0-9]+\.[0-9]+)_ubuntu-([0-9]+\.[0-9]+)$ ]]; then
  if [[ "${BASH_REMATCH[1]}" == "$CUDA_MM" && "${BASH_REMATCH[2]}" == "$UBUNTU" ]]; then pass "branch $BRANCH matches the base image"
  else fail "branch $BRANCH does not match the base image (CUDA $CUDA_MM, Ubuntu $UBUNTU)"; fi
else
  strict "not on a version branch ('${BRANCH:-detached}'), branch-name check skipped"
fi
GPULIBS=custom/gpulibs.Dockerfile
torch_cu="$(grep -oE 'download\.pytorch\.org/whl/cu[0-9]+' "$GPULIBS" | head -n 1 | sed 's/.*cu//')"
if [[ "$torch_cu" =~ ^([0-9]{2})([0-9]+)$ ]]; then
  t_major="${BASH_REMATCH[1]}"; t_minor="${BASH_REMATCH[2]}"
  if [[ "$t_major" != "$CUDA_MAJOR" || "$t_minor" -gt "$CUDA_MINOR" ]]; then
    fail "PyTorch index cu$torch_cu does not fit base CUDA $CUDA_MM"
  elif [[ "$t_minor" -lt "$CUDA_MINOR" ]]; then
    warn "PyTorch index cu$torch_cu is older than base CUDA $CUDA_MM (ok, but check for a newer complete index)"
  else pass "PyTorch index cu$torch_cu matches base CUDA $CUDA_MM"; fi
else
  fail "no PyTorch wheel index (download.pytorch.org/whl/cuXYZ) found in $GPULIBS"
fi
conda_nvcc="$(grep -oE 'cuda-nvcc=[0-9]+\.[0-9]+' "$GPULIBS" | head -n 1 | sed 's/.*=//')"
pip_nvcc="$(grep -oE 'nvidia-cuda-nvcc==[0-9]+\.[0-9]+' "$GPULIBS" | head -n 1 | sed 's/.*==//')"
if [[ "$conda_nvcc" == "$CUDA_MM" && "$pip_nvcc" == "$CUDA_MM" ]]; then pass "nvcc pins (conda $conda_nvcc, pip $pip_nvcc) match base CUDA"
else fail "nvcc pins must match base CUDA $CUDA_MM: conda cuda-nvcc='${conda_nvcc:-missing}', pip nvidia-cuda-nvcc='${pip_nvcc:-missing}'"; fi
if tf_cuda="$(grep -oE 'tensorflow-cuda[0-9]+' "$GPULIBS" | head -n 1)" && [[ -n "$tf_cuda" ]]; then
  if [[ "${tf_cuda#tensorflow-cuda}" == "$CUDA_MAJOR" ]]; then pass "TensorFlow package $tf_cuda matches CUDA major $CUDA_MAJOR"
  else fail "TensorFlow package $tf_cuda does not match CUDA major $CUDA_MAJOR"; fi
elif grep -qE 'tensorflow\[and-cuda\]' "$GPULIBS"; then
  warn "TensorFlow uses tensorflow[and-cuda] (CUDA 12 libraries, fallback path)"
else
  fail "no TensorFlow installation found in $GPULIBS"
fi
grep -qE 'tensorboard==' "$GPULIBS" && pass "tensorboard pinned (TF >= 2.22 no longer installs it)" || warn "tensorboard is not pinned in $GPULIBS"
HEAD_COMMIT="$(sed -n 's/^export HEAD_COMMIT="\([0-9a-f]*\)".*/\1/p' generate-Dockerfile.sh)"
gitlink="$(git ls-files -s .build/docker-stacks | awk '{print $2}')"
if [[ -n "$HEAD_COMMIT" && "$HEAD_COMMIT" == "$gitlink" ]]; then pass "docker-stacks submodule committed at HEAD_COMMIT ${HEAD_COMMIT:0:12}"
else strict "docker-stacks submodule gitlink ${gitlink:0:12} differs from HEAD_COMMIT ${HEAD_COMMIT:0:12} (git add .build/docker-stacks)"; fi

section "Generated Dockerfile (.build/Dockerfile)"
DF=.build/Dockerfile
if [[ ! -f "$DF" ]]; then
  fail "$DF missing, run ./generate-Dockerfile.sh --python-only"
else
  mapfile -t froms < <(grep -E '^FROM[[:space:]]' "$DF")
  plain=(); stages=()
  for line in "${froms[@]}"; do
    if [[ "$line" =~ [[:space:]][Aa][Ss][[:space:]]+([A-Za-z0-9_.-]+)[[:space:]]*$ ]]; then stages+=("${BASH_REMATCH[1]}"); else plain+=("$line"); fi
  done
  if [[ ${#plain[@]} == 1 && "${plain[0]}" == "FROM $HEADER_FROM" && "${froms[-1]}" == "FROM $HEADER_FROM" ]]; then
    pass "final stage is 'FROM $HEADER_FROM'; helper stages: ${stages[*]:-none}"
  else
    fail "stage structure broken, FROM lines:"; printf '%s\n' "${froms[@]}" | indent
  fi
  refs_ok=1
  while read -r ref; do
    [[ -z "$ref" || "$ref" == */* || "$ref" == *:* ]] && continue
    [[ " ${stages[*]} " == *" $ref "* ]] || { fail "reference to undeclared build stage '$ref'"; refs_ok=0; }
  done < <(grep -v '^[[:space:]]*#' "$DF" | grep -oE -- '(--|,)from=[A-Za-z0-9_./:@-]+' | sed 's/.*from=//' | sort -u)
  [[ $refs_ok == 1 ]] && pass "all --from / from= references point to declared stages"
  missing=()
  while read -r line; do
    read -ra words <<< "${line#COPY}"
    srcs=(); for w in "${words[@]}"; do [[ "$w" == --* ]] || srcs+=("$w"); done
    [[ "${srcs[0]:-}" == \[* ]] && continue  # JSON form, not used by docker-stacks
    unset 'srcs[-1]'                           # the last word is the destination
    for s in "${srcs[@]}"; do compgen -G ".build/$s" >/dev/null || missing+=("$s"); done
  done < <(grep -E '^COPY[[:space:]]' "$DF" | grep -v -- '--from=')
  if [[ ${#missing[@]} == 0 ]]; then pass "all COPY sources exist in .build/"
  else fail "COPY sources missing in .build/ (add a cp to generate-Dockerfile.sh): ${missing[*]}"; fi
  stale=0
  for part in custom/header.Dockerfile custom/gpulibs.Dockerfile; do
    while IFS= read -r l; do
      [[ -z "${l//[[:space:]]/}" ]] && continue
      grep -Fxq -- "$l" "$DF" || { stale=1; break; }
    done < "$part"
  done
  if [[ $stale == 0 ]]; then pass "custom/header + gpulibs are contained in $DF"
  else fail "$DF is stale, regenerate it: ./generate-Dockerfile.sh --python-only"; fi
  if grep -q 'Dependency: jupyter/datascience-notebook' "$DF" || ! grep -q 'Useful packages' "$DF"; then
    strict "$DF is not the python-only variant (commit convention: ./generate-Dockerfile.sh --python-only)"
  else pass "$DF is the python-only variant"; fi
  if command -v docker >/dev/null 2>&1 && docker buildx version >/dev/null 2>&1; then
    if out="$(docker buildx build --check .build/ 2>&1)"; then pass "docker buildx build --check"
    else warn "docker buildx build --check reported findings (informational):"; echo "$out" | grep -E 'WARN|ERROR|warning' | head -n 15 | indent; fi
  fi
fi

if [[ $RELEASE == 1 ]]; then
  section "Release docs"
  grep -qF "$BRANCH" README.md && pass "README.md lists $BRANCH" || fail "README.md does not list $BRANCH"
  grep -qF "$BRANCH" extra/README-versions.md && pass "extra/README-versions.md lists $BRANCH" \
    || fail "extra/README-versions.md has no get_versions.sh output for $BRANCH"
fi

echo
if [[ $FAILS == 0 ]]; then printf '\033[32mSTATIC CHECKS PASSED (%d warning(s))\033[0m\n' "$WARNS"; exit 0
else printf '\033[31mSTATIC CHECKS FAILED (%d failure(s), %d warning(s))\033[0m\n' "$FAILS" "$WARNS"; exit 1; fi
