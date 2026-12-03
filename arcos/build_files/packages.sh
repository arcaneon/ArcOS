#!/usr/bin/bash
# Base package set: removals, developer toolchain, and (arcos-nvidia) the CUDA toolkit.
# This is its own build step so the large CUDA layer stays cached while the desktop changes.
set -xeuo pipefail

kernel_before=$(rpm -q kernel-core)

if [[ "${VARIANT}" == arcos-nvidia ]]; then
    # uBlue's base-nvidia installs nvidia-xconfig, which pulls in NVIDIA's X driver and the Xorg
    # server. ArcOS only runs Wayland sessions, and X11 apps use Xwayland, a separate package.
    # Upgrading xorg-x11-server-common puts /var/lib/xkb/README.compiled in /var, which bootc
    # lint rejects, so this runs before the upgrade below. hyprland.lua then reads the installer's
    # keymap from /etc/vconsole.conf (no /etc/X11/xorg.conf.d without Xorg), as on arcos.
    dnf5 -y remove nvidia-xconfig xorg-x11-nvidia xorg-x11-server-Xorg xorg-x11-server-common \
        xorg-x11-drv-libinput
fi

# Fedora's current updates, so security fixes don't wait for the next base image. Only Fedora's
# own repos and no weak dependencies: this upgrades what the base ships and adds nothing. The
# kernel and the NVIDIA driver stay as the base built them (scripts/security-updates.py skips
# the same packages).
#
# Fedora's atomic images keep SELinux's policy store in /etc/selinux (semanage.conf's store-root),
# but selinux-policy-targeted installs its modules into /var/lib/selinux. Left there, they'd fail
# bootc lint, and the package's own policy rebuild would use the old modules in /etc/selinux, so
# a policy update would be lost. While the upgrade runs, /var/lib/selinux points at /etc/selinux:
# the new modules replace the old ones in the store in use, next to the local modules. The base
# images ship /var empty but for /var/tmp, so /var/lib may not exist yet.
#
# rpm-ostree, which composes the base images, also edits the policy's path aliases
# (file_contexts.subs_dist): it turns the package's "/var/home /home" around, because home
# directories are labelled as /var/home there (useradd's HOME, which file_contexts.homedirs is
# generated from), and adds aliases of its own. The file isn't a config file, so an upgrade
# replaces it with the package's, and every path in a home directory then looks up as default_t.
# The edits are the aliases the base's file has and the package's doesn't: they go back in, and
# the package's /var/home alias goes out.
grep -qx 'store-root=/etc/selinux' /etc/selinux/semanage.conf
subs_dist=/etc/selinux/targeted/contexts/files/file_contexts.subs_dist
cp "${subs_dist}" /tmp/subs_dist.base
mkdir -p /var/lib
ln -sT ../../etc/selinux /var/lib/selinux
dnf5 -y upgrade --repo=fedora --repo=updates --setopt=install_weak_deps=False \
    --exclude='kernel*,kmod-nvidia*,nvidia-driver*,nvidia-kmod*,libnvidia*'
rm /var/lib/selinux
if ! cmp -s "${subs_dist}" /tmp/subs_dist.base; then
    edits=$(grep -v -e '^#' -e '^$' /tmp/subs_dist.base | grep -vxFf "${subs_dist}")
    sed -i -E '\|^/var/home[[:space:]]+/home$|d' "${subs_dist}"
    printf '%s\n' "# rpm-ostree's edits, kept from the base image (ArcOS build_files/packages.sh)" \
        "${edits}" >> "${subs_dist}"
fi
rm /tmp/subs_dist.base
[[ "$(matchpathcon -n -m dir /var/home/user)" == *:user_home_dir_t:* ]]
[[ "$(matchpathcon -n -m dir /var/home)" == *:home_root_t:* ]]

# Upgrading systemd runs its install scripts, which act as on a running system: they save a random
# seed and build the journal's message catalog in /var/lib/systemd. bootc lint rejects files in
# /var, and the base image has neither. A seed must not be the same on every installation, and a
# booted system makes both itself.
rm -f /var/lib/systemd/random-seed /var/lib/systemd/catalog/database

# The upgrade also re-creates the /var/lib directories its packages own (containers-common's
# /var/lib/containers/sigstore, fwupd's /var/lib/fwupd). Each has a tmpfiles.d entry that creates
# it at boot, but a parent no package owns (/var/lib/containers) has none, and bootc lint rejects
# it. Empty directories hold nothing to lose, so they all go, as in the base image. A file the
# upgrade leaves here still fails lint: it may need more than removing, as the SELinux modules did.
find /var/lib -mindepth 1 -depth -type d -empty -delete

# Upgrading openssh-server runs its Fedora 38 host-key migration, which leaves a marker file in
# /var that bootc lint rejects (a fresh install doesn't create it). Without the marker,
# ssh-host-keys-migration.service makes the same check when sshd first starts.
rm -f /var/lib/.ssh-host-keys-migration

# No toolbox/distrobox workflow on ArcOS.
dnf5 -y remove toolbox distrobox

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

if [[ "${VARIANT}" == arcos-nvidia ]]; then
    # CUDA toolkit and cuDNN from negativo17's fedora-nvidia repo, the repo the driver comes
    # from (the base ships it disabled). nvcc uses the cuda-gcc compat compiler it pulls in,
    # and links the static CUDA runtime by default (as does CMake), hence cuda-cudart-static.
    # The driver itself must stay exactly as the base built it, matching the kmod.
    dnf5 -y install --enablerepo=fedora-nvidia \
        --exclude='kmod-nvidia*,nvidia-driver*,nvidia-kmod*,libnvidia*' \
        cuda-devel cuda-cudart-static cuda-cudnn-devel
fi

# The NVIDIA kmod is built for the base kernel; nothing here may change it.
[[ "$(rpm -q kernel-core)" == "${kernel_before}" ]] || { echo "kernel changed during build" >&2; exit 1; }
