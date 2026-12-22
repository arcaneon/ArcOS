#!/usr/bin/bash
# CI (.github/workflows/arcos.yml): decides whether an image variant needs a new build.
#
# An image's inputs are this directory, the arcaneon/arcos COPR repo, the base image, and (for
# arcos-nvidia) uBlue's akmods-nvidia-open image. Their fingerprint is stored as a label on every
# published image, and a build is needed when the current fingerprint differs from the published
# image's (or ARCOS_FORCE=true).
#
# Writes to $GITHUB_OUTPUT (stdout outside CI):
#   base    the base image pinned to its current digest, for the build
#   akmods  the akmods-nvidia-open image pinned by digest (arcos-nvidia) or "scratch"
#   inputs  the fingerprint, for the image label
#   build   true or false
#
# Usage: scripts/ci-inputs.sh VARIANT
set -euo pipefail

variant=$1
image=docker://ghcr.io/arcaneon/${variant}:latest
scripts=$(realpath "$(dirname "$0")")
base=$("${scripts}/base-image.sh" "${variant}")

digest=$(skopeo inspect --format '{{.Digest}}' "docker://${base}")

akmods=scratch
if [[ "${variant}" == arcos-nvidia ]]; then
    akmods_repo=ghcr.io/ublue-os/akmods-nvidia-open:main-45
    akmods_digest=$(skopeo inspect --format '{{.Digest}}' "docker://${akmods_repo}")
    akmods="${akmods_repo}@${akmods_digest}"
fi

copr_repo=$(curl -fsSL https://download.copr.fedorainfracloud.org/results/arcaneon/arcos/fedora-45-x86_64/repodata/repomd.xml | sha256sum)
tree=$(git rev-parse HEAD:arcos)
inputs=$(printf '%s\n' "${base}@${digest}" "${akmods}" "${copr_repo}" "${tree}" | sha256sum | cut -d' ' -f1)

# The published image's config, which has its labels. Empty when no image is published yet.
config=$(skopeo inspect --config "${image}" 2>/dev/null || true)
published=$(jq -r '.config.Labels["dev.arcaneon.arcos.inputs"] // empty' <<<"${config}")

build=false
if [[ "${ARCOS_FORCE:-}" == true ]]; then
    echo "build forced"
    build=true
elif [[ "${inputs}" != "${published}" ]]; then
    echo "inputs changed since the published image (${published:-none})"
    build=true
else
    echo "nothing changed since the published image"
fi

printf 'base=%s\nakmods=%s\ninputs=%s\nbuild=%s\n' \
    "${base}@${digest}" "${akmods}" "${inputs}" "${build}" >> "${GITHUB_OUTPUT:-/dev/stdout}"
