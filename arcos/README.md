# ArcOS image

The bootc image build for ArcOS, based on uBlue's `base-main` (`arcos`) and `base-nvidia`
(`arcos-nvidia`, with the CUDA toolkit). Published as `ghcr.io/arcaneon/<variant>`.

- `Containerfile`: one build step per script in `build_files/`, then `bootc container lint`.
- `system_files/`, `system_files_nvidia/`: files copied into the image.
- `disk_config/`: bootc-image-builder configs for the installer ISO and VM disks.
- `docs/`: user guides.

## Building locally

ArcOS's own packages come from `../copr`. Build them into a local repo first, then the
image (from the repo root):

```sh
just copr::rpms
just arcos::build arcos-nvidia   # or arcos
just arcos::iso arcos-nvidia     # installer ISO, asks for sudo
```

`just arcos::vm-disk` and `just arcos::run-vm` boot the image in a headless QEMU VM.
Outputs land in `output/` (git-ignored).

## CI

`.github/workflows/arcos.yml` checks both variants every 6 hours and rebuilds those whose
inputs changed since the published image (this directory, the `arcaneon/arcos` COPR repo, or
the base image), or that miss a Fedora security fix. Each build upgrades to Fedora's current
updates, except the kernel and the NVIDIA driver, which stay as the base built them.
"Run workflow" on GitHub builds right away. CI installs ArcOS's packages from
COPR instead of a local repo.
