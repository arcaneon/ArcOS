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

smoke-test:
    #!/usr/bin/bash
    set -euo pipefail
    # ArcOS smoke test: checks the essential session components.
    # Run inside the ArcOS VM as the desktop user after first boot.

    check() {
        # $1 = label, the rest = command to run
        local label="$1"
        shift
        if "$@" >/dev/null 2>&1; then
            echo "PASS  $label"
        else
            echo "FAIL  $label"
            failures=$((failures + 1))
        fi
    }

    failures=0

    check "greetd is active" systemctl is-active greetd.service
    check "auto-login config exists" test -f /etc/greetd/config.toml
    check "graphical login session" sh -c "loginctl list-sessions --no-legend | grep -q seat0"
    check "Hyprland is running" pgrep -x Hyprland
    check "Caelestia is running" pgrep -f "caelestia shell"
    check "polkit agent is running" pgrep -x hyprpolkitagent
    check "keyd is active" systemctl is-active keyd.service
    check "foot terminal is installed" command -v foot
    check "Hyprland portal is installed" command -v xdg-desktop-portal-hyprland
    check "PipeWire is running" pgrep -x pipewire
    check "CaskaydiaCove font is installed" sh -c "fc-list | grep -qi CaskaydiaCove"
    check "Rubik font is installed" sh -c "fc-list | grep -qi Rubik"
    check "clipboard watchers are running" pgrep -f "cliphist store"

    echo "----"
    if [ "$failures" -eq 0 ]; then
        echo "Smoke test: all checks passed."
    else
        echo "Smoke test: $failures check(s) FAILED."
        exit 1
    fi
