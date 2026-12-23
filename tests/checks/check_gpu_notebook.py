"""Check the outputs of an executed extra/Getting_Started/GPU-processing.ipynb, run by tests/test_image.sh.

Usage: python check_gpu_notebook.py <executed notebook>
Exits non-zero (AssertionError) if the notebook has error outputs or does not show that PyTorch and
TensorFlow computed on the GPU. Prints the %%timeit results (CPU vs. GPU) for the test report.
"""
import json
import re
import sys

with open(sys.argv[1], encoding="utf-8") as f:
    nb = json.load(f)

texts, errors = [], []
for cell in nb["cells"]:
    if cell["cell_type"] != "code":
        continue
    for out in cell.get("outputs", []):
        if out.get("output_type") == "error":
            errors.append(f"{out.get('ename')}: {out.get('evalue')}")
        elif "text" in out:
            texts.append("".join(out["text"]))
        elif "text/plain" in out.get("data", {}):
            texts.append("".join(out["data"]["text/plain"]))
text = "\n".join(texts)

assert not errors, f"error outputs in the notebook: {errors}"
expected = {
    "nvidia-smi output": r"NVIDIA-SMI",
    "nvcc output": r"Cuda compilation tools, release",
    "PyTorch sees the GPU": r"CUDA available: True",
    "PyTorch tensor on cuda:0": r"Tensor device: cuda:0",
    "TensorFlow built with CUDA": r"Built with CUDA support: True",
    "TensorFlow tensor on GPU:0": r"Tensor device: \S*device:GPU:0",
}
missing = [name for name, pattern in expected.items() if not re.search(pattern, text)]
assert not missing, f"missing in the notebook outputs: {missing}"

# the notebook's %%timeit cells, in order
timings = re.findall(r"^.*per loop \(mean.*$", text, re.M)
labels = ["NumPy (CPU)", "PyTorch (CPU)", "PyTorch (GPU)", "TensorFlow (GPU)"]
for label, timing in zip(labels, timings):
    print(f"  {label:17s} {timing.strip()}")
print("OK GPU-processing.ipynb: no errors, PyTorch and TensorFlow computed on the GPU")
