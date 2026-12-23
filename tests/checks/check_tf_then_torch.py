"""TensorFlow and PyTorch in one process (TF imported first, as recommended in the README).

Usage: python check_tf_then_torch.py
"""
import os

os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "2")

import tensorflow as tf  # noqa: E402
import torch  # noqa: E402

gpus = tf.config.list_physical_devices("GPU")
assert gpus, "TensorFlow sees no GPU when imported before torch"
assert torch.cuda.is_available(), "torch sees no GPU after importing TensorFlow"
print(f"OK tensorflow ({len(gpus)} GPU) and torch ({torch.cuda.device_count()} GPU) in one process")
