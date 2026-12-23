# Use NVIDIA CUDA as base image and run the same installation as in the other packages.
# The CUDA version must match the packages installed in custom/gpulibs.Dockerfile
# (PyTorch wheel index cuXYZ and the cuda-nvcc pins).
FROM nvidia/cuda:13.4.3-cudnn-runtime-ubuntu26.04
LABEL authors="Christoph Schranz <christoph.schranz@salzburgresearch.at>"

# This is a concatenated Dockerfile, the maintainers of subsequent sections may vary.
RUN chmod 1777 /tmp && chmod 1777 /var/tmp

# install apt-utils in header to fix warnings in docker-stacks
RUN apt-get update && \
    apt-get -y install apt-utils && \
    apt-get clean && rm -rf /var/lib/apt/lists/*
