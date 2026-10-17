# Qt platform theme configured from a JSON file. Caelestia sets QT_QPA_PLATFORMTHEME=qtengine
# and writes ~/.config/qtengine/config.json (colour scheme, icon theme, style, fonts), so
# without it Qt apps, including the shell itself, ignore Caelestia's theming. Not in Fedora.
# Qt6 only: nothing on ArcOS needs the Qt5 plugin.
#
# The plugin uses Qt private APIs, so it requires the exact Qt version it was built
# against. A Fedora Qt update then fails the image build at dependency resolution (rebuild
# this package) instead of leaving Qt apps unthemed.

Name:           qtengine
Version:        0.2.2
Release:        1%{?dist}
Summary:        Qt platform theme configured with a JSON file

License:        BSD-2-Clause
URL:            https://github.com/kossLAN/qtengine
Source0:        %{url}/archive/%{version}/%{name}-%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  extra-cmake-modules
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtbase-private-devel
BuildRequires:  qt6-qtdeclarative-devel
BuildRequires:  kf6-kconfig-devel
BuildRequires:  kf6-kcolorscheme-devel
BuildRequires:  kf6-kiconthemes-devel

%{?_qt6:Requires: qt6-qtbase%{?_isa} = %{_qt6_version}}

%description
qtengine is a Qt platform theme that reads its colour scheme (KDE .colors format),
icon theme, widget style and fonts from a JSON config file.

%prep
%autosetup -p1

%build
%cmake \
    -DBUILD_QT5=OFF \
    -DQT6_PLUGINDIR=%{_qt6_plugindir}
%cmake_build

%install
%cmake_install

%files
%license LICENSE
%doc README.md
%{_libdir}/libqt6engine-common.so
%{_qt6_plugindir}/platformthemes/libqt6engine-plugin.so
%{_qt6_plugindir}/styles/libqt6engine-style.so

%changelog
* Sat Oct 17 2026 Christoph Pracht - 0.2.2-1
- Initial package
