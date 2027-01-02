# GPU-Jupyter

<img src="https://raw.githubusercontent.com/iot-salzburg/gpu-jupyter/master/extra/logo_gupyter.png"
     alt="GPU-Jupyter"
     width=661/>

#### GPU-Jupyter: Your GPU-accelerated JupyterLab with PyTorch, TensorFlow, and a rich data science toolstack for your reproducible deep learning experiments.

[![DOI](https://img.shields.io/badge/DOI-10.1007%2F978--3--032--13233--8__14-blue)](https://doi.org/10.1007/978-3-032-13233-8_14)
![Github Workflow](https://github.com/iot-salzburg/gpu-jupyter/actions/workflows/default.yml/badge.svg)
[![Maintenance](https://img.shields.io/badge/Maintained%3F-yes-green.svg)](https://github.com/iot-salzburg/gpu-jupyter/graphs/commit-activity)
[![GitHub pull-requests closed](https://badgen.net/github/closed-prs/iot-salzburg/gpu-jupyter)](https://github.com/iot-salzburg/gpu-jupyter/pulls?q=is%3Aclosed)
[![GitHub commits](https://badgen.net/github/commits/iot-salzburg/gpu-jupyter)](https://GitHub.com/iot-salzburg/gpu-jupyter/commit/)
[![GitHub forks](https://badgen.net/github/forks/iot-salzburg/gpu-jupyter/)](https://GitHub.com/iot-salzburg/gpu-jupyter/stargazers/)
[![Docker Pulls](https://badgen.net/docker/pulls/cschranz/gpu-jupyter?icon=docker&label=Pulls)](https://hub.docker.com/r/cschranz/gpu-jupyter)
[![Docker Stars](https://badgen.net/docker/stars/cschranz/gpu-jupyter?icon=docker&label=Stars)](https://hub.docker.com/r/cschranz/gpu-jupyter)
[![GitHub stars](https://badgen.net/github/stars/iot-salzburg/gpu-jupyter/)](https://GitHub.com/iot-salzburg/gpu-jupyter/network/)


### TL;DR

```bash
mkdir -p data
docker run --gpus all -it -p 8848:8888 -v "$(pwd)/data:/home/jovyan/work" --user root cschranz/gpu-jupyter:v1.12_cuda-13.4_ubuntu-26.04_python-only
```
Open [http://localhost:8848](http://localhost:8848) using the token printed in the terminal. See [Quickstart](#quickstart) below for requirements and all configuration options.


Welcome to this project, which provides a **GPU-capable environment** based on NVIDIA's official CUDA Docker image and the popular [Jupyter's Docker Stacks](https://github.com/jupyter/docker-stacks).
By utilizing version control for the source code, tagged data spaces, seeds for the random functions within isolated Docker containers, our solution **empowers researchers to conduct fully reproducible and sharable machine-learning experiments**.

![GPU-Jupyter Architecture](https://raw.githubusercontent.com/iot-salzburg/gpu-jupyter/refs/heads/master/extra/GPU_Jupyter_arch.png)
Architecture of the GPU-Jupyter Docker image on top of NVIDIA and Docker.

Please find an example of how to **use GPU-Jupyter to make your deep learning research reproducible with one single command on [github.com/iot-salzburg/reproducible-research-with-gpu-jupyter](https://github.com/iot-salzburg/reproducible-research-with-gpu-jupyter)**.


## Contents

1. [Quickstart](#quickstart)
2. [Configuration](#configuration)
   - [Docker parameters](#docker-parameters)
   - [Available GPU-Jupyter Images](#available-gpu-jupyter-images)
   - [Set a Static Token](#set-a-static-token)
   - [Deploy with Docker Compose](#deploy-with-docker-compose)
   - [Adaptions for using Tensorboard](#adaptions-for-using-tensorboard)
   - [Customized installations](#customized-installations)
   - [Share your customized Dockerfile](#share-your-customized-dockerfile)
3. [Build Your Image](#build-your-image)
   - [Configuration of the Dockerfile-Generation](#configuration-of-the-dockerfile-generation)
   - [Set NVIDIA CUDA Base Image](#set-nvidia-cuda-base-image)
   - [Specify Jupyter Docker Stacks Version](#specify-jupyter-docker-stacks-version)
4. [Issues and Contributing](#issues-and-contributing)
   - [Frequent Issues](#frequent-issues)
   - [Contribution](#contribution)
5. [Cite This Work](#cite-this-work)



## Quickstart

1. **Requirements:**

   - **NVIDIA GPU with drivers** that support the CUDA version of the image (a CUDA toolkit on the host is not needed)
   - **Docker**
   - **NVIDIA Container Toolkit**

    You can confirm that all requirements are matched if the Docker command below returns a result similar to this one:

    ```bash
    docker run --rm --gpus all nvidia/cuda:13.4.3-cudnn-runtime-ubuntu26.04 nvidia-smi
    ```
    ```bash
    ...
    Tue Dec 22 17:50:46 2026       
    +-----------------------------------------------------------------------------------------+
    | NVIDIA-SMI 620.85.01              KMD Version: 621.47        CUDA UMD Version: 13.5     |
    +-----------------------------------------+------------------------+----------------------+
    | GPU  Name                 Persistence-M | Bus-Id          Disp.A | Volatile Uncorr. ECC |
    | Fan  Temp   Perf          Pwr:Usage/Cap |           Memory-Usage | GPU-Util  Compute M. |
    |                                         |                        |               MIG M. |
    |=========================================+========================+======================|
    |   0  NVIDIA GeForce RTX 5070 Ti     On  |   00000000:01:00.0  On |                  N/A |
    |  0%   29C    P5             31W /  300W |     602MiB /  16303MiB |     18%      Default |
    |                                         |                        |                  N/A |
    +-----------------------------------------+------------------------+----------------------+

    +-----------------------------------------------------------------------------------------+
    | Processes:                                                                              |
    |  GPU   GI   CI              PID   Type   Process name                        GPU Memory |
    |        ID   ID                                                               Usage      |
    |=========================================================================================|
    |    0   N/A  N/A              56      G   /Xwayland                             N/A      |
    +-----------------------------------------------------------------------------------------+
    ```
    The field `CUDA UMD Version` (`CUDA Version` with older drivers) shows the highest CUDA version that the driver supports.

   If your computer doesn't have an NVIDIA GPU, you can get a cloud solution, e.g., using [Saturn Cloud](https://saturncloud.io/?utm_source=Github+&utm_Github=TDS&utm_campaign=ChristophSchranz&utm_term=GPUJupyter).
   **To install the NVIDIA drivers, Docker, and the NVIDIA Container Toolkit, follow the [installation guide](https://github.com/iot-salzburg/gpu-jupyter/blob/master/extra/README-installations.md) or the guide in this [Medium article: Set up Your own GPU-based Jupyter easily using Docker](https://medium.com/@christoph.schranz/set-up-your-own-gpu-based-jupyterlab-e0d45fcacf43)**.



2. **Pull and run the GPU-Jupyter image:**

   This may take some time as the whole environment for data science will be downloaded:


   ```bash
   cd your-working-directory
   mkdir -p data  # this directory is mounted into the container
   docker run --gpus all -it -p 8848:8888 -v "$(pwd)/data:/home/jovyan/work" -e GRANT_SUDO=yes -e JUPYTER_ENABLE_LAB=yes --user root cschranz/gpu-jupyter:v1.12_cuda-13.4_ubuntu-26.04_python-only
   ```
   ---
   This starts a Docker container of **GPU-Jupyter** with the version `v1.12_cuda-13.4_ubuntu-26.04_python-only` locally at [http://localhost:8848](http://localhost:8848) on port `8848`.
   Log in with the token that is displayed in the output (here `5b96bb15be315ccb24643ea368a52cc0ba13657fbc29e409`):
   ```bash
   docker exec -it [container-ID/name] jupyter server list
   # [JupyterServerListApp] Currently running servers:
   # [JupyterServerListApp] http://791003a731e1:8888/?token=5b96bb15be315ccb24643ea368a52cc0ba13657fbc29e409 :: /home/jovyan
   ```

    ![Jupyterlab Overview](https://raw.githubusercontent.com/iot-salzburg/gpu-jupyter/master/extra/jupyterlab-overview.png)

    Within JupyterLab, you can access your GPU using `nvidia-smi`.
    Install custom packages on top of the built image with `apt` (run `sudo apt update` before).
    To help you get started with using the GPU, the repository includes some sample code located in `extra/Getting_Started`.
    If you're new to JupyterLab or want to learn more about its features,
    we recommend checking out this [Jupyter Tutorial](https://www.youtube.com/watch?v=A5YyoCKxEOU).


### Video Tutorials

| 1. Setup | 2. VS Code | 3. Reproducible Research |
|:---:|:---:|:---:|
| [<img src="https://img.youtube.com/vi/N4Gmf4WeAu8/maxresdefault.jpg" alt="Video: GPU-ready JupyterLab in one Docker command" width="260"/>](https://www.youtube.com/watch?v=N4Gmf4WeAu8) | [<img src="https://img.youtube.com/vi/7x_j5AJeEOA/maxresdefault.jpg" alt="Video: Connect VS Code to a remote GPU via SSH and Docker" width="260"/>](https://www.youtube.com/watch?v=7x_j5AJeEOA) | [<img src="https://img.youtube.com/vi/pc_RVrQQeVs/maxresdefault.jpg" alt="Video: Reproducible deep learning in one Docker command" width="260"/>](https://www.youtube.com/watch?v=pc_RVrQQeVs) |
| Start JupyterLab with PyTorch and TensorFlow on your GPU ([article](https://cschranz.medium.com/set-up-your-own-gpu-based-jupyterlab-e0d45fcacf43)) | Edit in VS Code on your laptop, run on a remote GPU server ([article](https://cschranz.medium.com/connect-vs-code-to-your-remote-gpu-jupyter-instance-58b86a195d9e)) | Rerun a published experiment, then publish your own ([article](https://cschranz.medium.com/dockerized-gpu-jupyter-for-reproducible-research-for-ml-and-ai-a596362b164e)) |

Watch the whole series in the [GPU-Jupyter playlist](https://www.youtube.com/playlist?list=PLKLJ0YhS-xFU).

## Configuration

### Docker parameters

Customize the container using the following Docker parameters:

- **`--gpus all`**: Grants the container access to all available GPUs on the host system, enabling GPU acceleration for deep learning workloads.
- **`-it`**: Runs the container in **interactive mode**, allowing direct user interaction via a terminal (useful for executing commands inside the container).
- **`-d`**: Run Docker container in detached mode.
- **`-p 8848:8888`**: Maps **port 8888** of the container to **port 8848** on the host, enabling access to JupyterLab through `http://localhost:8848`.
- **`-v $(pwd):/home/jovyan/work`**: Mounts the current directory (`$(pwd)`) on the host to `/home/jovyan/work` inside the container, ensuring persistent access to files and code across sessions.
- **`-e GRANT_SUDO=yes`**: Grants the Jupyter user (`jovyan`) sudo privileges inside the container, allowing administrative commands if needed.
- **`-e JUPYTER_ENABLE_LAB=yes`**: Ensures JupyterLab (instead of the classic Jupyter Notebook interface) is enabled when the container starts.
- **`-e NB_UID=$(id -u) -e NB_GID=$(id -g)`**: Sets the **user ID (UID) and group ID (GID)** inside the container to match the host system’s user, preventing permission issues when accessing mounted files.
- **`-e JUPYTER_TOKEN=...`** (optional): Sets a static login token instead of a new random one at each start, see [Set a Static Token](#set-a-static-token).
- **`--user root`**: This is the default configuration for running Jupyter within containers, allowing unrestricted access to system configurations and software installations in the isolated environment.
- **`--restart unless-stopped`**: Restart policy of the container, e.g., at host restart.
- **`cschranz/gpu-jupyter:v1.12_cuda-13.4_ubuntu-26.04`**: Specifies the version of GPU-Jupyter, see the following section for available GPU-Jupyter images. It is strongly recommended to tag the version for the reproducibility of your experiments.

    <details>
    <summary><font color=blue>The most important Docker commands</font></summary>

    With these commands we can investigate the container:

    ```bash
    docker ps  # use the flat '-a' to view all
    docker stats
    docker logs [service-name | UID] -f  # view the logs
    docker exec -it [service-name | UID] bash  # open bash in the container
    docker rm -f [service-name | UID]  # stop container
    ```
    </details>



### Available GPU-Jupyter Images

All pre-built images are available on [Dockerhub](https://hub.docker.com/r/cschranz/gpu-jupyter). Here are the latest:

 - `v1.12_cuda-13.4_ubuntu-26.04` (full image, see package [README-versions](https://github.com/iot-salzburg/gpu-jupyter/blob/master/extra/README-versions.md))
 - `v1.12_cuda-13.4_ubuntu-26.04_python-only` (only with a python interpreter and without Julia and R)
 - `v1.12_cuda-13.4_ubuntu-26.04_slim` (only with a python interpreter and without additional packages)
 - `v1.11_cuda-13.0_ubuntu-24.04` (full image, see package [README-versions](https://github.com/iot-salzburg/gpu-jupyter/blob/master/extra/README-versions.md))
 - `v1.11_cuda-13.0_ubuntu-24.04_python-only` (only with a python interpreter and without Julia and R)
 - `v1.11_cuda-13.0_ubuntu-24.04_slim` (only with a python interpreter and without additional packages)


<details>
<summary><font color=blue> Older images</font></summary>

 - `v1.10_cuda-12.9_ubuntu-24.04` (full image, see package [README-versions](https://github.com/iot-salzburg/gpu-jupyter/blob/master/extra/README-versions.md))
 - `v1.10_cuda-12.9_ubuntu-24.04_python-only` (only with a python interpreter and without Julia and R)
 - `v1.10_cuda-12.9_ubuntu-24.04_slim` (only with a python interpreter and without additional packages)
 - `v1.9_cuda-12.6_ubuntu-24.04` (full image, see package [README-versions](https://github.com/iot-salzburg/gpu-jupyter/blob/master/extra/README-versions.md))
 - `v1.9_cuda-12.6_ubuntu-24.04_python-only` (only with a python interpreter and without Julia and R)
 - `v1.9_cuda-12.6_ubuntu-24.04_slim` (only with a python interpreter and without additional packages)
 - `v1.8_cuda-12.5_ubuntu-22.04` (full image, see package [README-versions](https://github.com/iot-salzburg/gpu-jupyter/blob/master/extra/README-versions.md))
 - `v1.8_cuda-12.5_ubuntu-22.04_python-only` (only with a python interpreter and without Julia and R)
 - `v1.8_cuda-12.5_ubuntu-22.04_slim` (only with a python interpreter and without additional packages)
 - `v1.7_cuda-12.3_ubuntu-22.04` (full image)
 - `v1.7_cuda-12.3_ubuntu-22.04_python-only` (only with a python interpreter and without Julia and R)
 - `v1.7_cuda-12.3_ubuntu-22.04_slim` (only with a python interpreter and without additional packages)
 - `v1.6_cuda-12.0_ubuntu-22.04` (full image)
 - `v1.6_cuda-12.0_ubuntu-22.04_python-only` (only with a python interpreter and without Julia and R)
 - `v1.6_cuda-12.0_ubuntu-22.04_slim` (only with a python interpreter and without additional packages)
 - `v1.6_cuda-11.8_ubuntu-22.04` (full image)
 - `v1.6_cuda-11.8_ubuntu-22.04_python-only` (only with a python interpreter and without Julia and R)
 - `v1.6_cuda-11.8_ubuntu-22.04_slim` (only with a python interpreter and without additional packages)
- `v1.5_cuda-12.0_ubuntu-22.04` (full image)
- `v1.5_cuda-12.0_ubuntu-22.04_python-only` (only with a python interpreter and without Julia and R)
- `v1.5_cuda-12.0_ubuntu-22.04_slim` (only with a python interpreter and without additional packages)
- `v1.5_cuda-11.8_ubuntu-22.04` (full image)
- `v1.5_cuda-11.8_ubuntu-22.04_python-only` (only with a python interpreter and without Julia and R)
- `v1.5_cuda-11.8_ubuntu-22.04_slim` (only with a python interpreter and without additional packages)
- `v1.5_cuda-11.6_ubuntu-20.04` (full image)
- `v1.5_cuda-11.6_ubuntu-20.04_python-only` (only with a python interpreter and without Julia and R)
- `v1.5_cuda-11.6_ubuntu-20.04_slim` (only with a python interpreter and without additional packages)
- `v1.4_cuda-11.6_ubuntu-20.04` (full image)
- `v1.4_cuda-11.6_ubuntu-20.04_python-only` (only with a python interpreter and without Julia and R)
- `v1.4_cuda-11.6_ubuntu-20.04_slim` (only with a python interpreter and without additional packages)
- `v1.4_cuda-11.2_ubuntu-20.04` (full image)
- `v1.4_cuda-11.2_ubuntu-20.04_python-only` (only with a python interpreter and without Julia and R)
- `v1.4_cuda-11.2_ubuntu-20.04_slim` (only with a python interpreter and without additional packages)
- `v1.4_cuda-11.0_ubuntu-20.04` (full image)
- `v1.4_cuda-11.0_ubuntu-20.04_python-only` (only with a python interpreter and without Julia and R)
- `v1.4_cuda-11.0_ubuntu-20.04_slim` (only with a python interpreter and without additional packages)
- `v1.4_cuda-11.0_ubuntu-18.04` (full image)
- `v1.4_cuda-11.0_ubuntu-18.04_python-only` (only with a python interpreter and without Julia and R)
- `v1.4_cuda-11.0_ubuntu-18.04_slim` (only with a python interpreter and without additional packages)
- `v1.4_cuda-10.1_ubuntu-18.04` (full image)
- `v1.4_cuda-10.1_ubuntu-18.04_python-only` (only with a python interpreter and without Julia and R)
- `v1.4_cuda-10.1_ubuntu-18.04_slim` (only with a python interpreter and without additional packages)
</details>

The version number, e.g. `v1.12`, declares the version of the generator setup and is directly linked to a commit hash of the [Jupyter Docker Stacks](https://github.com/jupyter/docker-stacks).
See the installed package versions, including (Python, Julia, R, PyTorch, and TensorFlow) under [README-versions](https://github.com/iot-salzburg/gpu-jupyter/blob/master/extra/README-versions.md).
The Cuda version, e.g. `cuda-13.4`, must be supported by the installed NVIDIA driver version on the host (`nvidia-smi` shows the highest supported CUDA version). The Ubuntu version in the tag is the operating system inside the container, the host can run another Linux distribution or Windows with WSL2.
In case you are using another version or the GPU libraries don't work on your hardware, please try to build the image on your own as described in [Build Your Image](#build-your-image).



### Set a Static Token

By default, Jupyter generates a new random token at each start.
The container's log output and `jupyter server list` show it:

```bash
docker logs gpu-jupyter_1 2>&1 | grep token=
docker exec -it gpu-jupyter_1 jupyter server list
```

To keep the same token across restarts, for example if the host is restarted periodically,
set the environment variable `JUPYTER_TOKEN` when you start the container.
Jupyter Server reads it at startup, so the token is not stored in the image.
Here, a UUID is used as a token, but any string works:

```bash
export JUPYTER_TOKEN=$(uuidgen)
echo $JUPYTER_TOKEN
docker run --gpus all -d -it -p 8848:8888 -v "$(pwd)/data:/home/jovyan/work" -e GRANT_SUDO=yes -e JUPYTER_ENABLE_LAB=yes -e NB_UID="$(id -u)" -e NB_GID="$(id -g)" -e JUPYTER_TOKEN=${JUPYTER_TOKEN} --user root --restart unless-stopped --name gpu-jupyter_1 cschranz/gpu-jupyter:v1.12_cuda-13.4_ubuntu-26.04_python-only
```

Then log in at [http://localhost:8848](http://localhost:8848) with this token.
Jupyter doesn't print a token that you set yourself in the log, it shows `token=...` instead.

You can also keep the token in a file `token.env`, the same file that [Docker Compose](#deploy-with-docker-compose) uses.
Create it with `echo "JUPYTER_TOKEN=$(uuidgen)" > token.env` and replace `-e JUPYTER_TOKEN=${JUPYTER_TOKEN}` in the command above with `--env-file token.env`.


### Deploy with Docker Compose

**Docker Compose features a convenient way for container management** through the text-based specification of Docker parameters and advanced resource constraints.
To run **GPU-Jupyter** with Docker Compose, you can use the `docker-compose.yml` as a basis for your setup.
It builds the image from `.build/` (see [Build Your Image](#build-your-image)). To use a pre-built image instead,
replace `build: .build` with e.g. `image: cschranz/gpu-jupyter:v1.12_cuda-13.4_ubuntu-26.04_python-only`.

```bash
docker compose up -d  # run in detached mode
docker compose ps  # check status
docker compose logs -f  # view the logs
docker compose down  # stop the container
```

The `docker-compose.yml` reads `JUPYTER_TOKEN` from an optional file `token.env` in the same directory, so that the token is not stored in the compose file.
`token.env` is listed in `.gitignore`, so it is not committed by accident.
Without the file, Jupyter generates a new random token at each start, which `docker compose logs` shows.

```bash
echo "JUPYTER_TOKEN=$(uuidgen)" > token.env
cat token.env  # e.g. JUPYTER_TOKEN=b5cd1234-3921-4424-90b5-47a1566d299a
docker compose up -d
```

After you change `token.env`, run `docker compose up -d` again: it recreates the container with the new token.
`docker compose restart` keeps the old token.

The relevant part of `docker-compose.yml`:
```yaml
    env_file:
      - path: token.env
        required: false
```


### Adaptions for using Tensorboard

Both TensorFlow and PyTorch support [tensorboard](https://www.tensorflow.org/tensorboard/get_started).
This package is already installed in the GPU-packages (since TensorFlow 2.22, it is no longer a dependency of TensorFlow and is installed separately in `custom/gpulibs.Dockerfile`) and can be used with these settings:

1. Forward the port in the docker command using `-p 6006:6006` to access in the browser on [localhost:6006](http://localhost:6006) (only for usage outside of JupyterLab).
2. Starting tensorboard with port binding within a container or Jupyterlab UI. Make sure the parameter `--bind_all` is set.

    ```bash
    docker exec -it [container-name/ID] bash
    root@749eb1a06d60:~# tensorboard --logdir mylogdir --bind_all
    ```
    ```jupyter
    %tensorboard --logdir logs/[logdir] --bind_all
    ```

3. Writing the states and results in the tensorboard log-dir, as described in the tutorials for [TensorFlow](https://www.tensorflow.org/tensorboard/get_started) and [PyTorch](https://pytorch.org/tutorials/recipes/recipes/tensorboard_with_pytorch.html) or in the Getting Started section `data/Getting_Started`.




### Customized installations

GPU-Jupyter is very flexible and allows custom installations even on the OS level.

- `pip install -r requirements.txt`: Install pip-packages specified in the requirements-file.
- `sudo apt install [package]`: Run `sudo apt update` before.

    Install packages in the command line or build specific packages from source.

For the best reproducibility, it is recommended to build on top of the Dockerfile, as described below.


### Share your customized Dockerfile

Build additional layers on top of GPU-Jupyter by creating a new `Dockerfile` for your setup:


```Dockerfile
# This Dockerfile builds the image of the deep learning experiment
FROM cschranz/gpu-jupyter:v1.12_cuda-13.4_ubuntu-26.04
LABEL authors="Your Name <e-mail@example.com>"

# #############################################################
# ################### Custom installations ####################
# #############################################################

# apt install your other packages
USER root
RUN apt-get update && \
    apt-get -y install apt-utils

# Copy requirements.txt and install in pip
ADD requirements.txt .
RUN pip install -r requirements.txt

# #############################################################
# ###################### Set environment ######################
# #############################################################

# fix permissions to avoid files or folders hidden in the container
USER root
RUN chown -R ${NB_USER}:${NB_GID} /home/jovyan/work/

# Switch back to user Jovyan to avoid accidental container runs as root
USER ${NB_UID}
WORKDIR ${HOME}
```

Build your custom GPU-Jupyter Dockerfile and tag it for sharing your reproducible setup seamlessly!

```bash
docker build -t your-dockerhub-username/image-name:tag .
docker push your-dockerhub-username/image-name:tag  # optionally push to Dockerhub
docker run --gpus all --rm -it -p 8849:8888 your-dockerhub-username/image-name:tag
```


## Build Your Image

If you have a specific GPU architecture the recommended option is to build your own Docker image by adapting the  partial Dockerfiles in `custom/` and generating and building a new Dockerfile. To use a custom base image, modify `custom/header.Dockerfile`. To install specific GPU-related libraries, modify `custom/gpulibs.Dockerfile`, and to add specific libraries, append them to `custom/usefulpackages.Dockerfile`.
**Keep in mind that every time a Dockerfile is generated, the file `.build/Dockerfile` is overwritten, so it's best to append custom installations in `custom/usefulpackages.Dockerfile` or `generate-Dockerfile.sh`.**

After making the necessary modifications, regenerate the `Dockerfile` in `/.build`. Once you have confirmed that your GPU is accessible within Docker containers by running `docker run --rm --gpus all nvidia/cuda:13.4.3-cudnn-runtime-ubuntu26.04 nvidia-smi` and seeing the GPU statistics, you can generate, build, and run the Docker image.

```bash
git clone https://github.com/iot-salzburg/gpu-jupyter.git
cd gpu-jupyter
git branch  # Check for existing branches
git checkout v1.12_cuda-13.4_ubuntu-26.04  # select or create a new version
# generate the Dockerfile with Python and without Julia and R (see options: --help)
./generate-Dockerfile.sh --python-only
docker build -t gpu-jupyter .build/ --progress=plain  # will take a while
docker run --rm --gpus all -it -p 8848:8888 -v "$(pwd)/data:/home/jovyan/work" -e GRANT_SUDO=yes -e JUPYTER_ENABLE_LAB=yes -e NB_UID="$(id -u)" -e NB_GID="$(id -g)" --user root --name gpu-jupyter gpu-jupyter

docker exec -it gpu-jupyter jupyter server list  # print token, e.g. from another terminal
# Currently running servers:
# http://localhost:8888/?token=b7d21295f604e8444981fdfff68a035539c61d1aeffc27d2 :: /home/jovyan
```

This command starts a container with GPU support and a shared local data volume `/data`, along with other necessary configurations, such as root permissions to install packages within the container. For more configuration options, see [Configuration of the Dockerfile-Generation](#configuration-of-the-dockerfile-generation) below.



### Configuration of the Dockerfile-Generation

To generate a Dockerfile for *GPU-Jupyter*, you can use the script `generate-Dockerfile.sh`. It generates a Dockerfile in the `.build/` directory, which is overwritten with each new generation.

The script has the following parameters:


* `-h|--help`: Show a help message.

* `-c|--commit`: specify a commit or `"latest"` for the `Jupyter's Docker Stacks`,
the default commit is a working one.

* `-s|--slim`: Generate a slim Dockerfile.
As some installations are not needed by everyone, there is the possibility to skip some
installations to reduce the size of the image.
Here the `scipy-notebook` is used instead of `datascience-notebook`
that comes with Julia and R, see [Jupyter's Docker Stacks](https://github.com/jupyter/docker-stacks).
Moreover, none of the packages within `custom/usefulpackages.Dockerfile` is installed.

* `--python-only|--no-datascience-notebook`: As the name suggests, the `datascience-notebook`
is not installed on top of the `scipy-notebook`, but the packages within `custom/usefulpackages.Dockerfile` are.

* `--no-useful-packages`: On top of the `datascience-notebook` (Julia and R),
the essential `gpulibs` are installed, but not the packages within `custom/usefulpackages.Dockerfile`.

Note that only one of the parameters `--slim`, `--python-only`, and `--no-useful-packages` can be used at the same time.

The password option `-p|--pw|--password` was removed in v1.12.
To log in with the same credentials at each start, set a static token instead, see [Set a Static Token](#set-a-static-token).


### Set NVIDIA CUDA Base Image

The GPU libraries such as PyTorch and Tensorflow in `custom/gpulibs.Dockerfile` must support the CUDA version and NVIDIA drivers on the host machine. Check out the compatibility lists for [PyTorch](https://pytorch.org/get-started/locally/) and [Tensorflow](https://www.tensorflow.org/install/source#gpu) or search online for the explicit versions.

The CUDA version that the host's NVIDIA driver supports must be equal to or higher than that used by the container (set within `custom/header.Dockerfile`).
Check it in the field `CUDA UMD Version` (`CUDA Version` with older drivers) of `nvidia-smi` (`nvcc --version` only shows the version of a CUDA toolkit installed on the host, which is not needed to run the containers) and the version compatibilities
for CUDA-dependent packages as [Pytorch](https://pytorch.org/get-started/locally/)
 respectively [Tensorflow](https://www.tensorflow.org/install/gpu) previously.
Then modify, if supported, the CUDA-version in the line `FROM nvidia/cuda:X.Y.Z-cudnn-runtime-ubuntuYY.MM`
in `custom/header.Dockerfile`  (find available tags [here](https://hub.docker.com/r/nvidia/cuda/tags)).



### Specify Jupyter Docker Stacks Version

The [Jupyter's Docker Stacks](https://github.com/jupyter/docker-stacks) is used as a submodule within `.build/docker-stacks`. Per default, the head of the commit is set to a commit on which `gpu-jupyter` runs stable.
To set the docker-stacks to a specific version generate the Dockerfile with a specific [docker-stacks commit](https://github.com/jupyter/docker-stacks/commits/main), run:

```bash
./generate-Dockerfile.sh --commit c1c32938438151c7e2a22b5aa338caba2ec01da2
```

To update the generated Dockerfile to the latest commit, run:

```bash
./generate-Dockerfile.sh --commit latest
```

A new build can last some time and may consume a lot of data traffic. Note, that untested versions can result in version conflicts.



## Issues and Contributing

### Frequent Issues:

- **No GPU found / CUDA error on Maxwell, Pascal, or Volta GPUs (e.g. GTX 10-series, Tesla P100/V100).**
    CUDA 13.0 dropped support for pre-Turing architectures. Use `v1.10_cuda-12.9_ubuntu-24.04` or earlier on these GPUs instead.

- **`nvidia-container-cli: requirement error: unsatisfied condition: cuda>=13.4`.**
    The NVIDIA driver on the host is too old for the CUDA version of the image. NVIDIA lists the driver branch of each CUDA version
    in the [CUDA Toolkit release notes](https://docs.nvidia.com/cuda/cuda-toolkit-release-notes/index.html): GeForce GPUs need a driver of branch R615 or newer
    for `cuda-13.4` images (data center and professional GPUs may also start them on older long-term support branches).
    Update the driver (see the [installation guide](https://github.com/iot-salzburg/gpu-jupyter/blob/master/extra/README-installations.md)) or use an image with an older CUDA version.

- **Can't reach Jupyter from another device when using Podman.**
    On the host, run `podman port gpu-jupyter 8888/tcp` (substitute your container name).
    For a mapping such as `0.0.0.0:8848` or `127.0.0.1:8848`, try `curl -I http://127.0.0.1:8848/`.
    For a specific LAN address, test that address instead. Use HTTPS if configured.
    If there is no HTTP response, check the mapping and Jupyter startup logs.
    If the host gets a response but a second device cannot reach the host's LAN address on TCP 8848, check the binding, routing and firewall rules.

    A loopback-only mapping limits access to the host. Keep it for local use or use an SSH tunnel for remote access.
    If you need direct LAN access, keep token or password authentication enabled and use HTTPS.
    When creating the container, [publish the port](https://docs.podman.io/en/stable/markdown/podman-run.1.html#publish-p-hostip-hostport-containerport-protocol)
    only on the host's trusted LAN address, e.g. `-p 192.168.1.10:8848:8888` (replace the example IP).
    Restrict access to trusted clients and never expose Jupyter to the public internet.

- **Can't save a file within the GPU-Jupyter Container.**
    This issue originates from non-privileged file ownership of a mounted volume.
    Run `sudo chown -R [USER]:[GROUP] /path/to/project/data/`.

- **Can't install packages with apt.**
    Make sure to run `sudo apt update` before.

- **Can't execute the bash scripts.**
    ```bash
    $ bash generate-Dockerfile.sh
    generate-Dockerfile.sh: line 2: cd: $'/path/to/gpu-jupyter\r': No such file or directory
    generate-Dockerfile.sh: line 3: $'\r': command not found
    generate-Dockerfile.sh: line 9: $'\r': command not found
    generate-Dockerfile.sh: line 11: syntax error near unexpected token `$'in\r''
    generate-Dockerfile.sh: line 11: `while [[ "$#" -gt 0 ]]; do case $1 in
    ```
    The reason for this issue is that the line breaks between Unix and Windows-based systems are different and in the current version different.

    **Solution**: Change the line endings of the bash scripts. This can be done e.g. in the *Notepad++* under
    *Edit* - *EOL Conversion*, or using `dos2unix`
    ```bash
    sudo apt install dos2unix
    dos2unix generate-Dockerfile.sh
    ```

- **No GPU available - error**
    The docker-compose start breaks with:
    ```bash
    ERROR: for fc8d8dfbebe9_gpu-jupyter_gpu-jupyter_1  Cannot start service gpu-jupyter: OCI runtime create failed: container_linux.go:370: starting container process caused: process_linux.go:459: container init ca
    used: Running hook #0:: error running hook: exit status 1, stdout: , stderr: nvidia-container-cli: initialization error: driver error: failed to process request: unknown
    ```
    **Solution**:
    Check if the GPU is available on the host node via `nvidia-smi` and run with the described `docker`-commands.
    If the error still occurs, so try there could be an issue that docker can't use the GPU. Please try [this](https://cschranz.medium.com/set-up-your-own-gpu-based-jupyterlab-e0d45fcacf43) or similar tutorials on how to install the required drivers.

- **Some file is not found:**
    ```
    Step 22/64 : COPY --chown="${NB_UID}:${NB_GID}" initial-condarc "${CONDA_DIR}/.condarc"
  COPY failed: file not found in build context or excluded by .dockerignore: stat initial-condarc: file does not exist
  ```
  &rarr; Adapt `generate-Dockerfile.sh` so that it copies `initial-condarc` into the working directory as it does with other files. Renamed files result in a similar issue and solution.

- **The specified package version is not compatible with the drivers.**
    ```
    Step 56/64 : RUN pip install --upgrade pip &&     pip install --no-cache-dir "tensorflow==2.6.2" &&     pip install --no-cache-dir keras
     ---> Running in 7c5701a3d780
    Requirement already satisfied: pip in /opt/conda/lib/python3.10/site-packages (22.1.2)
    ERROR: Could not find a version that satisfies the requirement tensorflow==2.6.2 (from versions: 2.8.0rc0, 2.8.0rc1, 2.8.0, 2.8.1, 2.8.2, 2.9.0rc0, 2.9.0rc1, 2.9.0rc2, 2.9.0, 2.9.1)
    ERROR: No matching distribution found for tensorflow==2.6.2
    ```

    &rarr; Just update the package to a version that is compatible, here tensorflow 2.8.2 was.

- **Branch `master` is not known:**
    ```
    error: pathspec 'master' did not match any file(s) known to git.
    ```
    &rarr; The default branch of [Jupyter's Docker Stacks](https://github.com/jupyter/docker-stacks) were
    renamed from `master` to `main`. Delete the subdirectory `.build/docker-stacks` and regenerate the Dockerfile.
    General information on submodules can be found in
    [this tutorial](https://www.vogella.com/tutorials/GitSubmodules/article.html).

- **Jupyter can't be reached from other devices when using Podman.**
    Rootless Podman doesn't open published ports in the firewall of the host.
    Open port `8848` there (only in a trusted network), or use an SSH tunnel: `ssh -L 8848:localhost:8848 user@your-server`.

### Contribution

This project has the intention to create a robust image for CUDA-based GPU applications,
which is built on top of the official NVIDIA CUDA Docker image and [Jupyter's Docker Stacks](https://github.com/jupyter/docker-stacks). A big thank you to [Jupyter's Docker Stacks](https://github.com/jupyter/docker-stacks) for creating and maintaining a robust Python, R, and Julia toolstack for Data Science.

Please help us to improve this project by:

* [filing a new issue](https://github.com/iot-salzburg/gpu-jupyter/issues/new)
* [open a pull request](https://help.github.com/articles/using-pull-requests/)


## Cite This Work

If you use GPU-Jupyter in your research, please cite our paper and name the image tag you used,
for example `cschranz/gpu-jupyter:v1.12_cuda-13.4_ubuntu-26.04`:

> Schranz, C., Pilosov, M., & Beeking, M. (2026). GPU-Jupyter: A Framework for Reproducible Deep Learning Research.
> In *Data Science – Analytics and Applications* (pp. 137–146). International Data Science Conference (iDSC 2025).
> Springer, Cham. https://doi.org/10.1007/978-3-032-13233-8_14

```bibtex
@inproceedings{Schranz2026GPUJupyter,
  author    = {Schranz, Christoph and Pilosov, Michael and Beeking, Moritz},
  title     = {{GPU-Jupyter}: A Framework for Reproducible Deep Learning Research},
  booktitle = {Data Science -- Analytics and Applications},
  note      = {International Data Science Conference (iDSC 2025)},
  publisher = {Springer Nature Switzerland},
  address   = {Cham},
  year      = {2026},
  month     = nov,
  pages     = {137--146},
  doi       = {10.1007/978-3-032-13233-8_14}
}
```

An earlier version is freely available on [ResearchGate](https://www.researchgate.net/publication/393662057).
