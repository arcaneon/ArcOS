#!/usr/bin/bash
# CI (.github/workflows/arcos.yml): decides whether an image variant needs a new build.
#
# An image's inputs are this directory, the arcaneon/arcos COPR repo and the base image.
# Their fingerprint is stored as a label on every published image, and a build is needed
# when the current fingerprint differs from the published image's (or ARCOS_FORCE=true).
#
# A build is also needed when Fedora has security fixes the published image doesn't have
# (scripts/security-updates.py). That check reads the image's package list from its
# dev.arcaneon.arcos.packages label (gzip and base64, written by the Rechunk step in build.yml),
# which `skopeo inspect --config` fetches without the image's layers. An image without the label
# (built before it existed) is rebuilt.
#
# Writes to $GITHUB_OUTPUT (stdout outside CI):
#   base    the base image pinned to its current digest, for the build
#   inputs  the fingerprint, for the image label
#   build   true or false
#
# Usage: scripts/ci-inputs.sh VARIANT
set -euo pipefail

variant=$1
image=docker://ghcr.io/arcaneon/${variant}:latest
label=dev.arcaneon.arcos.inputs
scripts=$(realpath "$(dirname "$0")")
base=$("${scripts}/base-image.sh" "${variant}")

digest=$(skopeo inspect --format '{{.Digest}}' "docker://${base}")
copr_repo=$(curl -fsSL https://download.copr.fedorainfracloud.org/results/arcaneon/arcos/fedora-45-x86_64/repodata/repomd.xml | sha256sum)
tree=$(git rev-parse HEAD:arcos)
inputs=$(printf '%s\n' "${base}@${digest}" "${copr_repo}" "${tree}" | sha256sum | cut -d' ' -f1)
published=$(skopeo inspect --format "{{index .Labels \"${label}\"}}" "${image}" 2>/dev/null || true)

# Writes the published image's package list to a file and prints its path, or fails when the
# image has no (or an empty) list.
published_packages() {
    local encoded file
    encoded=$(skopeo inspect --config "${image}" |
        jq -r '.config.Labels["dev.arcaneon.arcos.packages"] // empty')
    [[ -n "${encoded}" ]] || return 1
    file=$(mktemp)
    base64 -d <<<"${encoded}" | gunzip > "${file}" || return 1
    [[ -s "${file}" ]] || return 1
    echo "${file}"
}

# Prints the Fedora security fixes missing from a package list, one package per line.
security_fixes() {
    podman run --rm --pull=newer \
        --volume "$1:/run/packages.txt:ro,z" \
        --volume "${scripts}/security-updates.py:/run/security-updates.py:ro,z" \
        registry.fedoraproject.org/fedora:45 \
        sh -c 'dnf5 -q -y install python3-rpm > /dev/null && python3 /run/security-updates.py /run/packages.txt'
}

build=false
if [[ "${ARCOS_FORCE:-}" == true ]]; then
    echo "build forced"
    build=true
elif [[ "${inputs}" != "${published}" ]]; then
    echo "inputs changed since the published image (${published:-none})"
    build=true
elif ! packages=$(published_packages); then
    echo "no package list for the published image, building one that has it"
    build=true
else
    fixes=$(security_fixes "${packages}")
    if [[ -n "${fixes}" ]]; then
        echo "Fedora security fixes the published image doesn't have:"
        echo "${fixes}"
        build=true
    else
        echo "nothing changed since the published image, and it has every Fedora security fix"
    fi
fi

printf 'base=%s\ninputs=%s\nbuild=%s\n' "${base}@${digest}" "${inputs}" "${build}" >> "${GITHUB_OUTPUT:-/dev/stdout}"
