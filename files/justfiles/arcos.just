# ArcOS - ujust recipes
# This file is copied into the image by the justfiles module and appended to
# the ublue-ujust command set. List all recipes: "ujust"

hello-arcos:
    #!/usr/bin/bash
    echo "Hello from ArcOS! (Hyprland + Caelestia on Fedora Atomic)"

setup-hyprland:
    #!/usr/bin/bash
    # Copy the ArcOS Hyprland defaults to $HOME (never overwrites existing files)
    mkdir -p "$HOME/.config/hypr"
    cp -n /etc/skel/.config/hypr/hyprland.lua "$HOME/.config/hypr/hyprland.lua"
    cp -n /etc/skel/.config/hypr/user.lua "$HOME/.config/hypr/user.lua"
    echo "Done - config is at ~/.config/hypr/"
    echo "ArcOS defaults load from /usr/share/arcos/hypr/; put personal"
    echo "settings into ~/.config/hypr/user.lua (never overwritten)."

setup-shell:
    #!/usr/bin/bash
    # Caelestia is the ArcOS desktop shell.
    # System defaults ship in /etc/xdg/quickshell/caelestia/; personal
    # overrides belong in ~/.config/quickshell/caelestia/ (XDG fallback).
    echo "Caelestia: defaults at /etc/xdg/quickshell/caelestia/"
    echo "           overrides at ~/.config/quickshell/caelestia/"
