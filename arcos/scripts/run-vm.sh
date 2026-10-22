#!/usr/bin/bash
# Boots an ArcOS disk image in QEMU: UEFI (OVMF), KVM, virtio-gpu with virgl so Hyprland
# gets GL. Runs on ArcOS itself, which ships QEMU, OVMF and bcvk (build_files/packages.sh). Headless: the screen is on VNC 127.0.0.1:5901 (scripts/vnc-screenshot.py), keys go
# through QMP (output/vm/qmp.sock). Root's SSH key is passed as a systemd credential (a tmpfiles.d
# line that overwrites /root/.ssh/authorized_keys), so `ssh -p 2222 root@127.0.0.1` works
# without baking a key into the image. ArcOS ships with sshd off and port 22 closed, so two more
# credentials add unit drop-ins that start sshd and open the port, in this VM only.
#
# Usage: scripts/run-vm.sh DISK [INSTALLER_ISO]
#   With an ISO, an empty DISK (qcow2) is created if missing and the VM boots the installer.
set -euo pipefail

disk=$1
iso=${2:-}
vm=$(dirname "${disk}")
# Fedora's edk2-ovmf. Its .secboot.fd pair (with Microsoft's keys enrolled) is for Secure Boot
# tests (docs/security/secure-boot.md, SB-7).
ovmf_code=/usr/share/edk2/ovmf/OVMF_CODE.fd
ovmf_vars_template=/usr/share/edk2/ovmf/OVMF_VARS.fd

[[ -f "${vm}/OVMF_VARS.fd" ]] || cp "${ovmf_vars_template}" "${vm}/OVMF_VARS.fd"
[[ -f "${vm}/id_ed25519" ]] || ssh-keygen -q -t ed25519 -N '' -C arcos-vm -f "${vm}/id_ed25519"
rm -f "${vm}/qmp.sock"
installer=()
if [[ -n "${iso}" ]]; then
    [[ -f "${disk}" ]] || qemu-img create -q -f qcow2 "${disk}" 60G
    installer=(-drive file="${iso}",media=cdrom,readonly=on)
fi

exec qemu-system-x86_64 \
    -name arcos \
    -enable-kvm -machine q35 -cpu host -smp 4 -m 8G \
    -drive if=pflash,format=raw,readonly=on,file="${ovmf_code}" \
    -drive if=pflash,format=raw,file="${vm}/OVMF_VARS.fd" \
    -drive file="${disk}",if=virtio,format=qcow2,discard=unmap \
    "${installer[@]}" \
    -device virtio-vga-gl,xres=1920,yres=1080 \
    -display egl-headless,rendernode=/dev/dri/renderD128 \
    -vnc 127.0.0.1:1 \
    -device virtio-keyboard-pci -device virtio-tablet-pci \
    -netdev user,id=net0,hostfwd=tcp:127.0.0.1:2222-:22 -device virtio-net-pci,netdev=net0 \
    -smbios "type=11,value=io.systemd.credential.binary:tmpfiles.extra=$(printf 'f+~ /root/.ssh/authorized_keys 0600 root root - %s\n' "$(base64 -w0 "${vm}/id_ed25519.pub")" | base64 -w0)" \
    -smbios "type=11,value=io.systemd.credential.binary:systemd.unit-dropin.multi-user.target~arcos-vm-ssh=$(printf '[Unit]\nWants=sshd.service\n' | base64 -w0)" \
    -smbios "type=11,value=io.systemd.credential.binary:systemd.unit-dropin.firewalld.service~arcos-vm-ssh=$(printf '[Service]\nExecStartPost=-/usr/bin/firewall-cmd --add-service=ssh\n' | base64 -w0)" \
    -qmp unix:"${vm}/qmp.sock",server=on,wait=off \
    -serial file:"${vm}/serial.log"
