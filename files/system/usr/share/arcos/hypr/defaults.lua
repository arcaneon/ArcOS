-- ArcOS Hyprland defaults.
-- This file is owned by the ArcOS image (installed to /usr/share/arcos/hypr/)
-- and is updated with every image update. Do NOT edit it here: personal
-- settings belong in ~/.config/hypr/user.lua, which ArcOS never overwrites.

------------------------------------------
---- MONITOR ----
------------------------------------------
-- Auto-detect resolution and refresh rate from EDID.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

------------------------------------------
---- ENVIRONMENT ----
------------------------------------------
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("SDL_VIDEODRIVER", "wayland,x11")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("_JAVA_AWT_WM_NONREPARENTING", "1")
hl.env("XCURSOR_SIZE", "24")

------------------------------------------
---- AUTOSTART ----
------------------------------------------
hl.on("hyprland.start", function()
    -- XDG autostart (Flatpak apps etc.) is handled by uwsm via systemd,
    -- so only session services are started here.
    -- Polkit authentication agent (graphical password prompts)
    hl.exec_cmd("hyprpolkitagent")
    -- Clipboard history
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    -- Caelestia desktop shell
    hl.exec_cmd("caelestia shell -d")
end)

------------------------------------------
---- KEYBINDINGS ----
------------------------------------------
-- Caelestia registers its actions (launcher, sidebar, lock, session, ...)
-- via the Hyprland global-shortcuts portal; the binds below dispatch to them.
local mainMod = "SUPER"

-- Shell actions (registered by Caelestia)
hl.bind(mainMod .. " + SUPER_L", hl.dsp.global("caelestia:launcher"), { release = true }) -- tap SUPER
hl.bind(mainMod .. " + S",      hl.dsp.global("caelestia:sidebar"))
hl.bind(mainMod .. " + TAB",    hl.dsp.global("caelestia:showall"))
hl.bind(mainMod .. " + N",      hl.dsp.global("caelestia:clearNotifs"))
hl.bind(mainMod .. " + L",      hl.dsp.global("caelestia:lock"))
hl.bind(mainMod .. " + M",      hl.dsp.global("caelestia:session")) -- logout/power menu
hl.bind("Print",                hl.dsp.global("caelestia:screenshot"))

-- Apps and windows
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd("kitty"))
hl.bind(mainMod .. " + Q",      hl.dsp.window.close())
hl.bind(mainMod .. " + V",      hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + F",      hl.dsp.exec_cmd("hyprctl dispatch fullscreen"))

-- Workspaces: SUPER + [0-9] to focus, + SHIFT to move
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Multimedia keys
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl set 5%+"),                          { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"),                         { locked = true, repeating = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

------------------------------------------
---- INPUT ----
------------------------------------------
hl.config({
    input = {
        kb_layout  = "de",
        follow_mouse = 1,
        touchpad = { natural_scroll = true },
    },
})

------------------------------------------
---- LOOK AND FEEL ----
------------------------------------------
hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 10,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(33ccffee)", "rgba(00ff99ee)" }, angle = 45 },
            inactive_border = "rgba(595959aa)",
        },
    },
    decoration = {
        rounding = 8,
        blur     = { enabled = true, size = 3, passes = 1 },
    },
    animations = { enabled = true },
    misc = {
        force_default_wallpaper = -1,
    },
})
