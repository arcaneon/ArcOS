#!/usr/bin/bash
# ArcOS first-boot setup: create the first regular user interactively.
# Runs exactly once (sentinel in /var) before greetd starts, so the console
# is free. The Anaconda bootc installer is unattended by design and does not
# create a user - this is where it happens.
set -euo pipefail

user=$(awk -F: '$3 >= 1000 && $3 < 60000 { print $1; exit }' /etc/passwd)
if [ -n "$user" ]; then
    # A user already exists (qcow2/pre-seeded images): nothing to do.
    mkdir -p /var/lib/arcos
    touch /var/lib/arcos/firstboot-done
    exit 0
fi

mkdir -p /var/lib/arcos
# --force: machine-id already exists on the first boot after an install.
# Prompt for a regular user and a root password (recovery access).
if systemd-firstboot --force --prompt-user --prompt-root-password; then
    # Give the new user sudo (wheel group) - systemd-firstboot doesn't.
    user=$(awk -F: '$3 >= 1000 && $3 < 60000 { print $1; exit }' /etc/passwd)
    if [ -n "$user" ]; then
        usermod -aG wheel "$user"
    fi
    touch /var/lib/arcos/firstboot-done
    exit 0
fi

# Prompt failed or was cancelled - do NOT write the sentinel, so the
# service retries on the next boot.
exit 1
