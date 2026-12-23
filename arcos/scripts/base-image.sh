#!/usr/bin/bash
# Prints an image variant's base image (used by CI, and by the Justfile for arcos).
# arcos builds from Fedora's daily base-atomic:45; arcos-nvidia builds on top of the published
# arcos image.
#
# Usage: scripts/base-image.sh arcos|arcos-nvidia
case "${1:-}" in
arcos) echo quay.io/fedora-ostree-desktops/base-atomic:45 ;;
arcos-nvidia) echo ghcr.io/arcaneon/arcos:45 ;;
*) echo "variant must be arcos or arcos-nvidia, got '${1:-}'" >&2; exit 1 ;;
esac
