#!/usr/bin/bash
# CI (.github/workflows/arcos.yml): decides whether an image variant needs a new build.
#
# An image's inputs are this directory, the arcaneon/arcos COPR repo and the base image.
# Their fingerprint is stored as a label on every published image, and a build is needed
# when the current fingerprint differs from the published image's (or ARCOS_FORCE=true).
#
# A build is also needed when Fedora has security fixes the published image doesn't have
# (scripts/security-updates.py). That check reads the image's package list from its
# dev.arcaneon.arcos.packages label (gzip and base64, written by the Build and Rechunk steps in
# build.yml), which `skopeo inspect --config` fetches without the image's layers. An image
# without the label (built before it existed) is rebuilt.
#
# A build doesn't get every fix: dnf skips an update that something installed from another repo
# can't work with (in November 2026 openapv-libs, whose old version the base image's ffmpeg
# needed), and arcos-rocm gets arcos's packages as published. Such a fix is missing again right
# after the build, and the check would rebuild the image on every run. So the Build step runs
# the check once more, on the image it built and with the advisories saved here, before the
# build. What that finds is the image's dev.arcaneon.arcos.held-fixes label (gzip and base64),
# and those fixes don't count here. A fix that came out during the build isn't among them, and
# the next run builds for it.
#
# Writes to $GITHUB_OUTPUT (stdout outside CI):
#   base    the base image pinned to its current digest, for the build
#   inputs  the fingerprint, for the image label
#   build   true or false
#
# And leaves in $RUNNER_TEMP/security-updates (a new temporary directory outside CI) the files of
# the check: published-packages, published-held, and advisories for the Build step.
#
# Usage: scripts/ci-inputs.sh VARIANT
set -euo pipefail

variant=$1
image=docker://ghcr.io/arcaneon/${variant}:latest
scripts=$(realpath "$(dirname "$0")")
base=$("${scripts}/base-image.sh" "${variant}")

digest=$(skopeo inspect --format '{{.Digest}}' "docker://${base}")
copr_repo=$(curl -fsSL https://download.copr.fedorainfracloud.org/results/arcaneon/arcos/fedora-45-x86_64/repodata/repomd.xml | sha256sum)
tree=$(git rev-parse HEAD:arcos)
inputs=$(printf '%s\n' "${base}@${digest}" "${copr_repo}" "${tree}" | sha256sum | cut -d' ' -f1)

# The published image's config, which has its labels. Empty when no image is published yet.
config=$(skopeo inspect --config "${image}" 2>/dev/null || true)

# Prints one of the published image's dev.arcaneon.arcos labels, or nothing if it isn't there.
label() {
    jq -r --arg label "dev.arcaneon.arcos.$1" '.config.Labels[$label] // empty' <<<"${config}"
}

# Writes a list from a label (gzip and base64) to a file in ${work}. The file is empty when the
# image has no such label, or one that doesn't decode.
list() {
    base64 -d <<<"$(label "$1")" 2>/dev/null | gunzip > "${work}/$2" 2>/dev/null || : > "${work}/$2"
}

published=$(label inputs)
work=${RUNNER_TEMP:-$(mktemp -d)}/security-updates
mkdir -p "${work}"
rm -f "${work}/advisories"
list packages published-packages
list held-fixes published-held

# The Fedora security fixes the published image doesn't have, one package per line. Also checked
# when the build is certain already, as this saves the advisories for the Build step.
fixes=
if [[ -s "${work}/published-packages" ]]; then
    fixes=$("${scripts}/security-updates.sh" "${work}" published-packages advisories published-held)
fi

build=false
if [[ "${ARCOS_FORCE:-}" == true ]]; then
    echo "build forced"
    build=true
elif [[ "${inputs}" != "${published}" ]]; then
    echo "inputs changed since the published image (${published:-none})"
    build=true
elif [[ ! -s "${work}/published-packages" ]]; then
    echo "no package list for the published image, building one that has it"
    build=true
elif [[ -n "${fixes}" ]]; then
    echo "Fedora security fixes the published image doesn't have:"
    echo "${fixes}"
    build=true
else
    echo "nothing changed since the published image, and it has every Fedora security fix a build can install"
fi

printf 'base=%s\ninputs=%s\nbuild=%s\n' "${base}@${digest}" "${inputs}" "${build}" >> "${GITHUB_OUTPUT:-/dev/stdout}"
