#!/usr/bin/bash
# Build the arcos-rocm systemd-sysext EROFS image from Fedora's official ROCm packages
# (HIP and its compiler, rocBLAS, hipBLAS, OpenCL, rocminfo, rocm-smi).
set -xeuo pipefail

# shellcheck disable=SC1091
source /ctx/pack-sysext.sh

sysext_snapshot_before

dnf5 -y install --repo=fedora --repo=updates --setopt=install_weak_deps=False \
    rocm-hip-devel rocm-runtime-devel hipcc rocminfo rocm-smi \
    rocblas-devel hipblas-devel rocm-opencl

sysext_extract_delta

# Desktop sessions get HIPCC_LINK_FLAGS_APPEND directly from the sysext's /usr/lib/environment.d.
# Fedora's hipcc (7.2.1 in F45) emits "-L -lamdhip64" without this, dropping -lamdhip64.
install -d -m 0755 "${SYSEXT_ROOTFS}/usr/lib/environment.d"
cat > "${SYSEXT_ROOTFS}/usr/lib/environment.d/90-arcos-rocm.conf" <<'EOF'
HIPCC_LINK_FLAGS_APPEND=-lamdhip64
EOF

# systemd-sysext does not merge /etc, so materialize rocm-opencl's ICD registration via tmpfiles.d.
icd_file=/etc/OpenCL/vendors/amdocl64.icd
[[ -s "${icd_file}" ]] || { echo "expected ${icd_file} from rocm-opencl" >&2; exit 1; }
icd_content=$(tr -d '\r\n' < "${icd_file}")
install -d -m 0755 "${SYSEXT_ROOTFS}/usr/lib/tmpfiles.d"
cat > "${SYSEXT_ROOTFS}/usr/lib/tmpfiles.d/arcos-rocm.conf" <<EOF
# Register ROCm OpenCL ICD when arcos-rocm sysext is active.
d /etc/OpenCL 0755 root root -
d /etc/OpenCL/vendors 0755 root root -
f+ /etc/OpenCL/vendors/amdocl64.icd 0644 root root - ${icd_content}\n
EOF

test -x "${SYSEXT_ROOTFS}/usr/bin/hipcc"
test -x "${SYSEXT_ROOTFS}/usr/bin/rocminfo"

sysext_validate_and_pack rocm "/usr/bin/hipcc"
