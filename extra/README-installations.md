# Guide for the installation


## Installation of NVIDIA drivers and CUDA

The driver on the host must support the CUDA version of the image. NVIDIA lists the driver branch
of each CUDA version in the [CUDA Toolkit release notes](https://docs.nvidia.com/cuda/cuda-toolkit-release-notes/index.html)
(e.g. CUDA 13.4: R615, CUDA 13.5: R620), so `cuda-13.4` images (`v1.12`) need a driver of branch R615 or newer on GeForce GPUs.
We recommend the driver branch R620, a long-term support branch that NVIDIA supports until September 2029,
see [NVIDIA's driver branches](https://docs.nvidia.com/datacenter/tesla/drivers/supported-drivers-and-cuda-toolkit-versions.html).
New feature branches such as R615 are short-lived.

```bash
# add NVIDIA's CUDA repository for the host's Ubuntu version (e.g. ubuntu2404 or ubuntu2604)
distro="ubuntu$(. /etc/os-release && echo "$VERSION_ID" | tr -d .)"
wget "https://developer.download.nvidia.com/compute/cuda/repos/${distro}/x86_64/cuda-keyring_1.1-1_all.deb"
sudo dpkg -i cuda-keyring_1.1-1_all.deb
sudo apt update

# install the driver with the open kernel modules,
# pinned to the R620 branch so that updates stay within this branch
sudo apt install nvidia-driver-pinning-620
sudo apt install nvidia-open
sudo reboot

# test the driver, the shown CUDA (UMD) version is the highest one that the driver supports
nvidia-smi

# optional: the CUDA toolkit on the host is only needed to compile CUDA code outside of containers
sudo apt install cuda-toolkit-13-4
```

### Windows with WSL2

On Windows, install only the NVIDIA driver for Windows (Game Ready or Studio driver, branch R615 or newer
for `cuda-13.4` images, we recommend R620). It also provides the GPU to WSL2.
Do **not** install a Linux NVIDIA driver inside WSL2. Install WSL2 with `wsl --install -d Ubuntu-24.04` in an
administrator PowerShell, then follow the Docker and NVIDIA Container Toolkit steps below inside WSL2.

## Installation of Docker


```bash
sudo apt update
sudo apt install ca-certificates curl

# add Docker's official GPG key
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

# add the repository to Apt sources, using the host's own Ubuntu codename
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt update

# docker-compose-plugin provides the "docker compose" subcommand (Compose V2)
sudo apt install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl status docker  # check the systemctl status of the docker-service
sudo systemctl enable docker  # enable autostart of the docker-service
docker  # help for docker
sudo docker run hello-world  # check if pulling and running works
```

```bash
sudo usermod -aG docker ${USER}
su - ${USER}
groups  # check if docker is listed
```

```bash
docker compose version  # check the version
```

## Installation of the NVIDIA Container Toolkit

The NVIDIA Container Toolkit makes the GPU available in Docker containers.
On a native Linux host, it is available from the CUDA repository added above.
In WSL2, add NVIDIA's container toolkit repository first, as described in the
[NVIDIA Container Toolkit installation guide](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html).

```bash
sudo apt install nvidia-container-toolkit
sudo nvidia-ctk runtime configure --runtime=docker  # register the NVIDIA runtime in Docker
sudo systemctl restart docker

# check that containers can access the GPU
docker run --rm --gpus all nvidia/cuda:13.4.3-cudnn-runtime-ubuntu26.04 nvidia-smi
```