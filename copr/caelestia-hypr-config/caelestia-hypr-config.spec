# Caelestia's Hyprland configuration (Lua modules from the caelestia-dots repo), installed
# as a library under /usr/share/caelestia/hypr. A distribution's own hyprland.lua puts it
# on Lua's package.path, overrides its variables and requires the modules; it is not
# a complete config on its own. Upstream has no releases; we package a pinned commit.

%global commit f4bb062cc3c617f0fa16525a365097c9e4684d83
%global shortcommit %(c=%{commit}; echo ${c:0:7})
%global commitdate 20261012

Name:           caelestia-hypr-config
Version:        0^%{commitdate}git%{shortcommit}
Release:        2%{?dist}
Summary:        Caelestia's Hyprland configuration modules

License:        GPL-3.0-only
URL:            https://github.com/caelestia-dots/caelestia
Source0:        %{url}/archive/%{commit}/caelestia-%{commit}.tar.gz

BuildArch:      noarch

Requires:       caelestia-shell
Requires:       hyprland >= 0.56
# Colour picker keybind (Super+Shift+C).
Requires:       hyprpicker

%description
The Hyprland configuration from Caelestia's dotfiles (keybindings, window rules,
animations, decoration, input and autostart) as Lua modules, for use from a system
or user hyprland.lua.

%prep
%autosetup -n caelestia-%{commit} -p1

%build

%install
install -d %{buildroot}%{_datadir}/caelestia
cp -a hypr %{buildroot}%{_datadir}/caelestia/

%files
%license LICENSE
%doc README.md
%dir %{_datadir}/caelestia
%{_datadir}/caelestia/hypr/

%changelog
* Sat Oct 17 2026 Christoph Pracht - 0^20261012gitf4bb062-2
- Require hyprpicker for the colour picker keybind

* Fri Oct 16 2026 Christoph Pracht - 0^20261012gitf4bb062-1
- Initial package
