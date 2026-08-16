# Arcos - ujust recipes
# This file is copied into the image by the justfiles module and appended to
# the ublue-ujust command set. List all recipes: "ujust"

hello-arcos:
    #!/usr/bin/bash
    echo "Hello from Arcos! (Hyprland + QuickShell on Fedora Atomic)"

setup-hyprland:
    #!/usr/bin/bash
    # Copy the default Hyprland config to $HOME (never overwrites)
    mkdir -p "$HOME/.config/hypr"
    cp -n /etc/skel/.config/hypr/hyprland.conf "$HOME/.config/hypr/hyprland.conf"
    echo "Done - config is at ~/.config/hypr/hyprland.conf"

setup-shell:
    #!/usr/bin/bash
    # Caelestia shell (desktop shell based on QuickShell)
    echo "Caelestia integration is in progress - see CHECKLIST.md, section 4."
    echo "Planned: caelestia-shell + caelestia-cli as RPMs (from our own COPR)."
