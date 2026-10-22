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

# Turn the SSH server off and close its port
disable-ssh:
    #!/usr/bin/bash
    set -euo pipefail
    sudo systemctl disable --now sshd.service
    sudo firewall-cmd --permanent --remove-service=ssh
    sudo firewall-cmd --reload
    echo "SSH is off."
