#!/usr/bin/bash
# AMD GPU compute for arcos-rocm: ROCm from Fedora's own packages (HIP and its compiler, rocBLAS,
# hipBLAS, OpenCL, rocminfo, rocm-smi). Userspace only: the amdgpu kernel driver is part of the
# kernel, and systemd already gives users /dev/kfd. Fedora's rocm-rpm-macros list the GPUs it
# builds for.
set -xeuo pipefail

kernel_before=$(rpm -q kernel-core)

# Only Fedora's repos, no weak dependencies.
dnf5 -y install --repo=fedora --repo=updates --setopt=install_weak_deps=False \
    rocm-hip-devel rocm-runtime-devel hipcc rocminfo rocm-smi \
    rocblas-devel hipblas-devel rocm-opencl

# ROCm's environment (system_files_rocm): hipcc's link fix.
cp -avf /ctx/system_files_rocm/. /

# arcos's kernel stays as it is; nothing here may change it.
[[ "$(rpm -q kernel-core)" == "${kernel_before}" ]] || { echo "kernel changed during build" >&2; exit 1; }

# Build leftovers, as in system.sh: dnf state, /run except what podman mounts, and /etc/hostname
# (which arcos images built before system.sh removed it still have).
dnf5 clean all
rm -rf /var/lib/dnf/repos
find /tmp /var/tmp -mindepth 1 -maxdepth 1 -exec rm -rf {} +
find /run -mindepth 1 -maxdepth 1 ! -name .containerenv ! -name secrets ! -name systemd -exec rm -rf {} +
[[ ! -d /run/systemd ]] || find /run/systemd -mindepth 1 -maxdepth 1 ! -name resolve -exec rm -rf {} +
rm -f /etc/hostname
