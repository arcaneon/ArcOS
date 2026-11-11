-- ArcOS default Hyprland config: Caelestia's Hyprland config with ArcOS's apps and
-- keybindings.
--
-- Hyprland reads this file when ~/.config/hypr/hyprland.lua doesn't exist, so image
-- updates reach everyone who hasn't made their own copy. Caelestia's modules come from
-- /usr/share/caelestia/hypr (package caelestia-hypr-config). Apps are started through
-- `uwsm app` so they run in the systemd session.
--
-- Per-user tweaks without copying this file (both optional, reloaded with `hyprctl reload`):
--   ~/.config/caelestia/hypr-vars.lua  returns a table overriding Caelestia's variables
--                                      (see /usr/share/caelestia/hypr/variables.lua)
--   ~/.config/caelestia/hypr-user.lua  any extra Hyprland config

local home       = os.getenv("HOME")
local config_dir = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
local caelestia  = "/usr/share/caelestia/hypr"

-- Lookup order: the user's colour scheme (written by `caelestia scheme set`) and override
-- files, then this directory (Hyprland adds it; holds the ArcOS default scheme),
-- then Caelestia's modules.
package.path = config_dir .. "/hypr/?.lua;"
    .. config_dir .. "/caelestia/?.lua;"
    .. package.path .. ";"
    .. caelestia .. "/?.lua;"
    .. caelestia .. "/?/init.lua"

local function require_optional(name)
    local ok, mod = pcall(require, name)
    return ok and mod or nil
end

-- ArcOS's variables, then the user's, on top of Caelestia's.
local vars = require("variables")
local scheme = require("scheme.current")
local arcos_vars = {
    terminal                = "uwsm app -- foot",
    browser                 = "uwsm app -- app.zen_browser.zen.desktop",
    fileExplorer            = "uwsm app -- nautilus --new-window",
    audioSettings           = "uwsm app -- pavucontrol",
    cursorTheme             = "Adwaita",
    sleepGestureCmd         = "systemctl suspend",

    -- The focused window's border is the scheme's secondary colour (purple in ArcOS's
    -- scheme), not Caelestia's primary.
    activeWindowBorderColour = "rgba(" .. scheme.secondary .. "e6)",

    -- ArcOS keybinding table (REQUIREMENTS.md §8); Caelestia's other bindings stay.
    kbTerminal              = "SUPER + Return",
    kbLauncher              = { "SUPER + SUPER_L", "SUPER + Space", "SUPER + D" },
    kbToggleWindowFloating  = "SUPER + V",
    kbMoveWinToWs           = "SUPER + SHIFT",
    kbScreenshot            = "Print",
    kbScreenshotRegion      = { "SHIFT + Print", "SUPER + SHIFT + ALT + S" },
    -- Moved off keys the table uses (Super+V, Super+D); no editor is installed.
    kbClipboard             = "SUPER + SHIFT + V",
    kbCommunicationWs       = "",
    kbEditor                = "",
}
for k, v in pairs(arcos_vars) do
    vars[k] = v
end
local overrides = require_optional("hypr-vars")
if type(overrides) == "table" then
    for k, v in pairs(overrides) do
        vars[k] = v
    end
end

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

require("hyprland.env")
require("hyprland.general")
require("hyprland.input")

-- The keyboard layout chosen in the installer, instead of Caelestia's "us". systemd-localed
-- keeps it (`localectl set-x11-keymap`) in 00-keyboard.conf, or in vconsole.conf as XKB*= lines.
-- hypr-user.lua, loaded last, can still set its own.
do
    local function read(path)
        local f = io.open(path, "r")
        if not f then return "" end
        local text = f:read("a")
        f:close()
        return text
    end
    local xorg = read("/etc/X11/xorg.conf.d/00-keyboard.conf")
    local vconsole = read("/etc/vconsole.conf")
    local function xkb(option, key)
        return xorg:match('Option%s+"' .. option .. '"%s+"([^"]*)"')
            or vconsole:match("%f[%w]" .. key .. '="?([^"\n]*)')
            or ""
    end
    local layout = xkb("XkbLayout", "XKBLAYOUT")
    if layout ~= "" then
        hl.config({
            input = {
                kb_layout  = layout,
                kb_variant = xkb("XkbVariant", "XKBVARIANT"),
                kb_model   = xkb("XkbModel", "XKBMODEL"),
                kb_options = xkb("XkbOptions", "XKBOPTIONS"),
            },
        })
    end
end

require("hyprland.misc")
require("hyprland.animations")
require("hyprland.decoration")
require("hyprland.group")
require("hyprland.rules")
require("hyprland.gestures")
require("hyprland.keybinds")

-- Caelestia's execs.lua has window-sizing listeners we want, and an autostart list for
-- Arch (polkit-gnome, gammastep, ...) we don't. Load it without its autostart.
do
    local on = hl.on
    hl.on = function(event, fn)
        if event ~= "hyprland.start" then
            return on(event, fn)
        end
    end
    require("hyprland.execs")
    hl.on = on
end

-- The polkit agent (hyprpolkitagent) and keyring start as systemd user services.
hl.on("hyprland.start", function()
    hl.exec_cmd("uwsm app -- caelestia shell")
    hl.exec_cmd("uwsm app -- wl-paste --type text --watch cliphist store")
    hl.exec_cmd("uwsm app -- wl-paste --type image --watch cliphist store")
    hl.exec_cmd("/usr/libexec/arcos/arcos-first-login")
end)

hl.bind("SUPER + SHIFT + E", hl.dsp.exec_cmd("uwsm stop"))

hl.config({
    -- Hyprland's own "updated" news and donation screens; ArcOS ships the updates.
    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },
})

require_optional("hypr-user")
