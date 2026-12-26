#!/usr/bin/bash
# Automated headless KVM VM smoke test for ArcOS (`localhost/arcos:latest` by default).
#
# Boots the locally built bootc image directly via `bcvk ephemeral` (rootless KVM, real kernel,
# real PID 1 systemd, SELinux enforcing) and verifies:
#   1. System reaches graphical.target promptly with zero failed units.
#   2. Security defaults: SELinux Enforcing, firewalld zone `arcos`, sshd disabled, policy.json
#      reject-by-default with sigstoreSigned for ghcr.io/arcaneon.
#   3. Steam/controller udev rules (steam-devices) are installed.
#   4. arcos-sysext-update.service runs non-blocking (Type=exec) in the host mount namespace
#      (no ProtectHome=), and a real SELinux-labeled EROFS sysext merged from a unit with the
#      same properties stays mounted and executable in the host `/usr` after the unit exits.
#
# Usage: arcos/scripts/test-vm.sh [IMAGE]
set -euo pipefail

image=${1:-localhost/arcos:latest}
workdir=$(mktemp -d /tmp/arcos-vm-test.XXXXXX)
cleanup() {
    rm -rf "${workdir}"
}
trap cleanup EXIT

for cmd in bcvk podman; do
    command -v "${cmd}" > /dev/null || { echo "test-vm: missing required tool '${cmd}'" >&2; exit 1; }
done

if [[ ! -r /dev/kvm || ! -w /dev/kvm ]]; then
    echo "test-vm: /dev/kvm is not accessible; cannot run KVM VM test" >&2
    exit 1
fi

echo "==> Building tiny SELinux-labeled EROFS test sysext from ${image}"
mkdir -p "${workdir}/share"
podman run --rm --security-opt label=disable \
    --mount "type=bind,source=${workdir}/share,target=/out" \
    "${image}" bash -euo pipefail -c '
dnf5 -q -y install --repo=fedora --repo=updates --setopt=install_weak_deps=False erofs-utils
# shellcheck disable=SC1091
version_id=$(. /usr/lib/os-release && printf "%s" "${VERSION_ID}")
mkdir -p /tmp/ext/usr/bin /tmp/ext/usr/lib/extension-release.d
cat > /tmp/ext/usr/bin/arcos-vmtest-probe <<EOF
#!/usr/bin/bash
echo "ARCOS_SYSEXT_OK"
EOF
chmod 0755 /tmp/ext/usr/bin/arcos-vmtest-probe
cat > /tmp/ext/usr/lib/extension-release.d/extension-release.arcos-vmtest <<EOF
ID=fedora
VERSION_ID=${version_id}
ARCHITECTURE=x86-64
EXTENSION_RELOAD_MANAGER=0
EOF
mkfs.erofs -zlz4hc -T0 --all-time --force-uid=0 --force-gid=0 \
    --file-contexts=/etc/selinux/targeted/contexts/files/file_contexts \
    /out/arcos-vmtest.raw /tmp/ext > /dev/null
'

cat > "${workdir}/share/verify-in-vm.sh" <<'EOF'
#!/usr/bin/bash
set -euo pipefail

out=/run/virtiofs-mnt-test
rc=1
finish() {
    printf '%s\n' "${rc}" > "${out}/exit_code"
    sync
    systemctl --no-block poweroff || true
}
trap finish EXIT

exec > "${out}/verify.log" 2>&1

echo "==> Waiting for non-test boot jobs to settle (max 60s)"
# bootc-execute.service runs Before=multi-user.target in bcvk ephemeral, so multi-user.target,
# graphical.target, bootc-execute*, and units ordered After=multi-user.target wait on us.
# Verify no other boot unit is stuck or blocking startup.
deadline=$((SECONDS + 60))
while true; do
    blocking=$(systemctl list-jobs --no-legend --no-pager \
        | awk '$2 !~ /^(bootc-execute|multi-user\.target|graphical\.target|power-profiles-daemon\.service|systemd-update-utmp-runlevel\.service)/ { print }')
    if [[ -z "${blocking}" ]]; then
        break
    fi
    if (( SECONDS >= deadline )); then
        echo "FAIL: boot jobs did not settle within 60s:"
        echo "${blocking}"
        exit 1
    fi
    sleep 1
done

echo "==> Checking for failed systemd units"
# mcelog.service expects bare-metal CPU MCE registers and fails inside KVM guests.
failed=$(systemctl --failed --no-legend --plain | awk '$1 != "mcelog.service" { print }')
if [[ -n "${failed}" ]]; then
    echo "FAIL: failed systemd units detected:"
    echo "${failed}"
    exit 1
fi

echo "==> Checking security defaults (SELinux config, firewalld, sshd, policy.json)"
grep -qx 'SELINUX=enforcing' /etc/selinux/config || { echo "FAIL: SELINUX=enforcing missing from /etc/selinux/config"; exit 1; }
grep -qx 'SELINUXTYPE=targeted' /etc/selinux/config || { echo "FAIL: SELINUXTYPE=targeted missing from /etc/selinux/config"; exit 1; }
semodule -l | grep -qx 'arcos-greetd' || { echo "FAIL: arcos-greetd SELinux module not loaded"; exit 1; }
if ! grep -qw 'selinux=0' /proc/cmdline; then
    [[ "$(getenforce)" == "Enforcing" ]] || { echo "FAIL: SELinux is $(getenforce), expected Enforcing"; exit 1; }
fi
[[ "$(firewall-cmd --get-default-zone)" == "arcos" ]] || { echo "FAIL: firewalld zone is $(firewall-cmd --get-default-zone)"; exit 1; }
[[ "$(systemctl is-enabled sshd.service 2>/dev/null || true)" == "disabled" ]] || { echo "FAIL: sshd.service is not disabled"; exit 1; }
jq -e '.default[0].type == "reject" and .transports.docker["ghcr.io/arcaneon"][0].type == "sigstoreSigned"' \
    /etc/containers/policy.json > /dev/null

echo "==> Checking steam-devices udev rules"
test -f /usr/lib/udev/rules.d/60-steam-input.rules
test -f /usr/lib/udev/rules.d/60-steam-vr.rules

echo "==> Checking arcos-sysext unit configuration"
for unit in systemd-sysext.service arcos-sysext-ldconfig.service arcos-sysext-update.service arcos-sysext-update.timer; do
    systemctl is-enabled --quiet "${unit}" || { echo "FAIL: ${unit} is not enabled"; exit 1; }
done
[[ "$(systemctl show -P Type arcos-sysext-update.service)" == "exec" ]] || { echo "FAIL: arcos-sysext-update.service must be Type=exec"; exit 1; }
[[ "$(systemctl show -P ProtectHome arcos-sysext-update.service)" == "no" ]] || { echo "FAIL: arcos-sysext-update.service must not set ProtectHome (private mount namespace breaks sysext merge)"; exit 1; }

echo "==> Testing live EROFS sysext merge persistence across service exit"
install -d -m 0755 /var/lib/extensions
install -m 0644 "${out}/arcos-vmtest.raw" /var/lib/extensions/arcos-vmtest.raw
if selinuxenabled; then
    restorecon /var/lib/extensions/arcos-vmtest.raw
fi

# Mirror arcos-sysext-update.service's exact service properties; after the unit exits, the
# merged /usr overlayfs MUST remain visible and executable in the host mount namespace.
systemd-run --wait --pipe \
    -p Type=exec \
    -p RestrictAddressFamilies="AF_UNIX AF_INET AF_INET6" \
    -p SystemCallArchitectures=native \
    /usr/libexec/arcos/arcos-sysext refresh

probe_out=$(/usr/bin/arcos-vmtest-probe)
[[ "${probe_out}" == "ARCOS_SYSEXT_OK" ]] || { echo "FAIL: unexpected probe output '${probe_out}'"; exit 1; }
systemd-sysext status --no-pager | grep -q 'arcos-vmtest' || { echo "FAIL: arcos-vmtest not shown in systemd-sysext status"; exit 1; }

echo "==> Testing clean sysext unmerge"
rm -f /var/lib/extensions/arcos-vmtest.raw
/usr/libexec/arcos/arcos-sysext refresh
[[ ! -e /usr/bin/arcos-vmtest-probe ]] || { echo "FAIL: arcos-vmtest-probe remained after unmerge"; exit 1; }

echo "PASS: all ArcOS VM boot, security, udev, and sysext checks succeeded!"
rc=0
EOF
chmod 0755 "${workdir}/share/verify-in-vm.sh"

echo "==> Booting ${image} in ephemeral KVM VM"
# Mask online-only Flatpak setup units so the VM test runs offline and deterministically.
# Mask greetd.service in headless ephemeral mode (no virtio-gpu display in bcvk ephemeral).
bcvk ephemeral run --rm --memory 4G --vcpus 4 \
    --bind "${workdir}/share:test" \
    --karg systemd.mask=arcos-flathub.service \
    --karg systemd.mask=arcos-flatpak-preinstall.service \
    --karg systemd.mask=greetd.service \
    --execute /run/virtiofs-mnt-test/verify-in-vm.sh \
    "${image}"

echo "==> VM test output:"
if [[ -f "${workdir}/share/verify.log" ]]; then
    cat "${workdir}/share/verify.log"
else
    echo "FAIL: VM did not produce verify.log" >&2
    exit 1
fi

if [[ ! -f "${workdir}/share/exit_code" ]] || [[ "$(<"${workdir}/share/exit_code")" != "0" ]]; then
    echo "FAIL: VM verification failed (exit_code=$(cat "${workdir}/share/exit_code" 2>/dev/null || echo missing))" >&2
    exit 1
fi
