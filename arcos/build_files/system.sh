#!/usr/bin/bash
# System configuration: overlay files, services, final checks.
set -xeuo pipefail

cp -avf /ctx/system_files/. /
if [[ "${VARIANT}" == arcos-nvidia ]]; then
    cp -avf /ctx/system_files_nvidia/. /
fi

# Direct login: greetd owns VT1 (see greetd.service.d/arcos.conf).
systemctl disable getty@tty1.service
systemctl enable greetd.service
semodule -i /usr/share/selinux/packages/arcos/arcos-greetd.cil

# Flathub is the only Flatpak remote (arcos-flathub.service replaces uBlue's unit).
systemctl mask flatpak-add-fedora-repos.service
systemctl enable arcos-flathub.service
# Flatpaks that come with ArcOS (usr/share/flatpak/preinstall.d), installed once online.
systemctl enable arcos-flatpak-preinstall.service

# Space as Ctrl when held (/etc/keyd/default.conf).
systemctl enable keyd.service

# Tailscale VPN daemon; `tailscale up` joins the tailnet.
systemctl enable tailscaled.service

# Session services for every user: the polkit password dialog and the update notification.
systemctl --global enable hyprpolkitagent.service
systemctl --global enable arcos-update-notify.path

# The NVIDIA kmod must match the driver userspace exactly.
if [[ "${VARIANT}" == arcos-nvidia ]]; then
    kmod_version=$(rpm -q --qf '%{VERSION}' kmod-nvidia)
    driver_version=$(rpm -q --qf '%{VERSION}' nvidia-driver)
    [[ "${kmod_version}" == "${driver_version}" ]] || { echo "kmod-nvidia ${kmod_version} != nvidia-driver ${driver_version}" >&2; exit 1; }
fi

# Build leftovers: dnf state and runtime-only directories don't belong in the image.
dnf5 clean all
rm -rf /tmp/* /var/tmp/* /var/lib/dnf/repos /run/dnf /run/selinux-policy
