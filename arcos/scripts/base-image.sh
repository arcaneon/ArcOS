#!/usr/bin/bash
# Prints an image variant's base image (used by CI, and by the Justfile for arcos).
# arcos builds from Fedora's daily base-atomic:45; arcos-nvidia and arcos-rocm build on top of
# the published arcos image.
#
# Usage: scripts/base-image.sh arcos|arcos-nvidia|arcos-rocm
case "${1:-}" in
arcos) echo quay.io/fedora-ostree-desktops/base-atomic:45 ;;
arcos-nvidia | arcos-rocm) echo ghcr.io/arcaneon/arcos:45 ;;
*) echo "variant must be arcos, arcos-nvidia or arcos-rocm, got '${1:-}'" >&2; exit 1 ;;
esac
