#!/usr/bin/bash
# Desktop packages: Hyprland and the Caelestia shell (ArcOS packages), uwsm, greetd,
# terminal, shell (zsh with Starship), file explorer, fonts.
set -xeuo pipefail

kernel_before=$(rpm -q kernel-core)

case "${ARCOS_REPO}" in
local)
    test -f /run/arcos-rpms/repodata/repomd.xml || { echo "no local RPM repo; run 'just copr::rpms' first" >&2; exit 1; }
    cat > /etc/yum.repos.d/arcos.repo <<'EOF'
[arcos]
name=ArcOS (local build)
baseurl=file:///run/arcos-rpms
gpgcheck=0
EOF
    ;;
copr)
    dnf5 -y copr enable arcaneon/arcos
    ;;
*)
    echo "ARCOS_REPO must be 'local' or 'copr', got '${ARCOS_REPO}'" >&2
    exit 1
    ;;
esac

dnf5 -y install \
    hyprland \
    hyprland-guiutils \
    hyprpolkitagent \
    xdg-desktop-portal-hyprland \
    uwsm \
    greetd \
    caelestia-shell \
    caelestia-hypr-config \
    termy \
    foot \
    zsh \
    zsh-autosuggestions \
    zsh-syntax-highlighting \
    starship \
    hylki \
    keyd \
    tailscale \
    nautilus \
    xdg-user-dirs-gtk \
    yazi \
    btop \
    fuse-libs \
    webkit2gtk4.1 \
    libayatana-appindicator-gtk3 \
    fd-find \
    ripgrep \
    zoxide \
    gnome-keyring \
    pavucontrol \
    blueman \
    jetbrains-mono-fonts-all \
    ibm-plex-fonts-all \
    google-noto-sans-fonts \
    google-noto-serif-fonts \
    google-noto-color-emoji-fonts \
    paper-mono-fonts \
    paper-mono-nerd-fonts \
    implex-mono-fonts

# Fedora ships older hyprutils/hyprlang/hyprcursor/hyprgraphics and quickshell; ours must win.
dnf5 repoquery --installed --qf '%{name}-%{evr} %{from_repo}\n' \
    hyprland aquamarine hyprutils hyprlang hyprcursor hyprgraphics hyprwire \
    hyprtoolkit hyprland-guiutils hyprpicker xdg-desktop-portal-hyprland uwsm hyprpolkitagent \
    quickshell m3shapes libcava python3-materialyoucolor caelestia-cli caelestia-shell \
    qtengine darkly gpu-screen-recorder papirus-folders \
    caelestia-hypr-config material-symbols-fonts yazi termy \
    hylki keyd paper-mono-fonts paper-mono-nerd-fonts implex-mono-fonts starship |
    tee /dev/stderr | awk '$2 != "arcos" && $2 !~ /^copr:/ { bad = 1 } END { exit bad }'

rm -f /etc/yum.repos.d/arcos.repo
if [[ "${ARCOS_REPO}" == copr ]]; then
    dnf5 -y copr remove arcaneon/arcos
fi

# The NVIDIA kmod is built for the base kernel; nothing here may change it.
[[ "$(rpm -q kernel-core)" == "${kernel_before}" ]] || { echo "kernel changed during build" >&2; exit 1; }
