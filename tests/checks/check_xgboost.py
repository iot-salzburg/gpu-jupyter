"""XGBoost checks, run inside a GPU-Jupyter container by tests/test_image.sh (images with the useful packages).

Usage: python check_xgboost.py [--no-gpu]
Trains a small model on the CPU and, unless --no-gpu, on the GPU (device="cuda"), and compares both.
Exits non-zero (AssertionError) if a check fails.
"""
import json
import sys

import numpy as np
import xgboost as xgb

no_gpu = "--no-gpu" in sys.argv
info = xgb.build_info()
print(f"xgboost {xgb.__version__}, USE_CUDA={info.get('USE_CUDA')}, USE_NCCL={info.get('USE_NCCL')}, "
      f"built for CUDA {info.get('CUDA_VERSION')}")
assert info.get("USE_CUDA"), "xgboost is a build without CUDA support"

rng = np.random.default_rng(23)
X = rng.random((20000, 20))
y = (X[:, 0] + X[:, 1] > 1).astype(int)
dtrain = xgb.DMatrix(X, label=y)
params = {"objective": "binary:logistic", "max_depth": 4, "tree_method": "hist", "seed": 23}


def train(device):
    booster = xgb.train({**params, "device": device}, dtrain, num_boost_round=30)
    used = json.loads(booster.save_config())["learner"]["generic_param"]["device"]
    pred = booster.predict(dtrain)
    return used, pred, float(((pred > 0.5) == y).mean())


_, p_cpu, acc_cpu = train("cpu")
assert acc_cpu > 0.95, f"CPU model accuracy {acc_cpu:.3f} is too low"

if no_gpu:
    print(f"OK xgboost (CPU-only checks), accuracy {acc_cpu:.3f}")
    sys.exit(0)

used, p_gpu, acc_gpu = train("cuda")
assert used.startswith("cuda"), f"xgboost trained on '{used}' instead of the GPU"
assert acc_gpu > 0.95, f"GPU model accuracy {acc_gpu:.3f} is too low"
diff = float(np.abs(p_cpu - p_gpu).mean())
assert diff < 0.02, f"GPU and CPU predictions differ by {diff:.4f} on average"
print(f"OK xgboost on the GPU ({used}), accuracy {acc_gpu:.3f} (CPU {acc_cpu:.3f}, mean difference {diff:.4f})")
