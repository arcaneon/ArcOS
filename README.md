# ArcOS

A Fedora Atomic Desktop with **Hyprland** (Wayland compositor) and
**Caelestia** (desktop shell based on QuickShell) - modeled after Aurora /
Universal Blue, built with [BlueBuild](https://blue-build.org).

- **Base:** `ghcr.io/ublue-os/base-main:44` (Fedora 44, built on the
  DE-less `base-atomic` image; brings ujust, Flathub setup and more - no
  desktop environment or display manager in the base)
- **Hyprland:** own COPR `arcaneon/arcos` (full stack: `hyprland`, `hyprland-plugins`, `uwsm`, `hyprlock`, `hypridle`, `hyprpolkitagent` + all libraries; release line 0.56.2, aligned with the official community COPR)
- **Shell:** own COPR `arcaneon/arcos` (`quickshell-git` + `caelestia-shell`/`caelestia-cli`)
- **Variants:** `arcos` (today) and `arcos-nvidia` (prepared, Phase 2)
- **Login:** `greetd` with **auto-login** of the first regular user after
  boot (LUKS already protects the system); a first-boot service replaces
  Fedora's stock `/etc/greetd/config.toml` once and never touches it again.
  The base image ships no display manager, so `greetd` is simply enabled.
  A Quickshell-based greeter is planned as a Caelestia fork module.
- **keyd** (key remapping daemon from our COPR) is installed and enabled, but
  ArcOS ships **no default layout**: each user creates their configs in
  `/etc/keyd/<layout>` themselves (requires sudo).

The detailed project checklist lives in [`CHECKLIST.md`](CHECKLIST.md).

## Repo structure

```
recipes/
  recipe.yml          # active variant "arcos"
  recipe-nvidia.yml   # NVIDIA variant (Phase 2, not yet in the build matrix)
files/
  system/             # copied to / (skeletons, defaults, ...)
  system-nvidia/      # only in the NVIDIA variant (env vars etc.)
  justfiles/arcos.just# ujust recipes (hello-arcos, setup-hyprland, ...)
  scripts/            # optional build scripts (script module)
.github/workflows/build.yml
```

## Installation (rebase)

The image is published as `ghcr.io/arcaneon/arcos`. From an existing Fedora
Atomic installation:

```bash
# First rebase onto the unsigned image (installs signature policy and key):
rpm-ostree rebase ostree-unverified-registry:ghcr.io/arcaneon/arcos:latest
systemctl reboot
# Then switch to the signed image:
rpm-ostree rebase ostree-image-signed:docker://ghcr.io/arcaneon/arcos:latest
systemctl reboot
```

The `latest` tag always points to the newest build; the Fedora version comes
from `recipe.yml` (`image-version: 44`).

## First boot

- **No first-boot wizard**: yafti is deprecated upstream and would not start
  under Hyprland anyway. Instead: good `/etc/skel` defaults + `ujust` recipes
  (see below) + this documentation.
- **User creation**: the ArcOS installer ISO runs the full interactive
  Anaconda (storage incl. encryption, user creation, root password). On top
  of that, `arcos-firstboot.service` creates the first regular user
  interactively on first boot when none exists (systemd-firstboot + wheel
  for sudo) - covering unattended installs, rebases and qcow2 deployments.
  If the prompt is cancelled, it retries on the next boot.
- XDG autostart: sessions run under `uwsm`, which starts XDG autostart
  entries (including Flatpak apps) as systemd units - no extra daemon (dex)
  needed.
- `ujust` lists all Arcos helper commands (e.g. `ujust setup-hyprland`,
  `ujust setup-shell`, `ujust smoke-test` - the smoke test checks greetd,
  the Hyprland session, Caelestia, portals, fonts and keyd).
- **Caelestia** is the desktop shell (`github.com/caelestia-dots/shell`) -
  it needs `quickshell-git` (not Fedora's package). Caelestia registers its
  actions (launcher, sidebar, lock, session, ...) via the Hyprland
  global-shortcuts portal; the Hyprland defaults bind keys to them.

## Configuration: defaults vs. user overrides

ArcOS follows the Universal Blue model: **the image owns the defaults, the
user owns their home directory.**

- **Hyprland** (Lua config, from 0.56):
  - Defaults: `files/system/usr/share/arcos/hypr/defaults.lua` (image-owned,
    updated with every image update).
  - Entry point: `/etc/skel/.config/hypr/hyprland.lua` - copied into a new
    user's home **once** at first login; it loads the image defaults and an
    optional `~/.config/hypr/user.lua`.
  - User overrides: `~/.config/hypr/user.lua` - ArcOS **never creates,
    changes or removes** this file. Defaults updates therefore never
    overwrite user configuration.
- **Caelestia** (XDG layering):
  - Defaults: `/etc/xdg/quickshell/caelestia/` (shipped by `caelestia-shell`).
  - User overrides: `~/.config/quickshell/caelestia/` - wins automatically
    via `XDG_CONFIG_DIRS` (no copying, no overwrite risk).
- `ujust setup-hyprland` recreates the entry-point files if missing
  (`cp -n` - never overwrites).

The contract: **an ArcOS update may replace anything under `/usr` (and the
`/etc` files shipped by the image), but never anything under `$HOME`.**


## NVIDIA variant (Phase 2)

`recipes/recipe-nvidia.yml` is prepared but not yet active. To activate it,
uncomment the line `- recipe-nvidia.yml` in the matrix in
`.github/workflows/build.yml`. The drivers come from the `akmods` module
(`nvidia-driver: nvidia-open`, signed, kernel-independent). NVIDIA-specific
env vars belong in `files/system-nvidia/etc/environment.d/`.

## Signing

The images are signed with cosign in CI. Before the first build:

```bash
cosign generate-key-pair
```

- Store the private key as the GitHub secret `SIGNING_SECRET`
- Publish `cosign.pub` in the repo (for verification by users)

## ISO

A bootable installer ISO can be generated from the built OCI image with the
`build-iso` workflow (Actions -> build-iso -> Run workflow). It runs
`bootc-image-builder` via the official
[osbuild/bootc-image-builder-action](https://github.com/osbuild/bootc-image-builder-action)
with `disk_config/iso.toml` (reference: ublue-os/image-template) and attaches
the ISO + checksum as a build artifact.

## Local development

```bash
# Install the BlueBuild CLI (see https://blue-build.org/how-to/setup/)
bluebuild build recipes/recipe.yml
```

> Note: the build downloads the base image and packages from the network
> (ghcr.io, COPR, Fedora repos) and takes a while on the first run.

## Roadmap

- **Digest-gated daily builds**: a pre-job that compares the digest of
  `base-main:44` (and the COPR state) with the last build and skips the
  image build when nothing changed - see ublue-os/main's
  `check-build-required` job in `reusable-build.yml`.
- NVIDIA variant (Phase 2), branding (Plymouth/GRUB), Quickshell-based
  greeter (Caelestia fork module).
