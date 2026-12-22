#!/usr/bin/bash
# Base package set: removals, system utilities, developer toolchain, VM tooling, and
# (arcos-nvidia) the NVIDIA open driver, kmods and CUDA toolkit.
# This is its own build step so the large CUDA/NVIDIA layer stays cached while the desktop changes.
set -xeuo pipefail

kernel_before=$(rpm -q kernel-core)

# No toolbox workflow on ArcOS.
dnf5 -y remove toolbox

# System utilities and fonts that Fedora's base-atomic omits.
dnf5 -y install \
    just flatpak-spawn fuse vim-enhanced libva-utils google-noto-sans-cjk-fonts

# Compilers, and the -devel libraries GPUI and Smithay need. Toolchains (rustup, mise, pnpm,
# Homebrew) are installed per user in $HOME.
dnf5 -y install \
    gcc gcc-c++ clang cmake make pkgconf git \
    alsa-lib-devel fontconfig-devel freetype-devel glib2-devel libdisplay-info-devel \
    libdrm-devel libinput-devel libseat-devel libva-devel libxcb-devel libxkbcommon-devel \
    libxkbcommon-x11-devel libzstd-devel mesa-libgbm-devel openssl-devel pixman-devel \
    sqlite-devel systemd-devel vulkan-loader-devel wayland-devel wayland-protocols-devel

# What AI coding agents' sandboxes need, so they work without setup (SECURITY.md DV-4): Claude
# Code's uses bubblewrap and socat, Codex's bubblewrap.
dnf5 -y install bubblewrap socat

# VM testing of ArcOS images, on ArcOS itself (`just arcos::vm-disk`, `just arcos::run-vm`):
# QEMU with the virgl display Hyprland needs, UEFI firmware (also with Secure Boot), a
# software TPM, and bcvk, which installs an image onto a VM disk.
dnf5 -y install --setopt=install_weak_deps=False \
    qemu-system-x86-core qemu-img qemu-ui-egl-headless qemu-device-display-virtio-vga-gl \
    edk2-ovmf swtpm bcvk

if [[ "${VARIANT}" == arcos-nvidia ]]; then
    akmods=/run/akmods-nvidia
    # shellcheck disable=SC1091
    source "${akmods}/rpms/kmods/nvidia-vars"

    # Match the kernel to what uBlue built kmod-nvidia against. On days Fedora ships a new kernel
    # in base-atomic before akmods-nvidia-open rebuilds, swap in the exact Fedora kernel RPMs
    # bundled inside akmods-nvidia-open so arcos-nvidia keeps building cleanly.
    current_kernel=$(rpm -q --qf '%{VERSION}-%{RELEASE}.%{ARCH}' kernel-core)
    if [[ "${current_kernel}" != "${KERNEL_VERSION}" ]]; then
        rpm --erase --nodeps kernel kernel-core kernel-modules kernel-modules-core kernel-modules-extra
        rm -rf "/usr/lib/modules/${current_kernel}"
        # Bypass dracut/rpm-ostree kernel-install hooks; dracut runs once below with the kmod in place.
        mv /usr/lib/kernel/install.d/05-rpmostree.install /usr/lib/kernel/install.d/05-rpmostree.install.bak
        mv /usr/lib/kernel/install.d/50-dracut.install /usr/lib/kernel/install.d/50-dracut.install.bak
        printf '#!/bin/sh\nexit 0\n' > /usr/lib/kernel/install.d/05-rpmostree.install
        printf '#!/bin/sh\nexit 0\n' > /usr/lib/kernel/install.d/50-dracut.install
        chmod +x /usr/lib/kernel/install.d/05-rpmostree.install /usr/lib/kernel/install.d/50-dracut.install
        dnf5 -y install \
            "${akmods}/kernel-rpms/kernel-${KERNEL_VERSION}.rpm" \
            "${akmods}/kernel-rpms/kernel-core-${KERNEL_VERSION}.rpm" \
            "${akmods}/kernel-rpms/kernel-modules-${KERNEL_VERSION}.rpm" \
            "${akmods}/kernel-rpms/kernel-modules-core-${KERNEL_VERSION}.rpm" \
            "${akmods}/kernel-rpms/kernel-modules-extra-${KERNEL_VERSION}.rpm"
        mv -f /usr/lib/kernel/install.d/05-rpmostree.install.bak /usr/lib/kernel/install.d/05-rpmostree.install
        mv -f /usr/lib/kernel/install.d/50-dracut.install.bak /usr/lib/kernel/install.d/50-dracut.install
        kernel_before=$(rpm -q kernel-core)
    fi

    # Installs the disabled negativo17 fedora-nvidia and nvidia-container-toolkit repos, CDI
    # refresh preset, and nvidia-container SELinux policy module.
    dnf5 -y install "${akmods}/rpms/ublue-os"/ublue-os-nvidia-addons-*.rpm

    # 32-bit Mesa libraries for multilib Vulkan/OpenGL apps alongside the 32-bit NVIDIA driver libs.
    dnf5 -y install \
        mesa-dri-drivers.i686 mesa-filesystem.i686 mesa-libEGL.i686 \
        mesa-libGL.i686 mesa-libgbm.i686 mesa-vulkan-drivers.i686

    # Install the pre-signed NVIDIA open kmod and matching driver RPMs from akmods-nvidia-open.
    # Skip nvidia-xconfig and xorg-x11-nvidia: ArcOS only runs Wayland sessions (X11 apps use
    # Xwayland), and skipping them avoids pulling in the Xorg server.
    nvidia_rpms=()
    for rpm in "${akmods}/rpms/nvidia"/*.rpm; do
        case "$(basename "${rpm}")" in
        nvidia-xconfig-* | xorg-x11-nvidia-*) continue ;;
        *) nvidia_rpms+=("${rpm}") ;;
        esac
    done

    dnf5 -y install --enablerepo=fedora-nvidia,nvidia-container-toolkit \
        --exclude='nvidia-xconfig*,xorg-x11-nvidia*' \
        "${nvidia_rpms[@]}" \
        "${akmods}/rpms/kmods/kmod-nvidia-${KERNEL_VERSION}-${NVIDIA_AKMOD_VERSION}.${DIST_ARCH}.rpm" \
        nvidia-container-toolkit egl-wayland libva-nvidia-driver

    # CUDA toolkit and cuDNN from negativo17's fedora-nvidia repo (shipped disabled by
    # ublue-os-nvidia-addons). nvcc uses the cuda-gcc compat compiler it pulls in, and links the
    # static CUDA runtime by default (as does CMake), hence cuda-cudart-static. The driver itself
    # must stay pinned to the version matching kmod-nvidia.
    dnf5 -y install --enablerepo=fedora-nvidia \
        --exclude='kmod-nvidia*,nvidia-driver*,nvidia-kmod*,libnvidia*' \
        cuda-devel cuda-cudart-static cuda-cudnn-devel

    # Force-load NVIDIA (and Intel/AMD iGPU drivers for hybrid laptops) in the initramfs, then
    # rebuild initramfs.img so the new kmod and /usr/lib/modprobe.d/nvidia.conf take effect at boot.
    sed -i 's@omit_drivers@force_drivers@g' /usr/lib/dracut/dracut.conf.d/99-nvidia.conf
    sed -i 's@ nvidia @ i915 amdgpu nvidia @g' /usr/lib/dracut/dracut.conf.d/99-nvidia.conf
    DRACUT_NO_XATTR=1 dracut --no-hostonly --kver "${KERNEL_VERSION}" --reproducible --add ostree \
        -f "/usr/lib/modules/${KERNEL_VERSION}/initramfs.img"
    chmod 0600 "/usr/lib/modules/${KERNEL_VERSION}/initramfs.img"
fi

# Nothing after the optional akmods kernel sync may change the kernel.
[[ "$(rpm -q kernel-core)" == "${kernel_before}" ]] || { echo "kernel changed during build" >&2; exit 1; }
