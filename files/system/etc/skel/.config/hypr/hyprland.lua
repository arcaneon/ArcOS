-- ArcOS Hyprland entry point.
-- This file is copied to a new user's home ONCE (first login) and is owned
-- by the user from then on - ArcOS updates never touch it.

-- ArcOS defaults live in /usr/share/arcos/hypr/ and are updated with the
-- image; personal overrides belong in ~/.config/hypr/user.lua.

local home = os.getenv("HOME")
package.path = "/usr/share/arcos/hypr/?.lua;" .. package.path

require("defaults")

if io.open(home .. "/.config/hypr/user.lua") then
    require("user")
end
