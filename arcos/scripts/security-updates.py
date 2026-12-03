#!/usr/bin/python3
"""Prints the Fedora security fixes an image doesn't have yet, one package per line.

CI runs this in a Fedora container (scripts/security-updates.sh), with an image's package list:
lines of `name.arch epoch:version-release`, saved by CI with every published image. A package
misses a fix when a Fedora security advisory ships a newer build of it. The kernel and the
NVIDIA driver are skipped, as build_files/packages.sh doesn't upgrade them.

ADVISORIES holds the builds the advisories ship, in the package list's format. If the file
doesn't exist, they are read from Fedora's updates repo and saved there, so that a later run
checks another package list against the same advisories.

HELD is this script's output for the image's own build: the fixes that were out when the build
started and that it still didn't get, because dnf couldn't install them (scripts/ci-inputs.sh).
Another build wouldn't get them either, so they are left out here (and named on stderr) until an
advisory ships a newer build of the package.

Usage: security-updates.py PACKAGES ADVISORIES [HELD]
"""

import os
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


packages_file, advisories_file, *held_file = sys.argv[1:]

with open(packages_file) as f:
    installed = dict(line.split() for line in f if line.strip())
if not installed:
    sys.exit(f"{packages_file}: no packages")

if not os.path.exists(advisories_file):
    advisory_builds = subprocess.run(
        ["dnf5", "-q", "repoquery", "--repo=updates", "--security", f"--exclude={EXCLUDE}",
         "--queryformat=%{name}.%{arch} %{epoch}:%{version}-%{release}\n"],
        check=True, capture_output=True, text=True,
    ).stdout
    with open(advisories_file, "w") as f:
        f.write(advisory_builds)

fixed = {}
with open(advisories_file) as f:
    for line in f:
        package, version = line.split()
        if package in installed and (package not in fixed or newer(version, fixed[package])):
            fixed[package] = version

# Lines of this script's output: package, installed build, "->", the build with the fix.
held = {}
if held_file:
    with open(held_file[0]) as f:
        for line in f:
            if line.strip():
                package, *_, version = line.split()
                held[package] = version

for package, version in sorted(fixed.items()):
    if not newer(version, installed[package]):
        continue
    fix = f"{package} {installed[package]} -> {version}"
    if package in held and not newer(version, held[package]):
        print(f"the published image's build couldn't install: {fix}", file=sys.stderr)
    else:
        print(fix)
