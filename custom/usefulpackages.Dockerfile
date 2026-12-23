LABEL authors="Christoph Schranz <christoph.schranz@salzburgresearch.at>"

USER root

# Install useful packages and Graphviz
RUN apt-get update \
 && apt-get -y install --no-install-recommends htop apt-utils iputils-ping graphviz libgraphviz-dev openssh-client \
 && apt-get clean && rm -rf /var/lib/apt/lists/*

# jupyterlab-git, ipywidgets, jupyter-server and dask/distributed are already installed
# via conda by jupyter/docker-stacks (base- and scipy-notebook), so they are not pinned here.
USER $NB_UID
RUN set -ex \
 && buildDeps=' \
    # install plotly extension
    plotly==7.2.0 \
    # install interactive maps
    ipyleaflet==0.20.0 \
    # install spell checker
    jupyterlab-spellchecker==0.9.0 \
    # install computer vision library (headless version for server applications)
    opencv-python-headless==5.1.0.95 \
    # install graphviz bindings and pytest
    graphviz==0.21 \
    pytest==9.2.0 \
    # gradient boosting (xgboost with GPU support, it uses the NCCL that torch installs) and hyperparameter tuning
    xgboost==3.5.0 \
    lightgbm==4.7.0 \
    optuna==5.1.0 \
    # Hugging Face pretrained models and datasets, multi-GPU and mixed precision for PyTorch, tensor reshaping
    transformers==5.27.1 \
    datasets==5.2.0 \
    accelerate==1.16.0 \
    einops==0.8.2 \
    # model inference with ONNX Runtime (CPU)
    onnxruntime==1.32.0 \
    # fast dataframes and SQL on dataframes and Parquet files
    polars==2.2.0 \
    duckdb==2.0.1 \
    # natural language processing (corpora and language models are downloaded separately)
    nltk==3.10.4 \
    spacy==3.8.21 \
    # geodata in pandas
    geopandas==1.2.1 \
    # linter and formatter for Python code and notebooks
    ruff==0.17.8 \
    # don't install drawio and graphical extensions, not compatible with Jupyterlab 4.X yet
    # ipydrawio==1.3.0 \
 ' \
 && pip install --no-cache-dir $buildDeps \
 && fix-permissions "${CONDA_DIR}" \
 && fix-permissions "/home/${NB_USER}"

# Switch back to jovyan to avoid accidental container runs as root
USER $NB_UID
