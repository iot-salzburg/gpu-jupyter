#!/usr/bin/env bash
# Test a built GPU-Jupyter image: startup, token auth, healthcheck, variant contents, permissions,
# CUDA tooling, PyTorch, TensorFlow/Keras/TensorBoard, XGBoost, the Getting_Started notebooks (outputs of
# GPU-processing.ipynb checked) and the versions reported by extra/Getting_Started/get_versions.sh.
#
# Usage: tests/test_image.sh <image> <full|python-only|slim> [options]
#   --no-gpu              skip everything that needs a GPU (used in CI)
#   --expect-python X.Y   fail if the image's Python version differs
#   --report-dir DIR      where logs and get_versions.sh output are written (default: .release/reports)
#   --keep                keep the test container and temp dir for debugging
# Env: TF_TIMEOUT (default 1200 s, covers PTX JIT compilation), NB_TIMEOUT (default 1800 s per notebook)
#
# The container is started like in the README quickstart, on a random localhost port, and is always removed.
set -uo pipefail

SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"

usage() { awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; exit 2; }

[[ $# -ge 2 ]] || usage
IMAGE="$1"; VARIANT="$2"; shift 2
case "$VARIANT" in full|python-only|slim) ;; *) echo "Unknown variant '$VARIANT'"; usage;; esac
NO_GPU=0; EXPECT_PYTHON=""; KEEP=0; REPORT_DIR="$REPO_DIR/.release/reports"
TF_TIMEOUT="${TF_TIMEOUT:-1200}"; NB_TIMEOUT="${NB_TIMEOUT:-1800}"
while [[ $# -gt 0 ]]; do case "$1" in
  --no-gpu) NO_GPU=1;;
  --expect-python) EXPECT_PYTHON="$2"; shift;;
  --report-dir) REPORT_DIR="$2"; shift;;
  --keep) KEEP=1;;
  -h|--help) usage;;
  *) echo "Unknown option '$1'"; usage;;
esac; shift; done

FAILS=0; WARNS=0
pass()    { printf '  \033[32mPASS\033[0m %s\n' "$*"; }
fail()    { printf '  \033[31mFAIL\033[0m %s\n' "$*"; FAILS=$((FAILS + 1)); }
warn()    { printf '  \033[33mWARN\033[0m %s\n' "$*"; WARNS=$((WARNS + 1)); }
section() { printf '\n== %s\n' "$*"; }
indent()  { sed 's/^/      /'; }

docker image inspect "$IMAGE" >/dev/null 2>&1 || { echo "Image '$IMAGE' not found locally."; exit 2; }
mkdir -p "$REPORT_DIR"
REPORT_DIR="$(cd "$REPORT_DIR" && pwd)"
SAFE_NAME="$(echo "$IMAGE" | tr '/:' '__')"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/gpu-jupyter-test.XXXXXX")"
cp -a "$REPO_DIR/extra/Getting_Started/." "$WORK/"
mkdir -p "$WORK/.checks" && cp "$SCRIPT_DIR"/checks/*.py "$WORK/.checks/"
TOKEN="$(head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n')"
CNAME="gpu-jupyter-test-${VARIANT}-$$"
GPU_ARGS=(); [[ $NO_GPU == 1 ]] || GPU_ARGS=(--gpus all)

cleanup() {
  if [[ $KEEP == 1 ]]; then echo "Kept container '$CNAME' and work dir '$WORK'."; return; fi
  docker rm -f "$CNAME" >/dev/null 2>&1
  rm -rf "$WORK" 2>/dev/null || echo "Note: could not fully remove $WORK"
}
trap cleanup EXIT

# run a command in the container as the notebook user (jovyan, remapped to the host uid by NB_UID)
dexec()      { docker exec -u jovyan -w /home/jovyan/work "$CNAME" bash -c "$1"; }
dexec_root() { docker exec -u root "$CNAME" bash -c "$1"; }

echo "Testing $IMAGE (variant: $VARIANT, GPU: $([[ $NO_GPU == 1 ]] && echo no || echo yes))"

section "Startup"
if ! docker run -d --name "$CNAME" "${GPU_ARGS[@]}" -p 127.0.0.1::8888 \
    -v "$WORK:/home/jovyan/work" \
    -e GRANT_SUDO=yes -e JUPYTER_ENABLE_LAB=yes -e NB_UID="$(id -u)" -e NB_GID="$(id -g)" \
    -e JUPYTER_TOKEN="$TOKEN" --user root "$IMAGE" >/dev/null; then
  fail "container did not start"; exit 1
fi
PORT="$(docker port "$CNAME" 8888/tcp | head -n 1 | sed 's/.*://')"
URL="http://127.0.0.1:$PORT"
for _ in $(seq 1 90); do
  curl -fsS "$URL/api" >/dev/null 2>&1 && break
  [[ "$(docker inspect -f '{{.State.Running}}' "$CNAME")" == true ]] || break
  sleep 2
done
if curl -fsS "$URL/api" >/dev/null 2>&1; then
  pass "Jupyter server answers on $URL/api"
else
  fail "Jupyter server did not come up"; docker logs "$CNAME" 2>&1 | tail -n 40 | indent; exit 1
fi
code_noauth="$(curl -s -o /dev/null -w '%{http_code}' "$URL/api/status")"
code_auth="$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: token $TOKEN" "$URL/api/status")"
if [[ "$code_noauth" =~ ^40[13]$ && "$code_auth" == 200 ]]; then
  pass "JUPYTER_TOKEN is enforced (without token: $code_noauth, with token: $code_auth)"
else
  fail "token auth unexpected (without token: $code_noauth, with token: $code_auth)"
fi
health=none
for _ in $(seq 1 60); do
  health="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$CNAME")"
  [[ "$health" == healthy || "$health" == none ]] && break
  sleep 2
done
case "$health" in
  healthy) pass "docker healthcheck: healthy";;
  none) warn "image defines no healthcheck";;
  *) fail "docker healthcheck: $health";;
esac

section "Base versions"
PYV="$(dexec 'python -c "import sys; print(\"%d.%d\" % sys.version_info[:2])"')"
if [[ -z "$EXPECT_PYTHON" ]]; then pass "Python $PYV"
elif [[ "$PYV" == "$EXPECT_PYTHON" ]]; then pass "Python $PYV"
else fail "Python $PYV, expected $EXPECT_PYTHON"; fi
JLV="$(dexec 'python -c "import jupyterlab; print(jupyterlab.__version__)"')"
if [[ "${JLV%%.*}" =~ ^[0-9]+$ && "${JLV%%.*}" -ge 4 ]]; then pass "JupyterLab $JLV"
else fail "JupyterLab '$JLV' (expected major version >= 4, check for silent downgrades)"; fi
pip_out="$(dexec 'pip check 2>&1')"; pip_rc=$?
if [[ $pip_rc == 0 ]]; then
  pass "pip check: no broken requirements"
else
  remaining="$(echo "$pip_out" | grep -vEf <(grep -vE '^[[:space:]]*(#|$)' "$SCRIPT_DIR/pip_check_allowlist.txt") || true)"
  if [[ -z "$remaining" ]]; then warn "pip check: only allowlisted issues"; echo "$pip_out" | indent
  else fail "pip check:"; echo "$remaining" | indent; fi
fi
CUDA_ENV="$(docker exec "$CNAME" printenv CUDA_VERSION)"
CUDA_MM="$(echo "$CUDA_ENV" | cut -d. -f1-2)"
nvcc_rel="$(dexec 'nvcc --version' 2>&1 | sed -n 's/.*release \([0-9.]*\),.*/\1/p')"
ptxas_rel="$(dexec 'ptxas --version' 2>&1 | sed -n 's/.*release \([0-9.]*\),.*/\1/p')"
if [[ "$nvcc_rel" == "$CUDA_MM" ]]; then pass "nvcc $nvcc_rel matches base image CUDA $CUDA_ENV"
else fail "nvcc release '$nvcc_rel' does not match base image CUDA $CUDA_ENV"; fi
if [[ "$ptxas_rel" == "$CUDA_MM" ]] && dexec 'test -e /usr/bin/ptxas'; then pass "ptxas $ptxas_rel (/usr/bin/ptxas)"
else fail "ptxas release '$ptxas_rel' or /usr/bin/ptxas link wrong (base CUDA $CUDA_ENV)"; fi

section "Variant contents ($VARIANT)"
kernels="$(dexec 'jupyter kernelspec list --json' | python3 -c 'import sys, json; print(" ".join(sorted(json.load(sys.stdin)["kernelspecs"])))')"
has_r=0; has_julia=0
[[ " $kernels " == *" ir "* ]] && has_r=1
[[ " $kernels " == *" julia"* ]] && has_julia=1
if [[ "$VARIANT" == full ]]; then
  if [[ $has_r == 1 && $has_julia == 1 ]]; then pass "kernels: $kernels"; else fail "R/Julia kernels missing: $kernels"; fi
  dexec 'R --version | head -n 1 && julia --version' 2>&1 | indent
else
  if [[ $has_r == 0 && $has_julia == 0 ]]; then pass "kernels: $kernels (no R/Julia)"; else fail "unexpected R/Julia kernels: $kernels"; fi
fi
# Python modules of the packages in custom/usefulpackages.Dockerfile (keep both lists in sync)
USEFUL_MODULES="plotly, cv2, ipyleaflet, graphviz, pytest, xgboost, lightgbm, optuna, transformers, datasets, accelerate, einops, onnxruntime, polars, duckdb, nltk, spacy, geopandas"
if [[ "$VARIANT" == slim ]]; then
  present=""
  for m in ${USEFUL_MODULES//,/}; do
    dexec "python -c 'import $m' 2>/dev/null" && present+=" $m"
  done
  dexec 'pip show -q jupyterlab-spellchecker ruff 2>/dev/null' && present+=" (jupyterlab-spellchecker or ruff)"
  if [[ -n "$present" ]]; then fail "slim image contains packages from custom/usefulpackages.Dockerfile:$present"
  else pass "useful packages absent (slim)"; fi
else
  if out="$(dexec "python -W ignore -c 'import $USEFUL_MODULES' && pip show -q jupyterlab-spellchecker && ruff --version" 2>&1)"; then
    pass "useful packages importable: $USEFUL_MODULES; jupyterlab-spellchecker; $(tail -n 1 <<< "$out")"
  else fail "useful packages:"; echo "$out" | tail -n 5 | indent; fi
fi
# capture first: "cmd | grep -q" fails at random under pipefail (grep exits early, cmd gets SIGPIPE)
ext="$(dexec 'jupyter labextension list 2>&1')"
if grep -q '@jupyterlab/git' <<< "$ext"; then pass "jupyterlab-git extension enabled"
else fail "jupyterlab-git extension missing:"; echo "$ext" | tail -n 15 | indent; fi
if tb="$(dexec 'tensorboard --version' 2>/dev/null)"; then pass "tensorboard $tb"; else fail "tensorboard not installed"; fi

section "Permissions"
if dexec 'echo ok > /home/jovyan/work/.perm_test' && [[ "$(stat -c %u "$WORK/.perm_test" 2>/dev/null)" == "$(id -u)" ]]; then
  pass "notebook user writes to the mounted volume as host uid $(id -u)"
else fail "writing to the mounted volume failed or has the wrong owner"; fi
if dexec 'sudo -n true' 2>/dev/null; then pass "sudo works (GRANT_SUDO=yes)"; else fail "sudo does not work with GRANT_SUDO=yes"; fi
ww="$(dexec_root 'find /usr/local/bin /etc/jupyter -xdev -type f -perm -0002 2>/dev/null')"
if [[ -z "$ww" ]]; then pass "no world-writable files in /usr/local/bin and /etc/jupyter"
else fail "world-writable files:"; echo "$ww" | indent; fi

# run a Python check from tests/checks inside the container; $1 = script, rest = args
run_check() {
  local script="$1"; shift
  local log="$REPORT_DIR/$SAFE_NAME.${script%.py}.log" out rc
  out="$(timeout "$TF_TIMEOUT" docker exec -u jovyan -w /home/jovyan/work "$CNAME" python ".checks/$script" "$@" 2>&1)"; rc=$?
  echo "$out" > "$log"
  if [[ $rc == 0 ]]; then pass "$(echo "$out" | grep '^OK' | tail -n 1)"
  elif [[ $rc == 124 ]]; then fail "$script timed out after ${TF_TIMEOUT}s (see $log)"
  else fail "$script failed (see $log):"; echo "$out" | tail -n 12 | indent; fi
  if grep -qiE 'jit-compiled from PTX|not built with CUDA kernel binaries compatible|ptxas.*(error|fatal)' <<< "$out"; then
    warn "$script: PTX JIT / ptxas messages (slow first start on this GPU):"
    echo "$out" | grep -iE 'jit-compiled from PTX|not built with CUDA kernel|ptxas' | head -n 3 | indent
  fi
  return $rc
}

section "GPU libraries"
if [[ $NO_GPU == 1 ]]; then
  run_check check_torch.py --no-gpu
  run_check check_tf.py --no-gpu
  [[ "$VARIANT" != slim ]] && run_check check_xgboost.py --no-gpu
else
  if smi="$(dexec 'nvidia-smi --query-gpu=name,driver_version --format=csv,noheader' 2>&1)"; then pass "nvidia-smi: $smi"
  else fail "nvidia-smi failed in the container:"; echo "$smi" | indent; fi
  run_check check_torch.py
  run_check check_tf.py
  run_check check_tf_then_torch.py
  [[ "$VARIANT" != slim ]] && run_check check_xgboost.py
fi

section "Notebooks"
notebooks=(JupyterBasics.ipynb)
if [[ $NO_GPU == 0 ]]; then
  notebooks+=(GPU-processing.ipynb)
  [[ "$VARIANT" == full ]] && notebooks+=(JuliaQuickstart.ipynb MultiInterpreterNotebook.ipynb)
fi
julia_kernel="$(tr ' ' '\n' <<< "$kernels" | grep '^julia' | head -n 1)"
for nb in "${notebooks[@]}"; do
  log="$REPORT_DIR/$SAFE_NAME.${nb%.ipynb}.nbconvert.log"
  kernel_arg=()  # the Julia notebook pins e.g. 'julia-1.12' in its metadata; use the installed Julia kernel
  [[ "$nb" == JuliaQuickstart.ipynb && -n "$julia_kernel" ]] && kernel_arg=(--ExecutePreprocessor.kernel_name="$julia_kernel")
  out="$(timeout "$NB_TIMEOUT" docker exec -u jovyan -w /home/jovyan/work "$CNAME" \
    jupyter nbconvert --to notebook --execute --ExecutePreprocessor.timeout="$NB_TIMEOUT" "${kernel_arg[@]}" \
    --output-dir /tmp/nb-out "$nb" 2>&1)"; rc=$?
  echo "$out" > "$log"
  if [[ $rc != 0 ]]; then fail "$nb failed (see $log):"; echo "$out" | tail -n 12 | indent; continue; fi
  pass "$nb executed"
  # keep the executed notebook (with outputs) for the review
  docker cp "$CNAME:/tmp/nb-out/$nb" "$REPORT_DIR/$SAFE_NAME.$nb" >/dev/null 2>&1 \
    || warn "could not copy the executed $nb to $REPORT_DIR"
  if [[ "$nb" == GPU-processing.ipynb ]]; then
    if out="$(dexec "python .checks/check_gpu_notebook.py /tmp/nb-out/$nb" 2>&1)"; then
      pass "$(echo "$out" | grep '^OK' | tail -n 1)"; echo "$out" | grep -v '^OK' | indent
    else fail "GPU-processing.ipynb outputs:"; echo "$out" | tail -n 5 | indent; fi
  fi
done

section "Report"
vfile="$REPORT_DIR/$SAFE_NAME.versions.txt"
if dexec 'bash /home/jovyan/work/get_versions.sh' > "$vfile" 2>&1; then
  expect=("Cuda compilation tools, release $CUDA_MM" "Python $PYV" "jupyterlab +: [0-9]" "NumPy: [0-9]"
          "PyTorch: .* PyTorch's CUDA: [0-9]" "TensorFlow: [0-9]")
  if [[ "$VARIANT" == full ]]; then expect+=("^R version [0-9]" "^julia version [0-9]")
  else expect+=("^R: not installed" "^Julia: not installed"); fi
  missing=()
  for p in "${expect[@]}"; do grep -qE "$p" "$vfile" || missing+=("$p"); done
  if [[ ${#missing[@]} == 0 ]]; then pass "get_versions.sh reports all versions -> $vfile"
  else fail "get_versions.sh output lacks: ${missing[*]} (see $vfile)"; fi
  grep -E "^(VERSION=|Cuda compilation|Python |R version|julia version|NumPy|PyTorch|TensorFlow)" "$vfile" | indent
else fail "get_versions.sh failed (see $vfile):"; tail -n 5 "$vfile" | indent; fi
size_gb="$(docker image inspect -f '{{.Size}}' "$IMAGE" | awk '{printf "%.1f", $1 / 1e9}')"
echo "  image size: ${size_gb} GB (uncompressed)" | tee "$REPORT_DIR/$SAFE_NAME.size.txt"
docker logs "$CNAME" > "$REPORT_DIR/$SAFE_NAME.container.log" 2>&1

echo
if [[ $FAILS == 0 ]]; then
  printf '\033[32mRESULT: %s passed (%d warning(s))\033[0m\n' "$IMAGE" "$WARNS"; exit 0
else
  printf '\033[31mRESULT: %s FAILED (%d failure(s), %d warning(s))\033[0m\n' "$IMAGE" "$FAILS" "$WARNS"; exit 1
fi
