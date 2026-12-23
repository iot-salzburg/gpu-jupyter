"""PyTorch checks, run inside a GPU-Jupyter container by tests/test_image.sh.

Usage: python check_torch.py [--no-gpu]
Exits non-zero (AssertionError) if a check fails.
"""
import os
import sys

import torch

no_gpu = "--no-gpu" in sys.argv
base_cuda = os.environ.get("CUDA_VERSION", "")  # set by the nvidia/cuda base image, e.g. "13.4.3"
base_major, base_minor = (int(x) for x in base_cuda.split(".")[:2])

print(f"torch {torch.__version__}, built for CUDA {torch.version.cuda}, cuDNN {torch.backends.cudnn.version()}")
assert torch.version.cuda, "torch is a CPU-only build"
t_major, t_minor = (int(x) for x in torch.version.cuda.split(".")[:2])
assert t_major == base_major, f"torch CUDA {torch.version.cuda} has another major version than the base image ({base_cuda})"
assert t_minor <= base_minor, f"torch CUDA {torch.version.cuda} is newer than the base image ({base_cuda})"

if no_gpu:
    print("OK torch (CPU-only checks)")
    sys.exit(0)

assert torch.cuda.is_available(), "torch.cuda.is_available() is False"
major, minor = torch.cuda.get_device_capability(0)
arch = f"sm_{major}{minor}"
arch_list = torch.cuda.get_arch_list()
assert arch in arch_list, f"{arch} is not in torch.cuda.get_arch_list() = {arch_list}"

torch.manual_seed(23)
a = torch.rand(1024, 512)
b = torch.rand(512, 256)
cpu = a @ b
gpu = (a.cuda() @ b.cuda()).cpu()
assert torch.allclose(cpu, gpu, rtol=1e-3, atol=1e-3), "GPU matmul differs from CPU result"

assert torch.backends.cudnn.is_available(), "cuDNN is not available to torch"
conv = torch.nn.Conv2d(3, 8, kernel_size=3).cuda()
y = conv(torch.rand(4, 3, 32, 32, device="cuda"))
torch.cuda.synchronize()
assert tuple(y.shape) == (4, 8, 30, 30), f"unexpected conv2d output shape {tuple(y.shape)}"

print(f"OK torch on {torch.cuda.get_device_name(0)} ({arch}, {torch.cuda.device_count()} GPU(s))")
