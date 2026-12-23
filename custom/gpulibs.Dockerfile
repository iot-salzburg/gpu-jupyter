LABEL authors="Christoph Schranz <christoph.schranz@salzburgresearch.at>"

# Build dependencies, e.g. for compiling PyTorch C++/CUDA extensions
RUN mamba install --quiet --yes \
    pyyaml setuptools cmake cffi && \
    mamba clean --all -f -y && \
    fix-permissions "${CONDA_DIR}" && \
    fix-permissions "/home/${NB_USER}"

# Install PyTorch first: its wheels pin the exact CUDA libraries (nvidia-* packages) used in this image.
# Pick the newest wheel index cuXYZ that provides torch, torchvision and torchaudio,
# and match the CUDA version of the base image in custom/header.Dockerfile.
# Check compatibility here: https://pytorch.org/get-started/locally/
USER ${NB_UID}
RUN set -ex \
 && pip install --upgrade pip \
 && buildDeps=' \
    torch==2.16.0 \
    torchvision==0.29.2 \
    torchaudio==2.11.1 \
' \
 && pip install --no-cache-dir $buildDeps --index-url https://download.pytorch.org/whl/cu134 \
 && fix-permissions "${CONDA_DIR}" \
 && fix-permissions "/home/${NB_USER}"

# Install TensorFlow, check compatibility here: https://www.tensorflow.org/install/source#gpu
# Since TF 2.22 there is a separate wheel 'tensorflow-cuda13' built for CUDA 13 (incl. PTX for Blackwell GPUs).
# Its CUDA libraries are only lower-bounded, so pip keeps the versions installed by PyTorch above.
# If the GPU tests fail, fall back to 'tensorflow[and-cuda]' (CUDA 12 libraries).
# TF 2.22 no longer installs TensorBoard, so it is installed explicitly.
# nvidia-cuda-nvcc provides ptxas for XLA and is pinned to the CUDA version of the base image.
RUN set -ex \
 && buildDeps=' \
    tensorflow-cuda13[and-cuda]==2.22.1 \
    keras==3.16.0 \
    tensorboard==2.22.0 \
    nvidia-cuda-nvcc==13.4.92 \
' \
 && pip install --no-cache-dir $buildDeps \
 && fix-permissions "${CONDA_DIR}" \
 && fix-permissions "/home/${NB_USER}"

# Install nvtop to monitor the GPU tasks
USER root
ENV CUDA_PATH=/opt/conda/
RUN apt-get update && \
    apt-get install -y --no-install-recommends nvtop && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# Install nvcc (and ptxas) with the CUDA version of the base image, see here:
# https://anaconda.org/conda-forge/cuda-nvcc (the nvidia channel may lag behind)
USER $NB_UID
RUN mamba install --quiet --yes cuda-nvcc=13.4.92 && \
    mamba clean --all -f -y && \
    fix-permissions "${CONDA_DIR}" && \
    fix-permissions "/home/${NB_USER}"

USER root
RUN ln -sf "${CONDA_DIR}/bin/ptxas" /usr/bin/ptxas

USER $NB_UID
