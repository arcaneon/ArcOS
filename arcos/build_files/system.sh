#!/usr/bin/bash
# System configuration: overlay files, services, final checks.
set -xeuo pipefail

cp -avf /ctx/system_files/. /
if [[ "${VARIANT}" == arcos-nvidia ]]; then
    cp -avf /ctx/system_files_nvidia/. /
fi

# Updates must carry ArcOS's signature (SECURITY.md SC-1). Add a rule for ghcr.io/arcaneon to the
# base's policy.json, keeping uBlue's rules. Every etc/pki/containers/arcos*.pub is accepted, so a
# backup key only needs its file added. bootc and rpm-ostree apply this policy to every pull.
keys=(/etc/pki/containers/arcos*.pub)
[[ -f "${keys[0]}" ]] || { echo "no ArcOS signing key in /etc/pki/containers" >&2; exit 1; }
jq '.transports.docker["ghcr.io/arcaneon"] = [{
        type: "sigstoreSigned",
        keyPaths: $ARGS.positional,
        signedIdentity: { type: "matchRepository" }
    }]' /etc/containers/policy.json --args "${keys[@]}" > /etc/containers/policy.json.new
mv /etc/containers/policy.json.new /etc/containers/policy.json
# `bootc switch --enforce-container-sigpolicy` (the installer) refuses a policy that accepts
# anything by default.
jq -e '.default[0].type == "reject"' /etc/containers/policy.json

# Nothing listens on the network by default (SECURITY.md NW-1, NW-2); `ujust enable-ssh` turns
# SSH on, key-only (etc/ssh/sshd_config.d/30-arcos.conf). The first boot applies presets, and
# Fedora's enable sshd, so ArcOS's preset (40-arcos.preset) disables it as well.
systemctl disable sshd.service
# The arcos zone (usr/lib/firewalld/zones/arcos.xml) lets in mDNS and DHCPv6 replies only.
sed -i 's/^DefaultZone=.*/DefaultZone=arcos/' /etc/firewalld/firewalld.conf
grep -qx 'DefaultZone=arcos' /etc/firewalld/firewalld.conf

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
systemctl --global enable arcos-update-notify.path arcos-update-notify.service

# The standard home folders (Documents, Downloads, Music, ...). xdg-user-dirs creates them at a
# user's first login; Fedora's preset enables its service. Files (Nautilus) lists only bookmarks
# in its sidebar, and xdg-user-dirs-gtk's helper bookmarks the folders for a user who has no
# bookmarks yet. Only GNOME's session starts the helper, so here every session does. It also
# offers to rename the folders after a language change.
systemctl --global add-wants graphical-session.target user-dirs-update-gtk.service

# Secure Boot (docs/security/secure-boot.md). fwupd fetches LVFS metadata daily, so firmware
# trust-list updates (Microsoft's 2023 CAs, dbx revocations) are offered (SB-5).
systemctl enable fwupd-refresh.timer
# Every kernel module must be signed by a key the boot chain trusts (SB-1): Fedora's, or uBlue's,
# which signs the NVIDIA modules and is enrolled as a MOK. With Secure Boot on, the kernel
# refuses any other module. Not traced: it's one line per module.
{ set +x; } 2>/dev/null
untrusted=$(find /usr/lib/modules -name '*.ko*' | while read -r module; do
    case "$(modinfo -F signer "${module}")" in
    "Fedora kernel signing key" | "ublue kernel") ;;
    *) echo "${module}" ;;
    esac
done)
set -x
[[ -z "${untrusted}" ]] || { echo "kernel modules Secure Boot would refuse:" >&2; echo "${untrusted}" >&2; exit 1; }

# The NVIDIA kmod must match the driver userspace exactly.
if [[ "${VARIANT}" == arcos-nvidia ]]; then
    kmod_version=$(rpm -q --qf '%{VERSION}' kmod-nvidia)
    driver_version=$(rpm -q --qf '%{VERSION}' nvidia-driver)
    [[ "${kmod_version}" == "${driver_version}" ]] || { echo "kmod-nvidia ${kmod_version} != nvidia-driver ${driver_version}" >&2; exit 1; }
fi

# Build leftovers: dnf state and runtime-only directories don't belong in the image. Package
# scripts (packages.sh's Fedora upgrade runs them) leave directories in /run, such as
# /run/hplip; all of /run goes, except what podman mounts into every build step. In /run/systemd
# that is resolve, for resolv.conf: a systemd upgrade creates the rest there, the directories a
# booted system has (/run/systemd/machines, /run/systemd/netif), and the hidden ones in /tmp
# (/tmp/.X11-unix).
#
# Package scripts that run vim or read dconf settings also leave root a home directory
# (/var/roothome, with .viminfo and .cache/dconf). The base image has none.
dnf5 clean all
rm -rf /var/lib/dnf/repos /var/roothome
find /tmp /var/tmp -mindepth 1 -maxdepth 1 -exec rm -rf {} +
find /run -mindepth 1 -maxdepth 1 ! -name .containerenv ! -name secrets ! -name systemd -exec rm -rf {} +
[[ ! -d /run/systemd ]] || find /run/systemd -mindepth 1 -maxdepth 1 ! -name resolve -exec rm -rf {} +
# No /etc/hostname, not even an empty one: the installer (Anaconda) writes the host name it asks
# for only if the image has none, and otherwise drops it. The podman on CI's runners leaves an
# empty one behind, the mount point for the file it mounts into build steps. Images are built
# with --no-hostname (Justfile, build.yml), so here it's a plain file that can go; without the
# flag, this fails with "Device or resource busy".
rm -f /etc/hostname
