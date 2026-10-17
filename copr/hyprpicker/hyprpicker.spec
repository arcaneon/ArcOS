# Colour picker for Wayland. Caelestia binds it to Super+Shift+C (copies the colour to the
# clipboard). Not in Fedora.

Name:           hyprpicker
Version:        0.4.7
Release:        1%{?dist}
Summary:        Wlroots-compatible Wayland colour picker

License:        BSD-3-Clause
URL:            https://github.com/hyprwm/hyprpicker
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  pkgconfig(cairo)
BuildRequires:  pkgconfig(hyprutils)
BuildRequires:  pkgconfig(hyprwayland-scanner)
BuildRequires:  pkgconfig(libjpeg)
BuildRequires:  pkgconfig(pango)
BuildRequires:  pkgconfig(pangocairo)
BuildRequires:  pkgconfig(wayland-client)
BuildRequires:  pkgconfig(wayland-protocols)
BuildRequires:  pkgconfig(xkbcommon)

# Copies the picked colour with wl-copy (-a).
Requires:       wl-clipboard

%description
A colour picker for wlroots-compatible Wayland compositors such as Hyprland: pick a
pixel anywhere on screen and print or copy its colour.

%prep
%autosetup -p1

%build
%cmake
%cmake_build

%install
%cmake_install

%files
%license LICENSE
%doc README.md
%{_bindir}/hyprpicker
%{_mandir}/man1/hyprpicker.1*

%changelog
* Sat Oct 17 2026 Christoph Pracht - 0.4.7-1
- Initial package
