#!/usr/bin/bash
# Builds ArcOS's RPMs from copr/<name>/<name>.spec into copr/output/rpms, a dnf repo the
# image build consumes. Runs in a fedora:45 container. Packages are built in the order given
# (default: all of packages.txt), and each one can build-depend on the ones before it. A
# package whose current name-version-release is already in the repo is skipped.
#
# Usage: scripts/build-rpms.sh [--inside] [package...]
set -euo pipefail

if [[ "${1:-}" != --inside ]]; then
    root=$(cd "$(dirname "$0")/.." && pwd)
    mkdir -p "${root}/output/rpms" "${root}/output/sources"
    podman build -q -t localhost/arcos-rpm-builder -f "${root}/scripts/rpm-builder.Containerfile" "${root}/scripts" >/dev/null
    exec podman run --rm \
        -v "${root}:/copr:ro,z" \
        -v "${root}/output/rpms:/repo:z" \
        -v "${root}/output/sources:/sources:z" \
        -v arcos-rpm-dnf-cache:/var/cache/libdnf5 \
        localhost/arcos-rpm-builder /copr/scripts/build-rpms.sh --inside "$@"
fi
shift
source /copr/scripts/lib.sh

if [[ $# -eq 0 ]]; then
    mapfile -t packages < <(grep -v '^#' /copr/packages.txt)
    set -- "${packages[@]}"
fi

[[ -d /repo/repodata ]] || createrepo_c -q /repo
cat > /etc/yum.repos.d/arcos.repo <<'REPO'
[arcos]
name=ArcOS (local build)
baseurl=file:///repo
gpgcheck=0
metadata_expire=0
REPO
echo keepcache=True >> /etc/dnf/dnf.conf

for pkg in "$@"; do
    spec="/copr/${pkg}/${pkg}.spec"
    nvr=$(spec_nvr "${spec}")
    if [[ -e "/repo/SRPMS/${nvr}.src.rpm" ]]; then
        echo "== ${nvr}: already built"
        continue
    fi
    echo "== ${nvr}: building"
    fetch_sources "${spec}" /sources
    dnf5 -y -q makecache --repo=arcos
    dnf5 -y builddep --define "_sourcedir /sources" "${spec}"
    rpmbuild -ba \
        --define "_sourcedir /sources" \
        --define "_specdir /copr/${pkg}" \
        --define "_srcrpmdir /repo/SRPMS" \
        --define "_rpmdir /repo" \
        "${spec}"
    createrepo_c -q --update /repo
done
