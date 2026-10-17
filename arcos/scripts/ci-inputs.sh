#!/usr/bin/bash
# CI (.github/workflows/arcos.yml): decides whether an image variant needs a new build.
#
# An image's inputs are this directory, the arcaneon/arcos COPR repo and the base image.
# Their fingerprint is stored as a label on every published image, and a build is needed
# when the current fingerprint differs from the published image's (or ARCOS_FORCE=true).
#
# Writes to $GITHUB_OUTPUT (stdout outside CI):
#   base    the base image pinned to its current digest, for the build
#   inputs  the fingerprint, for the image label
#   build   true or false
#
# Usage: scripts/ci-inputs.sh VARIANT
set -euo pipefail

variant=$1
label=dev.arcaneon.arcos.inputs
base=$("$(dirname "$0")/base-image.sh" "${variant}")

digest=$(skopeo inspect --format '{{.Digest}}' "docker://${base}")
copr_repo=$(curl -fsSL https://download.copr.fedorainfracloud.org/results/arcaneon/arcos/fedora-44-x86_64/repodata/repomd.xml | sha256sum)
tree=$(git rev-parse HEAD:arcos)
inputs=$(printf '%s\n' "${base}@${digest}" "${copr_repo}" "${tree}" | sha256sum | cut -d' ' -f1)
published=$(skopeo inspect --format "{{index .Labels \"${label}\"}}" "docker://ghcr.io/arcaneon/${variant}:latest" 2>/dev/null || true)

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

printf 'base=%s\ninputs=%s\nbuild=%s\n' "${base}@${digest}" "${inputs}" "${build}" >> "${GITHUB_OUTPUT:-/dev/stdout}"
