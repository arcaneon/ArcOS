#!/usr/bin/bash
# NVIDIA driver, pre-signed open kmods (from uBlue's akmods-nvidia-open), container toolkit,
# and CUDA/cuDNN from NVIDIA's official upstream repo. Built on top of the arcos image.
set -xeuo pipefail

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
fi
kernel_before=$(rpm -q kernel-core)

# Installs nvidia-container-toolkit.repo, CDI refresh preset, and nvidia-container SELinux policy.
dnf5 -y install "${akmods}/rpms/ublue-os"/ublue-os-nvidia-addons-*.rpm

# NVIDIA's official upstream repo for nvidia-driver-selinux, CUDA toolkit, and cuDNN (no
# negativo17.org). cuda-rhel10 carries both CUDA 13.x and libcudnn9-devel-cuda-13; removed at
# the end of this script so it isn't left configured on the installed system.
dnf5 -y config-manager addrepo \
    --from-repofile=https://developer.download.nvidia.com/compute/cuda/repos/rhel10/x86_64/cuda-rhel10.repo

# 32-bit Mesa libraries for multilib Vulkan/OpenGL apps alongside the 32-bit NVIDIA driver libs.
dnf5 -y install \
    mesa-dri-drivers.i686 mesa-filesystem.i686 mesa-libEGL.i686 \
    mesa-libGL.i686 mesa-libgbm.i686 mesa-vulkan-drivers.i686

# Pre-signed NVIDIA open kmod and matching driver RPMs from akmods-nvidia-open. Skip
# nvidia-xconfig and xorg-x11-nvidia: ArcOS only runs Wayland sessions (X11 apps use Xwayland).
nvidia_rpms=()
for rpm in "${akmods}/rpms/nvidia"/*.rpm; do
    case "$(basename "${rpm}")" in
    nvidia-xconfig-* | xorg-x11-nvidia-*) continue ;;
    *) nvidia_rpms+=("${rpm}") ;;
    esac
done

dnf5 -y install --enablerepo=nvidia-container-toolkit \
    --exclude='nvidia-xconfig*,xorg-x11-nvidia*' \
    "${nvidia_rpms[@]}" \
    "${akmods}/rpms/kmods/kmod-nvidia-${KERNEL_VERSION}-${NVIDIA_AKMOD_VERSION}.${DIST_ARCH}.rpm" \
    nvidia-driver-selinux nvidia-container-toolkit egl-wayland libva-nvidia-driver

# CUDA compiler, dev libraries, CLI tools, and cuDNN from NVIDIA's official repo (skipping the
# ~2.7 GiB nsight GUI profilers that cuda-toolkit pulls into /opt/nvidia). The driver stays
# pinned to the akmods build. /usr/local -> ../var/usrlocal is dangling on bootc images until
# created; create it for unpack, then relocate /var/usrlocal/cuda-* into /usr/lib so bootc lint
# passes and OS updates replace CUDA atomically. tmpfiles.d/arcos-cuda.conf exposes
# /usr/local/cuda at boot.
cuda_ver=$(dnf5 -q repoquery --repo=cuda-rhel10-x86_64 --latest-limit=1 --qf '%{version}\n' cuda-toolkit | awk -F. '{print $1"-"$2}')
cuda_major=${cuda_ver%%-*}
mkdir -p /var/usrlocal
dnf5 -y install --setopt=install_weak_deps=False \
    --exclude='kmod-nvidia*,nvidia-driver*,nvidia-kmod*,libnvidia*,nvidia-open*' \
    "cuda-compiler-${cuda_ver}" \
    "cuda-libraries-devel-${cuda_ver}" \
    "cuda-command-line-tools-${cuda_ver}" \
    "cuda-nvml-devel-${cuda_ver}" \
    "libcudnn9-devel-cuda-${cuda_major}"

# Remove the temporary upstream repo file so the installed image only ships Fedora's repos.
rm -f /etc/yum.repos.d/cuda-rhel10.repo

cuda_dir=$(readlink -f /var/usrlocal/cuda)
[[ -d "${cuda_dir}" && ! -L "${cuda_dir}" ]] || { echo "expected real directory behind /var/usrlocal/cuda, got '${cuda_dir}'" >&2; exit 1; }
cuda_name=$(basename "${cuda_dir}")
mv "${cuda_dir}" "/usr/lib/${cuda_name}"
ln -sfn "${cuda_name}" /usr/lib/cuda
test -x /usr/lib/cuda/bin/nvcc
rm -rf /var/usrlocal /etc/alternatives/cuda /etc/alternatives/cuda-*
rm -f /etc/ld.so.conf.d/*cuda*.conf /etc/ld.so.conf.d/gds-*.conf

# Overlay NVIDIA and CUDA configs (MOK cert, Wayland/VA-API env, PATH, ldconfig, tmpfiles.d).
cp -avf /ctx/system_files_nvidia/. /
ldconfig

# Services and SELinux module for NVIDIA CDI and persistence daemon.
systemctl enable nvidia-cdi-refresh.service nvidia-cdi-refresh.path nvidia-persistenced.service
semodule -i /usr/share/selinux/packages/nvidia-container.pp

# Force-load NVIDIA (and Intel/AMD iGPU drivers for hybrid laptops) in the initramfs, then
# rebuild initramfs.img so the new kmod and /usr/lib/modprobe.d/nvidia.conf take effect at boot.
sed -i 's@omit_drivers@force_drivers@g' /usr/lib/dracut/dracut.conf.d/99-nvidia.conf
sed -i 's@ nvidia @ i915 amdgpu nvidia @g' /usr/lib/dracut/dracut.conf.d/99-nvidia.conf
DRACUT_NO_XATTR=1 dracut --no-hostonly --kver "${KERNEL_VERSION}" --reproducible --add ostree \
    -f "/usr/lib/modules/${KERNEL_VERSION}/initramfs.img"
chmod 0600 "/usr/lib/modules/${KERNEL_VERSION}/initramfs.img"

# Secure Boot (SB-1): every kernel module must be signed by Fedora or uBlue.
{ set +x; } 2>/dev/null
untrusted=$(find /usr/lib/modules -name '*.ko*' | while read -r module; do
    case "$(modinfo -F signer "${module}")" in
    "Fedora kernel signing key" | "ublue kernel") ;;
    *) echo "${module}" ;;
    esac
done)
set -x
[[ -z "${untrusted}" ]] || { echo "kernel modules Secure Boot would refuse:" >&2; echo "${untrusted}" >&2; exit 1; }

# The NVIDIA kmod must match the driver userspace and the kernel must not have drifted.
kmod_version=$(rpm -q --qf '%{VERSION}' kmod-nvidia)
driver_version=$(rpm -q --qf '%{VERSION}' nvidia-driver)
[[ "${kmod_version}" == "${driver_version}" ]] || { echo "kmod-nvidia ${kmod_version} != nvidia-driver ${driver_version}" >&2; exit 1; }
[[ "$(rpm -q kernel-core)" == "${kernel_before}" ]] || { echo "kernel changed during build" >&2; exit 1; }

# Build leftovers, as in system.sh.
dnf5 clean all
rm -rf /var/lib/dnf/repos /var/roothome
find /tmp /var/tmp -mindepth 1 -maxdepth 1 -exec rm -rf {} +
find /run -mindepth 1 -maxdepth 1 ! -name .containerenv ! -name secrets ! -name systemd ! -name akmods-nvidia -exec rm -rf {} +
[[ ! -d /run/systemd ]] || find /run/systemd -mindepth 1 -maxdepth 1 ! -name resolve -exec rm -rf {} +
rm -f /etc/hostname
