#!/usr/bin/env python3
"""Discover upstream versions for the next GPU-Jupyter release and propose a version matrix.

Read-only: queries download.pytorch.org, PyPI, Docker Hub, anaconda.org and GitHub, and compares
the results with the pins in custom/*.Dockerfile and generate-Dockerfile.sh. Nothing is changed.

Selection rules (see the maintainer notes):
  * CUDA = the newest CUDA for which PyTorch publishes a *complete* set (torch, torchvision, torchaudio)
    for the target Python. TensorFlow does not cap it (it usually runs on newer CUDA minors).
  * Ubuntu = the latest LTS (YY.04, even YY) for which nvidia/cuda has an X.Y.*-cudnn-runtime image.
  * nvcc pins = the newest X.Y.* release (conda-forge cuda-nvcc and PyPI nvidia-cuda-nvcc).
  * Python = the docker-stacks default at its newest commit.
Changing the host's CUDA/GPU driver is never done automatically: the report only flags it.

Usage: scripts/discover_versions.py
"""
import json
import os
import re
import subprocess
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UA = {"User-Agent": "gpu-jupyter-discover-versions"}


def fetch(url, accept=None):
    headers = dict(UA)
    if accept:
        headers["Accept"] = accept
    with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=60) as r:
        return r.read().decode()


def fetch_json(url):
    return json.loads(fetch(url))


def vkey(v):
    """Sort key for versions like 2.16.0, 13.4.92, 2.22.1rc1 (pre-releases sort before releases)."""
    parts = re.findall(r"\d+|[a-z]+", v.lower())
    return [(int(p), 1) if p.isdigit() else (-1, 0) for p in parts] + [(0, 1)]


def is_release(v):
    return re.fullmatch(r"[0-9]+(\.[0-9]+)*(\.post[0-9]+)?", v) is not None


def read(path):
    with open(os.path.join(ROOT, path)) as f:
        return f.read()


def section(title):
    print(f"\n== {title}")


# ---------------------------------------------------------------- current pins
header = read("custom/header.Dockerfile")
gpulibs = read("custom/gpulibs.Dockerfile")
useful = read("custom/usefulpackages.Dockerfile")
generator = read("generate-Dockerfile.sh")
m = re.search(r"nvidia/cuda:(\d+)\.(\d+)\.(\d+)-cudnn-runtime-ubuntu([\d.]+)", header)
cur_cuda = f"{m.group(1)}.{m.group(2)}.{m.group(3)}" if m else "?"
cur_ubuntu = m.group(4) if m else "?"
cur_head = re.search(r'HEAD_COMMIT="([0-9a-f]+)"', generator).group(1)
pins = dict(re.findall(r"^\s*([A-Za-z0-9_.\-\[\]]+)==([0-9][^\s'\\]*)", gpulibs + "\n" + useful, re.M))

# ---------------------------------------------------------------- docker-stacks
section("jupyter/docker-stacks")
ds = fetch_json("https://api.github.com/repos/jupyter/docker-stacks/commits/main")
ds_sha, ds_date = ds["sha"], ds["commit"]["committer"]["date"]
foundation = fetch(f"https://raw.githubusercontent.com/jupyter/docker-stacks/{ds_sha}/images/docker-stacks-foundation/Dockerfile")
py = re.search(r"ARG PYTHON_VERSION=([\d.]+)", foundation).group(1)
stages = re.findall(r"^FROM\s+\S+\s+AS\s+(\S+)", foundation, re.M | re.I)
print(f"  main HEAD   {ds_sha} ({ds_date})  [pinned: {cur_head[:12]}]")
print(f"  Python      {py}")
print(f"  preamble build stages: {', '.join(stages) or 'none'}")
cp = "cp" + py.replace(".", "")

# ---------------------------------------------------------------- PyTorch
section(f"PyTorch wheel indexes (Linux x86_64, {cp} or py3)")
index = fetch("https://download.pytorch.org/whl/")
cus = sorted({int(c) for c in re.findall(r"\bcu(1\d\d)\b", index) if int(c) >= 120})


def newest_wheel(cu, pkg):
    html = fetch(f"https://download.pytorch.org/whl/cu{cu}/{pkg}/")
    pat = rf"{pkg}-([0-9][0-9.]*)\+cu{cu}-(?:{cp}-{cp}|py3-none)-manylinux[^\"#<]*x86_64\.whl"
    found = sorted(set(re.findall(pat, html)), key=vkey)
    return found[-1] if found else None


complete = []
for cu in cus:
    try:
        row = {p: newest_wheel(cu, p) for p in ("torch", "torchvision", "torchaudio")}
    except Exception as e:  # an index may lack a package directory
        row = {"torch": None, "error": str(e)}
    full = all(row.get(p) for p in ("torch", "torchvision", "torchaudio"))
    flag = "complete" if full else "incomplete"
    print(f"  cu{cu}: torch {row.get('torch')}, torchvision {row.get('torchvision')}, torchaudio {row.get('torchaudio')}  [{flag}]")
    if full:
        complete.append((vkey(row["torch"]), cu, row))
newest_torch = max(c[0] for c in complete) if complete else None
best = max((c for c in complete if c[0] == newest_torch), key=lambda c: c[1]) if complete else None
if not best:
    sys.exit("No complete PyTorch index found.")
torch_cu, torch_row = best[1], best[2]
cuda_mm = f"{str(torch_cu)[:2]}.{str(torch_cu)[2:]}"
print(f"  -> newest complete set: cu{torch_cu} (CUDA {cuda_mm}) with torch {torch_row['torch']}")

# ---------------------------------------------------------------- nvidia/cuda
section(f"nvidia/cuda base images for CUDA {cuda_mm}")
tags = []
url = f"https://hub.docker.com/v2/repositories/nvidia/cuda/tags?page_size=100&name={cuda_mm}."
while url:
    page = fetch_json(url)
    tags += [t["name"] for t in page["results"]]
    url = page.get("next")
runtime = [t for t in tags if re.fullmatch(rf"{re.escape(cuda_mm)}\.\d+-cudnn-runtime-ubuntu\d+\.\d+", t)]
lts = sorted({t.split("ubuntu")[1] for t in runtime if t.split("ubuntu")[1].endswith(".04") and int(t.split("ubuntu")[1][:2]) % 2 == 0}, key=vkey)
for u in sorted({t.split("ubuntu")[1] for t in runtime}, key=vkey):
    newest = sorted([t for t in runtime if t.endswith("ubuntu" + u)], key=vkey)[-1]
    print(f"  ubuntu{u}: {newest}{'  (LTS)' if u in lts else ''}")
ubuntu = lts[-1] if lts else None
base = sorted([t for t in runtime if t.endswith("ubuntu" + str(ubuntu))], key=vkey)[-1] if ubuntu else None
print(f"  -> latest LTS: Ubuntu {ubuntu}, base nvidia/cuda:{base}")

# ---------------------------------------------------------------- host driver
section("Host GPU driver")
try:
    smi = subprocess.run(["nvidia-smi"], capture_output=True, text=True, timeout=30).stdout
    drv = re.search(r"(?:Driver Version|KMD Version):\s*([\d.]+)", smi)
    hc = re.search(r"CUDA (?:UMD )?Version:\s*([\d.]+)", smi)
    host_cuda = hc.group(1) if hc else "?"
    print(f"  driver {drv.group(1) if drv else '?'}, supports CUDA up to {host_cuda}")
    if hc and vkey(host_cuda) < vkey(cuda_mm):
        print(f"  !! The host driver is too old to run CUDA {cuda_mm} images (GeForce cards have no exception).")
        print("  !! ASK THE USER before changing the CUDA version or the GPU driver.")
except (OSError, subprocess.SubprocessError):
    print("  nvidia-smi not available")

# ---------------------------------------------------------------- nvcc
section(f"nvcc {cuda_mm}.*")
nvcc = {}
for channel in ("conda-forge", "nvidia"):
    files = fetch_json(f"https://api.anaconda.org/package/{channel}/cuda-nvcc")["files"]
    vs = sorted({f["version"] for f in files if f["version"].startswith(cuda_mm + ".")}, key=vkey)
    nvcc[channel] = vs[-1] if vs else None
    print(f"  conda {channel}::cuda-nvcc: {nvcc[channel]}")
pip_nvcc = sorted([v for v in fetch_json("https://pypi.org/pypi/nvidia-cuda-nvcc/json")["releases"]
                   if v.startswith(cuda_mm + ".") and is_release(v)], key=vkey)
print(f"  PyPI nvidia-cuda-nvcc: {pip_nvcc[-1] if pip_nvcc else None}")

# ---------------------------------------------------------------- TensorFlow and PyPI pins
section("TensorFlow")
major = cuda_mm.split(".")[0]


def pypi_latest(name):
    try:
        info = fetch_json(f"https://pypi.org/pypi/{name}/json")
    except Exception:
        return None, []
    v = info["info"]["version"]
    tags_ = sorted({u["filename"].split("-")[2] for u in info["releases"].get(v, []) if u["filename"].endswith(".whl")})
    return v, tags_


tf_cuda_pkg = f"tensorflow-cuda{major}"
tf_cuda_v, tf_cuda_tags = pypi_latest(tf_cuda_pkg)
tf_v, tf_tags = pypi_latest("tensorflow")
print(f"  {tf_cuda_pkg}: {tf_cuda_v}  wheels: {', '.join(tf_cuda_tags) or '-'}")
print(f"  tensorflow (fallback, CUDA 12 libs via [and-cuda]): {tf_v}")
if tf_cuda_v and cp not in tf_cuda_tags:
    print(f"  !! {tf_cuda_pkg} {tf_cuda_v} has no {cp} wheel")

section("PyPI pins in custom/*.Dockerfile")
for name, pinned in sorted(pins.items()):
    base_name = name.split("[")[0]
    if base_name in ("torch", "torchvision", "torchaudio"):
        latest = torch_row.get(base_name)
    elif base_name == "nvidia-cuda-nvcc":
        latest = pip_nvcc[-1] if pip_nvcc else None
    else:
        latest = pypi_latest(base_name)[0]
    mark = "" if latest == pinned else "  <- update"
    print(f"  {name:32} {pinned:14} latest {latest}{mark}")

# ---------------------------------------------------------------- proposal
section("Proposed matrix")
try:
    branches = subprocess.run(["git", "-C", ROOT, "branch", "-r"], capture_output=True, text=True).stdout
    versions = sorted({b for b in re.findall(r"origin/v(\d+\.\d+)_cuda", branches)}, key=vkey)
    nxt = versions[-1].split(".")
    next_version = f"v{nxt[0]}.{int(nxt[1]) + 1}"
except Exception:
    next_version = "vX.Y"
print(f"  branch      {next_version}_cuda-{cuda_mm}_ubuntu-{ubuntu}")
print(f"  base        nvidia/cuda:{base}   [current: {cur_cuda} / ubuntu {cur_ubuntu}]")
print(f"  docker-stacks HEAD_COMMIT {ds_sha} (Python {py})")
print(f"  PyTorch     torch=={torch_row['torch']} torchvision=={torch_row['torchvision']} torchaudio=={torch_row['torchaudio']} (whl/cu{torch_cu})")
print(f"  TensorFlow  {tf_cuda_pkg}[and-cuda]=={tf_cuda_v}  (fallback: tensorflow[and-cuda]=={tf_v})")
print(f"  nvcc        conda cuda-nvcc={nvcc['conda-forge'] or nvcc['nvidia']}, pip nvidia-cuda-nvcc=={pip_nvcc[-1] if pip_nvcc else '?'}")
print("\nConfirm this matrix with the maintainer (notify the Ubuntu choice; ask before any CUDA/driver change).")
