#!/usr/bin/bash
# Base package set: removals, developer toolchain, and (arcos-nvidia) the CUDA toolkit.
# This is its own build step so the large CUDA layer stays cached while the desktop changes.
set -xeuo pipefail

kernel_before=$(rpm -q kernel-core)

# No toolbox/distrobox workflow on ArcOS.
dnf5 -y remove toolbox distrobox

# Compilers, and the -devel libraries GPUI and Smithay need. Toolchains (rustup, mise, pnpm,
# Homebrew) are installed per user in $HOME.
dnf5 -y install \
    gcc gcc-c++ clang cmake make pkgconf git \
    alsa-lib-devel fontconfig-devel freetype-devel glib2-devel libdisplay-info-devel \
    libdrm-devel libinput-devel libseat-devel libva-devel libxcb-devel libxkbcommon-devel \
    libxkbcommon-x11-devel libzstd-devel mesa-libgbm-devel openssl-devel pixman-devel \
    sqlite-devel systemd-devel vulkan-loader-devel wayland-devel wayland-protocols-devel

if [[ "${VARIANT}" == arcos-nvidia ]]; then
    # CUDA toolkit and cuDNN from negativo17's fedora-nvidia repo, the repo the driver comes
    # from (the base ships it disabled). nvcc uses the cuda-gcc compat compiler it pulls in,
    # and links the static CUDA runtime by default (as does CMake), hence cuda-cudart-static.
    # The driver itself must stay exactly as the base built it, matching the kmod.
    dnf5 -y install --enablerepo=fedora-nvidia \
        --exclude='kmod-nvidia*,nvidia-driver*,nvidia-kmod*,libnvidia*' \
        cuda-devel cuda-cudart-static cuda-cudnn-devel
fi

# The NVIDIA kmod is built for the base kernel; nothing here may change it.
[[ "$(rpm -q kernel-core)" == "${kernel_before}" ]] || { echo "kernel changed during build" >&2; exit 1; }
