#!/usr/bin/env bash
# Build, test and push the GPU-Jupyter images (full, _python-only, _slim) of the current version branch.
#
# Usage: ./build_push_all.sh [build] [test] [push] [options]
#   build         generate and build the variants, labelled with the git revision
#   test          run tests/test_image.sh on each variant (needs a GPU)
#   push          push the tested images to Docker Hub, python-only last (asks for confirmation unless --yes)
#   (no stage)    build + test, never pushes
# Options:
#   --variants "python-only full slim"   subset/order of variants to build and test (default: all three,
#                                        python-only first, it fails fastest); push takes python-only last
#   --no-cache                           build without the docker layer cache
#   --yes                                skip the interactive confirmation of 'push'
# Env: IMAGE_REPO (default cschranz/gpu-jupyter)
#
# The tag is the branch name (vX.Y_cuda-A.B_ubuntu-C.D). 'push' only pushes images whose ID passed 'test',
# that were built from a clean tree, and whose revision differs from HEAD at most outside the build paths
# (e.g. documentation). State and logs are kept in .release/<tag>/: every run keeps its own timestamped
# log, build-<variant>.log and test-<variant>.log link to the latest. If a push fails midway (network),
# run 'push' again: it pushes all variants and verifies the digests.
# 'push' pushes python-only last: Docker Hub lists the most recently pushed tag first, and most users pull
# that one, so it should be the python-only image (which the README quickstart uses, too).
set -euo pipefail
SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
cd "$SCRIPT_DIR"

IMAGE_REPO="${IMAGE_REPO:-cschranz/gpu-jupyter}"
VARIANTS="python-only full slim"
NO_CACHE=(); YES=0; STAGES=()
while [[ $# -gt 0 ]]; do case "$1" in
  build|test|push) STAGES+=("$1");;
  --variants) VARIANTS="$2"; shift;;
  --no-cache) NO_CACHE=(--no-cache);;
  --yes) YES=1;;
  -h|--help) awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; exit 0;;
  *) echo "Unknown argument '$1' (see --help)"; exit 2;;
esac; shift; done
[[ ${#STAGES[@]} -gt 0 ]] || STAGES=(build test)

# paths that determine the image content; changes elsewhere (docs, tests, extra/Getting_Started, which is
# copied to data/ and mounted at runtime, not built into the image) don't require a rebuild
BUILD_PATHS=(.build custom generate-Dockerfile.sh .gitmodules)

TAGNAME="$(git symbolic-ref -q --short HEAD || true)"
if [[ ! "$TAGNAME" =~ ^v[0-9]+\.[0-9]+_cuda-[0-9]+\.[0-9]+_ubuntu-[0-9]+\.[0-9]+$ ]]; then
  echo "ERROR: run on a version branch of shape vX.Y_cuda-A.B_ubuntu-C.D (current: '${TAGNAME:-detached}')."; exit 1
fi
STATE_DIR=".release/$TAGNAME"
mkdir -p "$STATE_DIR"

suffix()   { case "$1" in full) echo "";; python-only) echo "_python-only";; slim) echo "_slim";; *) echo "Unknown variant '$1'" >&2; return 1;; esac; }
gen_args() { case "$1" in full) echo "";; python-only) echo "--python-only";; slim) echo "--slim";; esac; }
image_of() { echo "$IMAGE_REPO:$TAGNAME$(suffix "$1")"; }
image_id() { docker image inspect -f '{{.Id}}' "$1" 2>/dev/null || true; }
label()    { docker image inspect -f "{{index .Config.Labels \"$2\"}}" "$1" 2>/dev/null || true; }
# the variants in push order: python-only last (see the header)
push_order() {
  local v order=()
  for v in $VARIANTS; do [[ $v == python-only ]] || order+=("$v"); done
  for v in $VARIANTS; do [[ $v != python-only ]] || order+=("$v"); done
  echo "${order[*]}"
}
# every run gets its own log (a cached rebuild prints no install output, so older logs stay reviewable);
# <stage>-<variant>.log is a link to the latest one
new_log() {
  local link="$STATE_DIR/$1-$2.log" log
  log="$STATE_DIR/$1-$2.$(date +%Y%m%d-%H%M%S).log"
  if [[ -f "$link" && ! -L "$link" ]]; then mv "$link" "$STATE_DIR/$1-$2.$(date -r "$link" +%Y%m%d-%H%M%S).log"; fi
  ln -sfn "$(basename "$log")" "$link"
  echo "$log"
}

stage_build() {
  local revision dirty=false created v img
  revision="$(git rev-parse HEAD)"
  [[ -n "$(git status --porcelain --untracked-files=all -- "${BUILD_PATHS[@]}")" ]] && dirty=true
  [[ $dirty == true ]] && echo "WARNING: uncommitted or untracked files in build paths; these images can be tested but not pushed."
  created="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  for v in $VARIANTS; do
    img="$(image_of "$v")"
    echo; echo "################ build $img"
    # shellcheck disable=SC2046  # word splitting of the (possibly empty) generator flag is intended
    ./generate-Dockerfile.sh $(gen_args "$v")
    docker build --pull "${NO_CACHE[@]}" --progress=plain \
      --label org.opencontainers.image.title="GPU-Jupyter" \
      --label org.opencontainers.image.source="https://github.com/iot-salzburg/gpu-jupyter" \
      --label org.opencontainers.image.version="$TAGNAME$(suffix "$v")" \
      --label org.opencontainers.image.revision="$revision" \
      --label org.opencontainers.image.created="$created" \
      --label io.github.iot-salzburg.gpu-jupyter.git-dirty="$dirty" \
      -t "$img" .build/ 2>&1 | tee "$(new_log build "$v")"
    rm -f "$STATE_DIR/tested.$v"
    image_id "$img" > "$STATE_DIR/built.$v"
  done
  # the committed Dockerfile is the python-only variant
  ./generate-Dockerfile.sh --python-only > /dev/null
}

stage_test() {
  local v img failed=0
  for v in $VARIANTS; do
    img="$(image_of "$v")"
    echo; echo "################ test $img"
    if tests/test_image.sh "$img" "$v" --report-dir "$STATE_DIR/reports" 2>&1 | tee "$(new_log test "$v")"; then
      image_id "$img" > "$STATE_DIR/tested.$v"
    else
      rm -f "$STATE_DIR/tested.$v"; failed=1
    fi
  done
  return $failed
}

stage_push() {
  local v img id rev head ok=1 answer local_digests remote order
  head="$(git rev-parse HEAD)"
  order="$(push_order)"
  echo; echo "################ push preconditions"
  if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then echo "  uncommitted changes in the repository"; ok=0; fi
  if ! grep -qE '"(https://index\.docker\.io/v1/|docker\.io)"|"credsStore"' "${DOCKER_CONFIG:-$HOME/.docker}/config.json" 2>/dev/null; then
    echo "  not logged in to Docker Hub (run: docker login -u <user>)"; ok=0
  fi
  for v in $VARIANTS; do
    img="$(image_of "$v")"; id="$(image_id "$img")"
    if [[ -z "$id" ]]; then echo "  $img: not built"; ok=0; continue; fi
    if [[ "$(cat "$STATE_DIR/tested.$v" 2>/dev/null)" != "$id" ]]; then echo "  $img: this image ID did not pass the tests"; ok=0; fi
    [[ "$(label "$img" io.github.iot-salzburg.gpu-jupyter.git-dirty)" == false ]] || { echo "  $img: built from a dirty tree"; ok=0; }
    rev="$(label "$img" org.opencontainers.image.revision)"
    if [[ -z "$rev" ]] || ! git cat-file -e "$rev^{commit}" 2>/dev/null; then echo "  $img: unknown revision '$rev'"; ok=0
    elif ! git diff --quiet "$rev" "$head" -- "${BUILD_PATHS[@]}"; then
      echo "  $img: built from ${rev:0:12}, but build paths changed since then (rebuild)"; ok=0
    fi
  done
  [[ $ok == 1 ]] || { echo "Push aborted."; return 1; }
  echo "  all preconditions met"
  if [[ $YES != 1 ]]; then
    read -r -p "Push the $TAGNAME images in this order ($order) to $IMAGE_REPO? Type the tag to confirm: " answer
    [[ "$answer" == "$TAGNAME" ]] || { echo "Push aborted."; return 1; }
  fi
  echo "  push order: $order"
  for v in $order; do
    img="$(image_of "$v")"
    echo; echo "################ push $img"
    docker push "$img"
  done
  echo; echo "################ verify pushed digests"
  for v in $order; do
    img="$(image_of "$v")"
    local_digests="$(docker image inspect -f '{{join .RepoDigests " "}}' "$img")"
    remote="$(docker buildx imagetools inspect "$img" --format '{{json .Manifest.Digest}}' 2>/dev/null | tr -d '"' || true)"
    if [[ -n "$remote" && " $local_digests " == *"@$remote "* ]]; then echo "  OK $img -> $remote"
    else echo "  MISMATCH $img: remote '$remote', local '$local_digests'"; ok=0; fi
  done
  [[ $ok == 1 ]]
}

for stage in "${STAGES[@]}"; do
  "stage_$stage"
done
