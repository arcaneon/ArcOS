#!/usr/bin/bash
# Base package set: removals, system utilities, developer toolchain, and VM tooling.
# This is its own build step so the toolchain layer stays cached while the desktop changes.
set -xeuo pipefail

kernel_before=$(rpm -q kernel-core)

# No toolbox workflow on ArcOS.
dnf5 -y remove toolbox

# System utilities, controller udev rules (for Flatpak Steam/gamepads), and CJK fonts that
# Fedora's base-atomic omits.
dnf5 -y install \
    just flatpak-spawn fuse vim-enhanced libva-utils steam-devices google-noto-sans-cjk-fonts

# Compilers, and the -devel libraries GPUI and Smithay need. Toolchains (rustup, mise, pnpm,
# Homebrew) are installed per user in $HOME.
dnf5 -y install \
    gcc gcc-c++ clang cmake make pkgconf git \
    alsa-lib-devel fontconfig-devel freetype-devel glib2-devel libdisplay-info-devel \
    libdrm-devel libinput-devel libseat-devel libva-devel libxcb-devel libxkbcommon-devel \
    libxkbcommon-x11-devel libzstd-devel mesa-libgbm-devel openssl-devel pixman-devel \
    sqlite-devel systemd-devel vulkan-loader-devel wayland-devel wayland-protocols-devel

# What AI coding agents' sandboxes need, so they work without setup (SECURITY.md DV-4): Claude
# Code's uses bubblewrap and socat, Codex's bubblewrap.
dnf5 -y install bubblewrap socat

# VM testing of ArcOS images, on ArcOS itself (`just arcos::vm-disk`, `just arcos::run-vm`):
# QEMU with the virgl display Hyprland needs, UEFI firmware (also with Secure Boot), a
# software TPM, and bcvk, which installs an image onto a VM disk.
dnf5 -y install --setopt=install_weak_deps=False \
    qemu-system-x86-core qemu-img qemu-ui-egl-headless qemu-device-display-virtio-vga-gl \
    edk2-ovmf swtpm bcvk

# Nothing here may change the base kernel.
[[ "$(rpm -q kernel-core)" == "${kernel_before}" ]] || { echo "kernel changed during build" >&2; exit 1; }
