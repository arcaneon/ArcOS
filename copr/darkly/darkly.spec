# Darkly: the Qt widget style Caelestia's qtengine config selects ("style": "Darkly").
# A fork of Lightly/Breeze. Not in Fedora. Qt6 only, and without the KWin window
# decoration (ArcOS runs Hyprland).

Name:           darkly
Version:        0.5.41
Release:        1%{?dist}
Summary:        Modern style for Qt applications

License:        GPL-2.0-or-later
URL:            https://github.com/Bali10050/Darkly
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  extra-cmake-modules
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtbase-private-devel
BuildRequires:  qt6-qtdeclarative-devel
BuildRequires:  kf6-frameworkintegration-devel
BuildRequires:  kf6-kcmutils-devel
BuildRequires:  kf6-kcolorscheme-devel
BuildRequires:  kf6-kconfig-devel
BuildRequires:  kf6-kcoreaddons-devel
BuildRequires:  kf6-kguiaddons-devel
BuildRequires:  kf6-ki18n-devel
BuildRequires:  kf6-kiconthemes-devel
BuildRequires:  kf6-kirigami-devel
BuildRequires:  kf6-kwindowsystem-devel

# The style uses KStyle from frameworkintegration at runtime.
Requires:       kf6-frameworkintegration%{?_isa}

%description
Darkly is a modern style for Qt applications, a fork of Lightly (itself based on
Breeze), with rounded corners, translucency and a configurable look.

%prep
%autosetup -n Darkly-%{version} -p1

%build
%cmake \
    -DBUILD_QT5=OFF \
    -DBUILD_QT6=ON \
    -DWITH_DECORATIONS=OFF \
    -DBUILD_TESTING=OFF \
    -DKDE_INSTALL_USE_QT_SYS_PATHS=ON
%cmake_build

%install
%cmake_install
# Plasma desktop theme, KWin decoration translations (the decoration isn't built) and
# CMake config for other builds: none of it is used on ArcOS.
rm -r %{buildroot}%{_datadir}/plasma %{buildroot}%{_libdir}/cmake/Darkly
rm %{buildroot}%{_datadir}/locale/*/LC_MESSAGES/darkly_kwin_deco.mo
%find_lang darkly_style_config

%files -f darkly_style_config.lang
%license COPYING
%doc README.md
%{_bindir}/darkly-settings6
%{_qt6_plugindir}/styles/darkly6.so
%{_qt6_plugindir}/kstyle_config/darklystyleconfig.so
%{_datadir}/applications/darklystyleconfig.desktop
%{_datadir}/color-schemes/Darkly.colors
%{_datadir}/icons/hicolor/scalable/apps/darkly-settings.svgz
%{_datadir}/kstyle/themes/darkly.themerc

%changelog
* Sat Oct 17 2026 Christoph Pracht - 0.5.41-1
- Initial package
