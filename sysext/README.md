# ArcOS compute system extensions (`systemd-sysext`)

Pure-userspace GPU compute toolkits packaged as signed EROFS `systemd-sysext` images and
published to GHCR as `FROM scratch` OCI artifacts:

- `ghcr.io/arcaneon/sysext-cuda:45` (`arcos-cuda.raw`): NVIDIA official CUDA compiler, dev
  libraries, CLI tools, NVML headers, and cuDNN 9 (from NVIDIA's official `cuda-rhel10` repo).
- `ghcr.io/arcaneon/sysext-rocm:45` (`arcos-rocm.raw`): Fedora's official ROCm stack (HIP,
  `hipcc`, rocBLAS, hipBLAS, OpenCL, `rocminfo`, `rocm-smi`).

Splitting compute toolkits into `systemd-sysext` keeps the daily OS images (`arcos` and
`arcos-nvidia`) small, 100% RPM-owned, and fast to rechunk, while compute extensions only
rebuild and download when CUDA or ROCm actually updates.

## How it works on installed systems

- `arcos-nvidia` auto-enables `cuda` (`/usr/lib/arcos/sysext/default.d/cuda`).
- `arcos` auto-enables `rocm` when an AMD KFD device (`/dev/kfd`) is present.
- `arcos-sysext-update.service` (on boot) and `arcos-sysext-update.timer` (daily) run
  `/usr/libexec/arcos/arcos-sysext sync`, which fetches from `ghcr.io/arcaneon/sysext-<name>:<ver>`
  with `skopeo --policy /etc/containers/policy.json copy`. Updates are cryptographically verified
  against `/etc/pki/containers/arcos*.pub` before extraction.
- First-time installs merge immediately (`systemd-sysext --always-refresh=yes refresh`,
  `systemd-tmpfiles --create`, `ldconfig`); open a new login shell to pick up `/etc/profile.d`
  changes. Subsequent background `sync` updates replace the `.raw` file atomically and take
  effect on next reboot (or immediately via `ujust update-sysext`, which briefly unmerges and
  re-merges `/usr` extensions).
- Manual control: `ujust enable-cuda`, `ujust disable-cuda`, `ujust enable-rocm`,
  `ujust disable-rocm`, `ujust sysext-status`, `ujust update-sysext`.

## Building locally

Build the base `arcos` image first (`just arcos::build arcos`), then from the repo root:

```sh
just sysext::build rocm
just sysext::build cuda
```

The extracted `.raw` and `.raw.sha256` files land in `sysext/output/` (git-ignored).
