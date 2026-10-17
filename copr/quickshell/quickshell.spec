# QtQuick toolkit for desktop shells; Caelestia's shell runs on it. We package the commit
# Caelestia's flake.lock pins, which is newer than Fedora's quickshell.
#
# Quickshell uses Qt private APIs, so it requires the exact Qt version it was built
# against. A Fedora Qt update then fails the image build at dependency resolution (rebuild
# this package) instead of shipping a shell that crashes at login.

%global commit 2d3b3e9c70ef380dff751b61d334dc88df016c29
%global shortcommit %(c=%{commit}; echo ${c:0:7})
%global commitdate 20260829

Name:           quickshell
Version:        0.3.1^git%{commitdate}.%{shortcommit}
Release:        1%{?dist}
Summary:        Flexible QtQuick based desktop shell toolkit

# Quickshell: LGPL-3.0-only; LICENSE-GPL covers parts upstream marks as GPL-3.0-only
License:        LGPL-3.0-only AND GPL-3.0-only
URL:            https://quickshell.org
Source0:        https://git.outfoxxed.me/quickshell/quickshell/archive/%{commit}.tar.gz#/%{name}-%{shortcommit}.tar.gz

BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  ninja-build
BuildRequires:  cli11-devel
BuildRequires:  jemalloc-devel
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtbase-private-devel
BuildRequires:  qt6-qtdeclarative-devel
BuildRequires:  qt6-qtshadertools-devel
BuildRequires:  qt6-qtwayland-devel
BuildRequires:  spirv-tools
BuildRequires:  vulkan-headers
BuildRequires:  wayland-devel
BuildRequires:  pkgconfig(egl)
BuildRequires:  pkgconfig(gbm)
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(libdrm)
BuildRequires:  pkgconfig(libpipewire-0.3)
BuildRequires:  pkgconfig(pam)
BuildRequires:  pkgconfig(polkit-agent-1)
BuildRequires:  pkgconfig(wayland-protocols) >= 1.41
BuildRequires:  pkgconfig(xcb)

%{?_qt6:Requires: qt6-qtbase%{?_isa} = %{_qt6_version}}
%{?_qt6:Requires: qt6-qtdeclarative%{?_isa} = %{_qt6_version}}
# SVG images and icons; upstream recommends it as an implicit dependency.
Requires:       qt6-qtsvg%{?_isa}

%description
Quickshell is a toolkit for building status bars, widgets, lockscreens and other
desktop components with QtQuick.

%prep
%autosetup -n %{name} -p1

%build
%cmake -GNinja \
    -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DDISTRIBUTOR="ArcOS (copr:arcaneon/arcos)" \
    -DCRASH_HANDLER=OFF \
    -DINSTALL_QML_PREFIX=%{_lib}/qt6/qml
%cmake_build

%install
%cmake_install

%files
%license LICENSE LICENSE-GPL
%doc README.md
%{_bindir}/quickshell
%{_bindir}/qs
%{_datadir}/applications/org.quickshell.desktop
%{_datadir}/icons/hicolor/scalable/apps/org.quickshell.svg
%{_qt6_qmldir}/Quickshell/

%changelog
* Fri Oct 16 2026 Christoph Pracht - 0.3.1^git20260829.2d3b3e9-1
- Initial package
