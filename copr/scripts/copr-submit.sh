#!/usr/bin/bash
# Builds ArcOS's packages in the arcaneon/arcos COPR (run by .github/workflows/copr.yml).
# Goes through the packages in build order (default: all of packages.txt). A package whose
# current name-version-release has no succeeded build in the COPR's chroot yet gets its SRPM
# made here, with the same sources as a local build, and is submitted. The script waits for
# each build before going on, since later packages may build-depend on it. So a changed spec
# is rebuilt once its Version or Release changes, and every package once the chroot changes.
#
# Runs in the same fedora:45 container as build-rpms.sh. COPR credentials come from
# ${COPR_CONFIG:-~/.config/copr} (the file from https://copr.fedorainfracloud.org/api/).
#
# Usage: scripts/copr-submit.sh [--dry-run] [package...]
#   --dry-run  make the SRPMs of what would be submitted, but submit nothing (needs no
#              credentials); they land in output/srpms
set -euo pipefail

if [[ "${1:-}" != --inside ]]; then
    root=$(cd "$(dirname "$0")/.." && pwd)
    config=${COPR_CONFIG:-${HOME}/.config/copr}
    mounts=()
    [[ -f "${config}" ]] && mounts+=(-v "${config}:/root/.config/copr:ro,z")
    mkdir -p "${root}/output/sources" "${root}/output/srpms"
    podman build -q -t localhost/arcos-rpm-builder -f "${root}/scripts/rpm-builder.Containerfile" "${root}/scripts" >/dev/null
    exec podman run --rm \
        -e COPR_PROJECT \
        -v "${root}:/copr:ro,z" \
        -v "${root}/output/sources:/sources:z" \
        -v "${root}/output/srpms:/srpms:z" \
        "${mounts[@]}" \
        localhost/arcos-rpm-builder /copr/scripts/copr-submit.sh --inside "$@"
fi
shift
source /copr/scripts/lib.sh

project=${COPR_PROJECT:-arcaneon/arcos}
chroot=fedora-45-x86_64
dry_run=false
if [[ "${1:-}" == --dry-run ]]; then
    dry_run=true
    shift
fi
if [[ $# -eq 0 ]]; then
    mapfile -t packages < <(grep -v '^#' /copr/packages.txt)
    set -- "${packages[@]}"
fi

# Prints the [epoch:]version-release of a package's latest succeeded COPR build, or nothing
# when there is none or it wasn't built for ${chroot} (a build from before a Fedora release
# move). COPR leaves out the dist tag (.fc45).
copr_built() {
    curl -fsS --get "https://copr.fedorainfracloud.org/api_3/package" \
        --data-urlencode "ownername=${project%/*}" \
        --data-urlencode "projectname=${project#*/}" \
        --data-urlencode "packagename=$1" \
        --data-urlencode "with_latest_succeeded_build=True" 2>/dev/null |
        jq -r --arg chroot "${chroot}" '.builds.latest_succeeded |
            select(.chroots | index($chroot)) | .source_package.version // empty' || true
}

for pkg in "$@"; do
    spec="/copr/${pkg}/${pkg}.spec"
    name=$(rpmspec -q --srpm --qf '%{name}\n' "${spec}")
    nvr=$(spec_nvr "${spec}")
    evr=$(rpmspec -q --srpm --define 'dist %{nil}' --qf '%|EPOCH?{%{EPOCH}:}|%{VERSION}-%{RELEASE}\n' "${spec}")
    if [[ "$(copr_built "${name}")" == "${evr}" ]]; then
        echo "== ${nvr}: already in ${project}"
        continue
    fi
    echo "== ${nvr}: making SRPM"
    fetch_sources "${spec}" /sources
    rpmbuild -bs --define "_sourcedir /sources" --define "_srcrpmdir /srpms" "${spec}"
    if ${dry_run}; then
        echo "== ${nvr}: dry run, not submitted"
        continue
    fi
    echo "== ${nvr}: building in ${project}"
    copr-cli build --chroot "${chroot}" "${project}" "/srpms/${nvr}.src.rpm"
done
