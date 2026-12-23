"""TensorFlow/Keras checks, run inside a GPU-Jupyter container by tests/test_image.sh.

Usage: python check_tf.py [--no-gpu]
Exits non-zero (AssertionError) if a check fails. The caller scans stderr for PTX-JIT warnings.
"""
import os
import sys
import time

os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "1")
no_gpu = "--no-gpu" in sys.argv
t0 = time.time()

import numpy as np  # noqa: E402
import tensorflow as tf  # noqa: E402

build = tf.sysconfig.get_build_info()
# TF >= 2.22 (hermetic CUDA) no longer reports cuda_version/cudnn_version in the build info
cuda_info = (f"CUDA {build['cuda_version']}, cuDNN {build.get('cudnn_version')}" if build.get("cuda_version")
             else f"is_cuda_build={build.get('is_cuda_build')}")
print(f"tensorflow {tf.__version__}, {cuda_info}")
assert tf.test.is_built_with_cuda(), "TensorFlow is a CPU-only build"

import keras  # noqa: E402

assert keras.backend.backend() == "tensorflow", f"unexpected Keras backend {keras.backend.backend()}"

import tensorboard  # noqa: E402,F401  (TF >= 2.22 does not install it anymore)

if no_gpu:
    print("OK tensorflow (CPU-only checks)")
    sys.exit(0)

gpus = tf.config.list_physical_devices("GPU")
assert gpus, "TensorFlow sees no GPU"
for gpu in gpus:
    tf.config.experimental.set_memory_growth(gpu, True)
# compare against NumPy in full FP32 precision (TF32 is enabled by default on Ampere and newer)
tf.config.experimental.enable_tensor_float_32_execution(False)

with tf.device("/GPU:0"):
    a = tf.random.uniform([1024, 512], seed=23)
    b = tf.random.uniform([512, 256], seed=42)
    c = tf.matmul(a, b)
assert "GPU" in c.device, f"matmul did not run on the GPU but on {c.device}"
assert np.allclose(c.numpy(), a.numpy() @ b.numpy(), rtol=1e-3, atol=1e-3), "GPU matmul differs from NumPy result"

with tf.device("/GPU:0"):
    y = tf.nn.conv2d(tf.random.uniform([4, 32, 32, 3]), tf.random.uniform([3, 3, 3, 8]), strides=1, padding="VALID")
assert tuple(y.shape) == (4, 30, 30, 8), f"unexpected conv2d output shape {tuple(y.shape)}"


@tf.function(jit_compile=True)  # XLA needs ptxas from cuda-nvcc
def xla_fn(x):
    return tf.reduce_sum(tf.nn.relu(tf.matmul(x, x, transpose_b=True)))


assert np.isfinite(xla_fn(a).numpy()), "XLA function returned a non-finite value"

model = keras.Sequential([keras.Input((16,)), keras.layers.Dense(32, activation="relu"), keras.layers.Dense(1)])
model.compile(optimizer="adam", loss="mse")
rng = np.random.default_rng(23)
model.fit(rng.random((256, 16), dtype=np.float32), rng.random((256, 1), dtype=np.float32), epochs=1, batch_size=32, verbose=0)

print(f"OK tensorflow on {len(gpus)} GPU(s) in {time.time() - t0:.1f}s")
