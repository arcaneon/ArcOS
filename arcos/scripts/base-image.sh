#!/usr/bin/bash
# Prints an image variant's base image (used by the Justfile and CI). CI checks the tag's
# current digest every 6 hours and builds from it, so base updates reach ArcOS within hours.
#
# Usage: scripts/base-image.sh arcos|arcos-nvidia
case "${1:-}" in
arcos) echo ghcr.io/ublue-os/base-main:44 ;;
arcos-nvidia) echo ghcr.io/ublue-os/base-nvidia:44 ;;
*) echo "variant must be arcos or arcos-nvidia, got '${1:-}'" >&2; exit 1 ;;
esac
