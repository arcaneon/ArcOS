# vim: set ft=make :
# ArcOS's own recipes; uBlue's justfile imports this file (`import?`).

# Turn on the SSH server (key login only) and open its port
enable-ssh:
    #!/usr/bin/bash
    set -euo pipefail
    if [[ ! -s ~/.ssh/authorized_keys ]]; then
        echo "ArcOS's SSH server accepts keys only. Put the public key of the machine you'll" >&2
        echo "connect from into ~/.ssh/authorized_keys first, then run this again." >&2
        exit 1
    fi
    sudo systemctl enable --now sshd.service
    sudo firewall-cmd --permanent --add-service=ssh
    sudo firewall-cmd --reload
    echo "SSH is on. Turn it off with: ujust disable-ssh"

# Get ready for Secure Boot: enroll the key that signs the NVIDIA modules, then turn it on in the firmware
enable-secure-boot:
    #!/usr/bin/bash
    set -euo pipefail
    # docs/security/secure-boot.md, SB-3. mokutil exits 0 either way, so its output is read.
    key=/etc/pki/akmods/certs/akmods-ublue.der
    enroll=false
    if rpm -q kmod-nvidia > /dev/null 2>&1; then
        if mokutil --test-key "${key}" 2>/dev/null | grep -q 'already enrolled'; then
            echo "The key that signs the NVIDIA modules is enrolled."
        elif mokutil --list-new 2>/dev/null | grep -q 'ublue kernel'; then
            enroll=true
        else
            sudo mokutil --timeout -1
            printf 'universalblue\nuniversalblue\n' | sudo mokutil --import "${key}"
            enroll=true
        fi
    fi
    if ${enroll}; then
        echo "At the next restart a blue MokManager screen waits for you: choose Enroll MOK,"
        echo "Continue, Yes, type universalblue, then Reboot. Without it the NVIDIA driver can't"
        echo "load once Secure Boot is on."
    fi
    if mokutil --sb-state | grep -q enabled; then
        echo "Secure Boot is on."
    else
        echo "Then turn Secure Boot on in the firmware setup: Secure Boot enabled with the factory"
        echo "keys (\"Windows UEFI mode\" on many boards), Microsoft's third-party UEFI CA allowed,"
        echo "CSM off. Check with: mokutil --sb-state"
    fi

# Turn the SSH server off and close its port
disable-ssh:
    #!/usr/bin/bash
    set -euo pipefail
    sudo systemctl disable --now sshd.service
    sudo firewall-cmd --permanent --remove-service=ssh
    sudo firewall-cmd --reload
    echo "SSH is off."
