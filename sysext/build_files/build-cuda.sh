#!/usr/bin/bash
# Build the arcos-cuda systemd-sysext EROFS image from NVIDIA's official cuda-rhel10 repo
# (CUDA compiler, dev libraries, CLI tools, NVML headers, and cuDNN 9; no NVIDIA kernel/driver
# packages and no ~2.7 GiB nsight GUI profilers).
set -xeuo pipefail

# shellcheck disable=SC1091
source /ctx/pack-sysext.sh

sysext_snapshot_before

# Official NVIDIA CUDA repo (gpgcheck=1).
dnf5 -y config-manager addrepo \
    --from-repofile=https://developer.download.nvidia.com/compute/cuda/repos/rhel10/x86_64/cuda-rhel10.repo

cuda_ver=$(dnf5 -q repoquery --repo=cuda-rhel10-x86_64 --latest-limit=1 --qf '%{version}\n' cuda-toolkit | awk -F. '{print $1"-"$2}')
cuda_major=${cuda_ver%%-*}
[[ -n "${cuda_ver}" && -n "${cuda_major}" ]] || { echo "failed to resolve CUDA version" >&2; exit 1; }

# /usr/local -> ../var/usrlocal is dangling on bootc images until created.
mkdir -p /var/usrlocal
dnf5 -y install --setopt=install_weak_deps=False \
    --exclude='kmod-nvidia*,nvidia-driver*,nvidia-kmod*,libnvidia*,nvidia-open*' \
    "cuda-compiler-${cuda_ver}" \
    "cuda-libraries-devel-${cuda_ver}" \
    "cuda-command-line-tools-${cuda_ver}" \
    "cuda-nvml-devel-${cuda_ver}" \
    "libcudnn9-devel-cuda-${cuda_major}"

# Extract all /usr delta files (libcudnn9, pkgconfig, licenses, etc.), excluding /usr/local
# so the sysext never shadows the host's /usr/local -> ../var/usrlocal symlink.
sysext_extract_delta '^local(/|$)'

# Resolve any /etc/alternatives/* symlinks BEFORE moving /var/usrlocal/cuda-* out of the builder.
sysext_resolve_alternatives

# Relocate CUDA toolkit tree into /usr/lib/cuda-X.Y with /usr/lib/cuda -> cuda-X.Y.
cuda_dir=$(readlink -f /var/usrlocal/cuda)
[[ -d "${cuda_dir}" && ! -L "${cuda_dir}" ]] || {
    echo "expected real directory behind /var/usrlocal/cuda, got '${cuda_dir}'" >&2
    exit 1
}
cuda_name=$(basename "${cuda_dir}")
mkdir -p "${SYSEXT_ROOTFS}/usr/lib"
mv "${cuda_dir}" "${SYSEXT_ROOTFS}/usr/lib/${cuda_name}"
ln -sfn "${cuda_name}" "${SYSEXT_ROOTFS}/usr/lib/cuda"

# Rewrite any pkg-config files pointing at /usr/local/cuda* to /usr/lib/cuda*.
if [[ -d "${SYSEXT_ROOTFS}/usr/lib64/pkgconfig" ]]; then
    find "${SYSEXT_ROOTFS}/usr/lib64/pkgconfig" -type f -name '*.pc' \
        -exec sed -i 's|/usr/local/cuda|/usr/lib/cuda|g' {} +
fi

# Expose /usr/local/cuda -> /usr/lib/cuda via /var/usrlocal (which /usr/local symlinks to on
# Fedora Atomic / bootc), creating /var/usrlocal first so tmpfiles ordering never races.
install -d -m 0755 "${SYSEXT_ROOTFS}/usr/lib/tmpfiles.d"
cat > "${SYSEXT_ROOTFS}/usr/lib/tmpfiles.d/arcos-cuda.conf" <<'EOF'
# Symlink /usr/local/cuda -> /usr/lib/cuda for tools expecting NVIDIA's default install path.
d /var/usrlocal 0755 root root -
L+ /var/usrlocal/cuda - - - - /usr/lib/cuda
EOF

test -x "${SYSEXT_ROOTFS}/usr/lib/cuda/bin/nvcc"
test -e "${SYSEXT_ROOTFS}/usr/lib64/libcudnn.so"

sysext_validate_and_pack cuda "/usr/lib/${cuda_name}/bin/nvcc"
