#!/usr/bin/bash
# Prints an image variant's base image (used by CI, and by the Justfile for arcos and
# arcos-nvidia). CI checks the tag's current digest every 6 hours and builds from it, so base
# updates reach ArcOS within hours. arcos-rocm is built on top of the published arcos image.
#
# Usage: scripts/base-image.sh arcos|arcos-nvidia|arcos-rocm
case "${1:-}" in
arcos) echo ghcr.io/ublue-os/base-main:44 ;;
arcos-nvidia) echo ghcr.io/ublue-os/base-nvidia:44 ;;
arcos-rocm) echo ghcr.io/arcaneon/arcos:44 ;;
*) echo "variant must be arcos, arcos-nvidia or arcos-rocm, got '${1:-}'" >&2; exit 1 ;;
esac
