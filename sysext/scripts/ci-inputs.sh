#!/usr/bin/bash
# CI (.github/workflows/sysext.yml): decides whether a compute sysext (`cuda` or `rocm`)
# needs a new build.
#
# Inputs:
#   - `sysext/` git tree
#   - Fedora release (`45`)
#   - Upstream toolkit versions:
#       cuda: NVIDIA cuda-rhel10 repo repomd.xml digest
#       rocm: resolved NEVRAs of Fedora 45 ROCm packages (via base arcos image repoquery)
#
# Writes to $GITHUB_OUTPUT (stdout outside CI):
#   base    ghcr.io/arcaneon/arcos:45 pinned by digest
#   inputs  fingerprint stored as dev.arcaneon.arcos.inputs label
#   build   true or false
#
# Usage: sysext/scripts/ci-inputs.sh cuda|rocm
set -euo pipefail

ext=${1:-}
case "${ext}" in
cuda | rocm) ;;
*) echo "extension must be cuda or rocm, got '${ext}'" >&2; exit 1 ;;
esac

base_repo=ghcr.io/arcaneon/arcos:45
base_digest=$(skopeo inspect --format '{{.Digest}}' "docker://${base_repo}")
base="${base_repo}@${base_digest}"
image="docker://ghcr.io/arcaneon/sysext-${ext}:45"

if [[ "${ext}" == cuda ]]; then
    upstream=$(curl -fsSL https://developer.download.nvidia.com/compute/cuda/repos/rhel10/x86_64/repodata/repomd.xml | sha256sum)
else
    # Verify the base arcos image before resolving the full ROCm transaction set inside it.
    cosign verify --key arcos/system_files/etc/pki/containers/arcos.pub "${base}" > /dev/null
    upstream=$(podman run --rm "${base}" bash -euo pipefail -c '
        dnf5 -q install --assumeno --repo=fedora --repo=updates --setopt=install_weak_deps=False \
            rocm-hip-devel rocm-runtime-devel hipcc rocminfo rocm-smi \
            rocblas-devel hipblas-devel rocm-opencl 2>&1 || true
    ' | awk '/^ /{print $1, $2, $3}' | sort -u | sha256sum)
fi

tree=$(git rev-parse HEAD:sysext)
inputs=$(printf '%s\n' "45" "${upstream}" "${tree}" | sha256sum | cut -d' ' -f1)

config=$(skopeo inspect --config "${image}" 2>/dev/null || true)
published=$(jq -r '.config.Labels["dev.arcaneon.arcos.inputs"] // empty' <<<"${config}")

build=false
if [[ "${ARCOS_FORCE:-}" == true ]]; then
    echo "build forced"
    build=true
elif [[ "${inputs}" != "${published}" ]]; then
    echo "inputs changed since the published sysext (${published:-none})"
    build=true
else
    echo "nothing changed since the published sysext"
fi

printf 'base=%s\ninputs=%s\nbuild=%s\n' \
    "${base}" "${inputs}" "${build}" >> "${GITHUB_OUTPUT:-/dev/stdout}"
