#!/usr/bin/python3
"""Prints the Fedora security fixes an image doesn't have yet, one package per line.

CI (scripts/ci-inputs.sh) runs this in a Fedora container, with the published image's package
list: lines of `name.arch epoch:version-release`, saved by CI with every published image. A
package misses a fix when a Fedora security advisory ships a newer build of it. The kernel and
the NVIDIA driver are skipped, as build_files/packages.sh doesn't upgrade them.

Usage: security-updates.py PACKAGES
"""

import subprocess
import sys

import rpm

EXCLUDE = "kernel*,kmod-nvidia*,nvidia-driver*,nvidia-kmod*,libnvidia*"


def evr(text):
    epoch, _, version_release = text.partition(":")
    version, _, release = version_release.rpartition("-")
    return epoch, version, release


def newer(a, b):
    return rpm.labelCompare(evr(a), evr(b)) > 0


with open(sys.argv[1]) as f:
    installed = dict(line.split() for line in f if line.strip())
if not installed:
    sys.exit(f"{sys.argv[1]}: no packages")

advisory_builds = subprocess.run(
    ["dnf5", "-q", "repoquery", "--repo=updates", "--security", f"--exclude={EXCLUDE}",
     "--queryformat=%{name}.%{arch} %{epoch}:%{version}-%{release}\n"],
    check=True, capture_output=True, text=True,
).stdout

fixed = {}
for line in advisory_builds.splitlines():
    package, version = line.split()
    if package in installed and (package not in fixed or newer(version, fixed[package])):
        fixed[package] = version

for package, version in sorted(fixed.items()):
    if newer(version, installed[package]):
        print(f"{package} {installed[package]} -> {version}")
