# Caelestia: a Quickshell desktop shell (bar, launcher, notifications, OSD, dashboard,
# session menu, lock screen). ArcOS's interim shell until its own GPUI shell exists.
# Installs to /etc/xdg/quickshell/caelestia, so `qs -c caelestia` finds it. Its version
# helper goes to /usr/lib/caelestia, where the shell looks for it (utils/Paths.qml).

# Commit of the v%%{version} tag; shown by the shell's version helper.
%global commit d999d4878ee4cec134168e60d913714566a8cfa6

Name:           caelestia-shell
Version:        2.5.0
Release:        2%{?dist}
Summary:        Desktop shell for Hyprland built on Quickshell

License:        GPL-3.0-only
URL:            https://github.com/caelestia-dots/shell
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  ninja-build
BuildRequires:  aubio-devel
BuildRequires:  libcava-devel
BuildRequires:  libqalculate-devel
BuildRequires:  lm_sensors-devel
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtdeclarative-devel
BuildRequires:  qt6-qtshadertools-devel
BuildRequires:  pkgconfig(libpipewire-0.3)

Requires:       caelestia-cli
Requires:       m3shapes%{?_isa}
Requires:       quickshell%{?_isa}
Requires:       qt6-qtimageformats%{?_isa}
Requires:       aubio
Requires:       brightnessctl
Requires:       ddcutil
Requires:       fish
Requires:       lm_sensors
Requires:       NetworkManager
Requires:       power-profiles-daemon
Requires:       swappy
Requires:       wl-clipboard
# Default player for recordings (general.apps.playback).
Requires:       mpv
# Fonts the shell's QML asks for by name.
Requires:       cascadia-code-nf-fonts
Requires:       google-rubik-fonts
Requires:       material-symbols-fonts

%description
Caelestia is a desktop shell for Hyprland built on Quickshell: bar, app launcher,
notifications, on-screen displays, dashboard, session menu and lock screen, with
Material You colour schemes.

%prep
%autosetup -n shell-%{version} -p1

%build
%cmake -GNinja \
    -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DVERSION=%{version} \
    -DGIT_REVISION=%{commit} \
    -DDISTRIBUTOR="ArcOS (copr:arcaneon/arcos)" \
    -DINSTALL_LIBDIR=%{_prefix}/lib/caelestia \
    -DINSTALL_QMLDIR=%{_lib}/qt6/qml \
    -DINSTALL_QSCONFDIR=%{_sysconfdir}/xdg/quickshell/caelestia
%cmake_build

%install
%cmake_install
# Upstream installs its licence into the config dir; ship it via %%license instead.
rm %{buildroot}%{_sysconfdir}/xdg/quickshell/caelestia/LICENSE

%files
%license LICENSE
%doc README.md
%dir %{_sysconfdir}/xdg/quickshell
%{_sysconfdir}/xdg/quickshell/caelestia/
%{_prefix}/lib/caelestia/
%{_qt6_qmldir}/Caelestia/

%changelog
* Sat Oct 17 2026 Christoph Pracht - 2.5.0-2
- Require mpv, the default player for recordings

* Fri Oct 16 2026 Christoph Pracht - 2.5.0-1
- Initial package
