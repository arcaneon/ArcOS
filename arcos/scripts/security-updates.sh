#!/usr/bin/bash
# Runs security-updates.py in a Fedora container, which has what the script needs: dnf5 with
# Fedora's repos, and python3-rpm to compare versions. The script's files are in DIR, and are
# given by their names there.
#
# Usage: scripts/security-updates.sh DIR PACKAGES ADVISORIES [HELD]
set -euo pipefail

scripts=$(realpath "$(dirname "$0")")
dir=$(realpath "$1")
shift

podman run --rm --pull=newer \
    --volume "${dir}:/run/security-updates:z" --workdir /run/security-updates \
    --volume "${scripts}/security-updates.py:/run/security-updates.py:ro,z" \
    registry.fedoraproject.org/fedora:45 \
    sh -c 'dnf5 -q -y install python3-rpm > /dev/null && exec python3 /run/security-updates.py "$@"' sh "$@"
