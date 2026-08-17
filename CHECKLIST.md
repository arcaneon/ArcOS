# Arcos - Checklist: Fedora Atomic Desktop with Hyprland + Caelestia

Goal: A Fedora Atomic Desktop (OCI image + installer ISO) modeled after
Universal Blue / Aurora - but with **Hyprland** as the Wayland compositor and
**Caelestia** as the desktop shell.

> Reference projects:
> - Universal Blue: `ublue-os/main`, `ublue-os/bling` (base building blocks)
> - Aurora (KDE variant) as the model for structure/pipeline
> - Caelestia (desktop shell based on QuickShell) as the UX template

---

## 1. Verified facts (as of 2026-08)

| Package | In Fedora repos? | Source |
|---|---|---|
| `quickshell` | ✅ since Fedora 44 | official repos (replaced by our `quickshell-git` COPR build) |
| `hyprland` (compositor) | ❌ | our COPR `arcaneon/arcos` (`hyprland`, release 0.56.2) |
| `hyprutils`, `hyprgraphics`, `hyprcursor`, `hyprland-protocols`, `hyprwayland-scanner` | partly (older versions) | our COPR `arcaneon/arcos` (versions required by `hyprland-git`) |
| `xdg-desktop-portal-hyprland` | ✅ | official repos or our COPR `arcaneon/arcos` (1:1.4.1) |
| `uwsm`, `hyprpolkitagent`, `hyprlock`, `hypridle`, Hyprland plugins | ❌ | our COPR `arcaneon/arcos` |
| `aquamarine`, `glaze` (hyprland build deps) | ❌ | our COPR `arcaneon/arcos` |

Consequence: **our own COPR `arcaneon/arcos` is the single additional package
source.** The specs were imported from `solopasha/hyprlandRPM` (built there
for Fedora 44 in the `-git` variants) into the packaging repo `~/copr`.

---

## 2. Fundamental decisions

- [x] **Base image**: `ublue-os/base-main` - built on Fedora's DE-less
      `base-atomic` image (no desktop environment, no display manager) plus
      the Universal Blue infrastructure (ujust, topgrade, quality defaults).
- [x] **Fedora version**: F44 (current stable; quickshell exists since F44).
- [x] **Display manager**: `greetd` (in Fedora) with the default `agreety`
      greeter (ships in the `greetd` package on Fedora). Auto-login of the
      first regular user after boot (LUKS protects the system) via a
      first-boot oneshot (`arcos-autologin.service`): it replaces Fedora's
      stock `/etc/greetd/config.toml` exactly once (sentinel in `/var`) and
      never touches it afterwards. Before that, `arcos-firstboot.service`
      creates the first regular user interactively (systemd-firstboot +
      wheel) when none exists - the unattended Anaconda installer creates
      no user. The base image ships no display manager, so `greetd` is
      simply enabled (systemd module). A Quickshell-based greeter is planned
      as a Caelestia fork module (Phase 2+).
- [ ] **Update channels**: `stable` / `latest` / `gts` - define a tag strategy.
- [x] **Name & branding**: "Fedora" is a protected trademark - the project must
      not carry the name (that's why UB images are called "Aurora", "Bluefin",
      ...). Own brand: **Arcos** (logos/website still open).
- [x] **Target audience**: desktop end users; NVIDIA support in Phase 2
      (determines the build matrix and test effort).
- [x] **Build matrix for two variants from day 1** (`arcos` / `arcos-nvidia`):
      the recipe is structured so that NVIDIA is just one module later
      (`recipe-nvidia.yml` already exists, not yet in the matrix).

---

## 3. Hyprland stack (layered packages)

- [x] Enable the COPR `arcaneon/arcos` in the recipe (blue-build handles the
      `.repo` file + GPG key)
- [x] Install `hyprland` (+ `hyprland-plugins`) - release line 0.56.2, aligned
      with the official community COPR (LionHeartP)
- [x] `xdg-desktop-portal-hyprland` - required for screen sharing/OBS/portals
- [ ] `hyprland-share-picker` - included in the portal since xdph 1.4; only
      enable if needed
- [x] `hyprpolkitagent` - authentication dialogs (pkexec, sudo GUI)
- [x] `uwsm` - starts Hyprland systemd-integrated; the session file ships with
      `hyprland-git-uwsm` / the `uwsm` package
- [x] Tools: `grim` + `slurp`, `swappy`, `cliphist`, `brightnessctl`,
      `playerctl` (launcher/notifications/wallpaper/logout via Caelestia);
      `hyprlock` + `hypridle` as fallback lock/idle
- [x] Toolchain slimmed down: wofi, mako, swww and wlogout removed (Caelestia
      ships launcher, notifications, wallpaper and logout UI). hyprlock and
      hypridle are KEPT for now as a fallback lock/idle - remove once
      Caelestia's lock and idle handling is verified in the running image.
- [x] Terminal + base apps: `foot` (default terminal, Fedora repos - also
      Caelestia's own default), `brightnessctl`, `playerctl`, `pavucontrol`
      (file manager still open)
- [x] `keyd` (own COPR) installed + enabled; **no default layout** - users
      create `/etc/keyd/<layout>` themselves
- [x] **Config defaults (Lua)**: image-owned defaults in
      `/usr/share/arcos/hypr/defaults.lua`, user bootstrap
      `/etc/skel/.config/hypr/hyprland.lua` (copied once), user overrides in
      `~/.config/hypr/user.lua` (never overwritten). Desktop shell = Caelestia.

## 4. Desktop shell: Caelestia (based on QuickShell)

Decision: instead of an own QuickShell config (originally Omarchy as a
template) **Caelestia** (`github.com/caelestia-dots/shell`, GPL-3.0, actively
maintained) is used as the desktop shell.

Verified facts (as of 2026-08):
- Caelestia is a **compiled project** (CMake/Ninja: C++ library + QML plugin),
  not a pure dotfiles repo. Installation: AUR/Nix or `cmake --install`.
- **Needs `quickshell-git`** ("has to be the git version, not the latest
  tagged version") - Fedora's `quickshell` package (tagged release) is NOT
  enough. This is the most critical point of the integration.
- Dependencies available in Fedora: `aubio` ✅, `cava` ✅, `ddcutil`,
  `brightnessctl`, `lm_sensors`, `fish`, `swappy`, `libqalculate`,
  `qt6-declarative`, `networkmanager`.
- Fonts NOT in Fedora: "Material Symbols Rounded" + "CaskaydiaCove Nerd Font"
  -> ship them via the blue-build `fonts` module (nerd-fonts/google-fonts/
  url-fonts).
- CLI: `caelestia-cli` (own repo) needed for full functionality.
- Configuration: optional JSON at `~/.config/caelestia/shell.json` (defaults
  suffice); Hyprland keybinds as **DBus global shortcuts** (reference:
  `caelestia-dots/caelestia` -> `hypr/hyprland/keybinds.conf`).

To-dos:
- [x] **Packaging strategy decided: own COPR packaging repo at `~/copr`**
      (specs + CI workflow; builds quickshell-git, caelestia-shell,
      caelestia-cli, python-materialyoucolor plus the full Hyprland stack and
      uploads them to COPR via `copr-cli`). Our `quickshell-git` RPM replaces
      Fedora's `quickshell` (Epoch 1, Provides/Obsoletes).
- [x] **Toolchain slimmed down**: wofi/mako/swww/wlogout removed;
      hyprlock/hypridle kept as fallback (see section 3); grim/slurp stay
      (required by the portal, Caelestia's picker uses them).
- [x] Autostart: `caelestia shell -d` in the Lua defaults; keybinds dispatch
      to Caelestia via the Hyprland global-shortcuts portal
      (`caelestia:launcher` etc., verified against Hyprland 0.56.2 and the
      `caelestia-dots/caelestia` reference config).
- [x] Defaults: minimal `shell.json` skeleton (terminal=foot) in
      `/etc/skel/.config/caelestia/`; wallpaper directory + fonts via the
      fonts module
- [ ] GPL-3.0: license text + attribution in README/About, check assets
- [ ] Fallback: the session must remain usable without Caelestia
      (Hyprland + terminal)

## 5. Image build

- [x] Recipe-based build (blue-build) instead of a raw Containerfile -
      `rpm-ostree compose image` is deprecated
- [x] Layer packages via the recipe's dnf module; COPR repo enabled there
- [ ] Watch for version conflicts: COPR Hyprland vs. Fedora Hyprland libraries
      -> if in doubt use `rpm-ostree override replace` for single packages
- [x] Flathub remote + preinstalled Flatpaks ("system flatpaks") for GUI apps
      (browser, image viewer)
- [x] ublue addons: `ujust` recipes (e.g. `ujust setup-hyprland`), inherited
      from `ublue-os/main`
- [x] **First-boot wizard: deliberately NO yafti** - yafti is deprecated/
      unmaintained upstream (Universal Blue) and does not start automatically
      under Hyprland (no XDG autostart). First boot instead via `/etc/skel`
      defaults, `ujust` recipes and docs. Re-evaluate later if needed (or
      build an own welcome widget).
- [x] **Confirmed by UB scan (issues/PRs, as of 2026-08):**
      - Bluefin already removed yafti in **March 2024** (PRs #1051, #1075),
        leftovers in Nov 2024 (PR #1950); afterwards `ujust yafti` was broken
        (issue #1074) - no replacement wizard.
      - Aurora today even actively removes KDE's `plasma-welcome-fedora` from
        the package list -> **no interactive first boot anymore.**
      - The new mechanism is **`ublue-user-setup`** (systemd user service from
        ublue-main: non-interactive, versioned user setup tasks at login - we
        inherit it via the `ublue-os/main` base) + `ujust` as the interactive
        layer (Aurora's justfile has become the central "setup tool").
      - DE-native integration instead of a universal wizard: Aurora experiments
        with a KDE KCM (issue #93); Bazzite maintains a yafti fork as the
        "Bazzite Portal" (app, no autostart). For Arcos the Hyprland-native
        equivalent would be a QuickShell welcome widget (later).
- [x] Branding: `/usr/lib/os-release` (`NAME`, `PRETTY_NAME`, `VARIANT`,
      `VARIANT_ID=arcos`). `ID` stays `fedora` on purpose -
      bootc-image-builder resolves its distro definition from the ID.
      GRUB theme, Plymouth, wallpaper, fonts still open
- [x] Hyprland skeleton via `/etc/skel` (Lua bootstrap + user.lua template);
      Caelestia defaults ship in `/etc/xdg/quickshell/caelestia/` (XDG
      layering). Config-update safety contract: image replaces only `/usr`,
      never `$HOME`.
- [ ] Terminal config skeleton (foot) still open
- [ ] dconf/GSettings defaults, default browser, MIME associations

## 6. Build pipeline

- [x] **Fork the template: `github.com/blue-build/template`** (official GitHub
      template, actively maintained) - brings the `recipe.yml` structure, the
      BlueBuild CLI setup and the build workflow
- [x] Local build: `bluebuild build` (no `rpm-ostree compose image` anymore -
      deprecated)
- [x] GitHub Actions workflow: daily build, matrix over variants (NVIDIA
      variant prepared but commented out); image is published signed to
      `ghcr.io/arcaneon/arcos`
- [x] Push to `ghcr.io/...` (done: `ghcr.io/arcaneon/arcos`, signed)
- [x] Configure build cache & artifact retention (ISO artifacts: 14 days)

## 7. ISO generation & installer

- [x] Use `bootc-image-builder` (biB): generates the bootable installer ISO
      from the OCI image (Anaconda/bootc installer) - Universal Blue does the
      same nowadays. Done via the `osbuild/bootc-image-builder-action` in the
      `build-iso` workflow (config: `disk_config/iso.toml`).
- [ ] Installer UX: `anaconda-iso` is unattended by default - the
      `disk_config/iso.toml` kickstart makes it fully interactive (storage
      with LUKS, user creation, language, timezone). Prepared, needs a VM
      test pass.
- [ ] Kernel args for the installer ISO (NVIDIA, Hyprland-relevant flags)
- [ ] Secure Boot: inherit Fedora's shim/GRUB; if own kernel modules (akmods)
      -> plan signing key handling
- [ ] ISO test in a VM (QEMU/KVM, GNOME Boxes): install -> reboot ->
      Hyprland session starts (image smoke test first)

## 8. Signing & updates

- [x] Generate a cosign key pair, store the private key as a GitHub secret
      (`SIGNING_SECRET`; `cosign.pub` is published in the repo root)
- [x] Sign images in CI (signing module; policy per the UB model: publish
      `cosign.pub` in the repo)
- [x] User docs: rebase command + key import (README documents the
      unsigned -> signed rebase flow)
- [ ] Enable automatic updates (`rpm-ostreed-automatic` or the bootc updater,
      staged updates)
- [ ] Document the rollback strategy (`rpm-ostree rollback`, GRUB menu)

## 9. Hardware & drivers

- [ ] **NVIDIA**: akmods layer (ublue `akmods` images/module) as a separate
      image variant; document Hyprland-NVIDIA-specific env vars and set them
      in the skeleton
- [ ] Reference for the NVIDIA variant: BlueBuild `akmods` module or
      `ublue-os/akmods` images (signed drivers, Secure Boot friendly)
- [ ] Intel/AMD: should work out of the box - still do a smoke test
- [ ] HiDPI/fractional scaling (Hyprland `monitor=...,preferred,auto,1.5`)
- [ ] Touchpads/laptops: gestures optionally via `libinput-gestures` or similar

## 10. QA & tests

- [ ] Smoke test per build: VM boot, login, Hyprland session starts,
      Caelestia bar appears (`ujust smoke-test` recipe is ready)
- [ ] Portal test: screen sharing (browser/OBS), screenshot tool
- [ ] Clipboard, autostart, logout/lock/suspend
- [ ] Test the NVIDIA variant separately (at least one person with NVIDIA
      hardware)
- [ ] Update test: old image -> rebase onto new image -> user config survives
      (important: never overwrite configs in the user's `/usr`)

## 11. Legal, docs & operations

- [ ] Check the Fedora trademark (no "Fedora" in name/branding)
- [ ] Licenses: QuickShell LGPL-3.0, Hyprland BSD, Caelestia GPL-3.0 - OK;
      attribution and license texts in docs/About
- [ ] README + docs site (Docusaurus/VitePress per the UB model)
- [ ] GitHub Discussions for community support
- [ ] Release process: tags, changelog, ISO downloads + checksums on the
      releases page

---

## Appendix A: Containerfile skeleton (historical)

> Superseded by the blue-build recipe - kept only as a reference.

```dockerfile
FROM ghcr.io/ublue-os/base-main:44

# Enable the COPR (historical: solopasha/hyprland; today arcaneon/arcos)
COPY etc/yum.repos.d/_copr_solopasha-hyprland.repo /etc/yum.repos.d/
RUN rpm --import https://dl.fedoraproject.org/pub/epel/RPM-GPG-KEY-EPEL-10

# Hyprland stack
RUN rpm-ostree install \
    hyprland \
    uwsm \
    xdg-desktop-portal-hyprland \
    hyprland-share-picker \
    hyprpolkitagent \
    hyprlock \
    hypridle \
    hyprland-plugins \
    quickshell \
    qt6-qml qt6-quickcontrols qt6-wayland \
    kitty grim slurp swappy cliphist swww wlogout \
    wofi mako brightnessctl playerctl pavucontrol \
    && rpm-ostree cleanup -m

# Default configurations (skeletons + system defaults)
COPY usr/ /usr/

# Flathub + preinstalled Flatpaks
RUN flatpak remote-add --if-not-exists flathub \
    https://dl.flathub.org/repo/flathub.flatpakrepo \
    && flatpak install -y flathub org.mozilla.firefox com.obsproject.Studio

# Branding
RUN sed -i 's/^PRETTY_NAME=.*/PRETTY_NAME="Arcos"/' /usr/lib/os-release \
    && sed -i 's/^VARIANT_ID=.*/VARIANT_ID=arcos/' /usr/lib/os-release

CMD ["/sbin/init"]
```

> Note: this used `rpm-ostree compose` and the old COPR package names - both
> are outdated (the package list there changed regularly).

## Appendix B: Next steps (order)

The project scaffold already exists (forked BlueBuild template, see
`README.md`): `recipes/recipe.yml` (arcos) + `recipes/recipe-nvidia.yml`
(Phase 2, not yet in the build matrix).

1. ~~Decide base image + Fedora version~~ -> fixed in the scaffold:
   `ghcr.io/ublue-os/base-main:44` (changeable in `recipe.yml`)
2. ~~Push the COPR packaging repo (`~/copr`) to GitHub, add `COPR_CONFIG`
   (secret) + `COPR_PROJECT` (variable), run the `build-copr` workflow until
   all packages are green~~ -> done: all 25 packages green
3. ~~Create the GitHub repo/org~~ -> done: `github.com/arcaneon/ArcOS`,
   `<org>` placeholder replaced with `arcaneon` (`ghcr.io/arcaneon/arcos`).
   ~~Generate a cosign key pair and store `SIGNING_SECRET` as a GitHub
   secret~~ -> done (`cosign.pub` committed, `SIGNING_SECRET` set)
4. ~~Trigger the first CI build (workflow `arcos`) - requires step 2 to have
   finished~~ -> done: image builds green, published signed to
   `ghcr.io/arcaneon/arcos`
5. Test the image in a VM (rebase onto `ghcr.io/arcaneon/arcos:latest`) -
   IN PROGRESS (`ujust smoke-test` ready)
6. ~~Adapt the QuickShell config from Omarchy~~ -> **integrate Caelestia**:
   ~~packaging~~ done (COPR RPMs: quickshell-git, caelestia-shell,
   caelestia-cli); ~~slim down the toolchain, defaults + fonts~~ done
   (toolchain: Caelestia-only, shell.json terminal=foot, fonts module);
   remaining: verify in the running image, see section 4
7. ISO via bootc-image-builder, test the installer - workflow `build-iso`
   added (`bluebuild generate-iso`); installer test still open
8. Phase 2: activate `recipe-nvidia.yml` in the workflow matrix, verify the
   NVIDIA env vars with real hardware
9. Branding (logos, Plymouth, GRUB theme) + website - bootloader stays
   shim + GRUB2 (Fedora default, managed by bootupd); systemd-boot only as
   a long-term option
10. Hibernation: deferred. Anaconda stays interactive (custom partitioning
    allows adding a swap partition/LV). Hibernation would additionally need
    `resume=`, a real swap partition (zram cannot hibernate) and Secure Boot
    OFF (kernel lockdown) - document if it ever comes up
