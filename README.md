# ArcOS

An opinionated Fedora Atomic Desktop.



## Design Decisions

- Keyboard centric control.
  - Hyprland Tiling Window Manager.
  - Keyd for Space2Ctrl.
- Impeccable Design.
  - [Caelestia Shell](https://github.com/caelestia-dots/caelestia)
- Developer Centric
  - Shipped with developer libraries.
  - GPU compute for AI workflows: signed `systemd-sysext` extensions for NVIDIA CUDA/cuDNN
    (auto-enabled on `arcos-nvidia`) and AMD ROCm (auto-enabled on `arcos` with `/dev/kfd`).
- Secure by Default
  - [SECURITY.md](SECURITY.md): the security policy every change follows, and how to report a vulnerability.

  
## Default Applications
- Terminal: [Termy](https://github.com/lassejlv/termy), (Foot also installed)
- Browser: [Zen](https://flathub.org/en/apps/app.zen_browser.zen)
- Email: [Hylki](https://hylki.hyprlab.co)

## TODOs
- Implement arc-shell with GPUI.
