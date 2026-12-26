# ArcOS image

The bootc image build for ArcOS, in two variants published as `ghcr.io/arcaneon/<variant>`:

- `arcos`, from Fedora's `base-atomic:45`: AMD/Intel GPUs (auto-enables the `arcos-rocm`
  `systemd-sysext` on machines with `/dev/kfd`);
- `arcos-nvidia`: `arcos` plus uBlue's pre-signed NVIDIA open kmods, driver, and
  `nvidia-container-toolkit` (`Containerfile.nvidia`), built on top of `arcos` (auto-enables the
  `arcos-cuda` `systemd-sysext`).

- `Containerfile`: one build step per script in `build_files/`, then `bootc container lint`.
  `Containerfile.nvidia` appends `nvidia.sh` on top of an `arcos` image.
- `system_files/`, `system_files_nvidia/`: files copied into the image.
- `disk_config/`: bootc-image-builder configs for the installer ISO and VM disks.
- `docs/`: user guides.
- Compute toolkits (CUDA/cuDNN and ROCm) live in `../sysext` as signed EROFS `systemd-sysext`
  extensions.

## Building locally

ArcOS is developed on ArcOS: the image ships what building and testing it needs (podman, just,
skopeo, and QEMU, OVMF, swtpm and bcvk for the VMs). Run builds from your own terminal,
or with `env -u NOTIFY_SOCKET` from tools that set it: an inherited `NOTIFY_SOCKET` leaves
`/run/user/...` in the image, and `bootc container lint` then fails.

ArcOS's own packages come from `../copr`. Build them into a local repo first, then the
image (from the repo root):

```sh
just copr::rpms
just arcos::build arcos          # base image first
just arcos::build arcos-nvidia   # on top of arcos
just sysext::build rocm          # or cuda, on top of arcos
just arcos::iso arcos-nvidia     # installer ISO, asks for sudo
```

`just arcos::test-vm` boots `localhost/arcos:latest` in an ephemeral rootless KVM VM (`bcvk`)
and checks boot settlement, zero failed systemd units, security defaults, `steam-devices` udev
rules, and live EROFS `systemd-sysext` merge persistence. `just setup-hooks` enables the
repo-managed `.githooks/pre-commit` hook so `arcos/` commits run this VM verification
automatically.

`just arcos::vm-disk` and `just arcos::run-vm` boot a persistent disk image in a headless QEMU
VM with virgl display. Outputs land in `output/` (git-ignored).

## CI

`.github/workflows/arcos.yml` runs daily at 04:00 UTC and rebuilds variants whose inputs
changed since the published image (`arcos/`, the `arcaneon/arcos` COPR repo, Fedora's daily
`base-atomic:45` image, or `akmods-nvidia-open` for `arcos-nvidia`). `arcos` is built first;
`arcos-nvidia` then builds on top of the signed `arcos` image, and each variant is rechunked by
package before publishing. Compute sysexts (`arcos-cuda`, `arcos-rocm`) are built and published
separately by `.github/workflows/sysext.yml`. The steps for one image are in `build.yml`. "Run
workflow" on GitHub builds right away. CI installs ArcOS's packages from COPR instead of a local
repo.

Installed systems accept only images signed with `system_files/etc/pki/containers/arcos.pub`
(the `ghcr.io/arcaneon` rule that `build_files/system.sh` adds to `policy.json`). CI pushes each
build under its `sha-` tag, signs it, verifies the signature with that key, and only then moves
`latest`, `45` and the date tag to it.

## Security defaults

ArcOS follows [SECURITY.md](../SECURITY.md). Nothing listens on the network by default: sshd is
off and the firewall's default zone (`arcos`) lets in only mDNS and DHCPv6. `ujust enable-ssh`
turns on key-only SSH and opens its port; `ujust disable-ssh` reverses it. Test VMs
(`just run-vm`) get sshd through systemd credentials, not through the image.
