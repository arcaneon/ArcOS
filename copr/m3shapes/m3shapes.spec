# Material 3 shapes and morphing as a QML module (M3Shapes), used by Caelestia's shell.
# Upstream has no releases; we package the commit Caelestia's flake.lock pins.

%global commit 32ad9ce328bb77ed349b40a3be10ee9ea610b8ab
%global shortcommit %(c=%{commit}; echo ${c:0:7})
%global commitdate 20260828

Name:           m3shapes
Version:        1.0.0^git%{commitdate}.%{shortcommit}
Release:        1%{?dist}
Summary:        Material 3 shapes for QML

License:        Apache-2.0
URL:            https://github.com/soramanew/m3shapes
Source0:        %{url}/archive/%{commit}/%{name}-%{commit}.tar.gz

BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtdeclarative-devel
BuildRequires:  qt6-qtshadertools-devel

Requires:       qt6-qtdeclarative%{?_isa}

%description
Material 3 shapes (rounded polygons and shape morphing) as the M3Shapes QML module.

%prep
%autosetup -n %{name}-%{commit} -p1

%build
%cmake -DINSTALL_QMLDIR=%{_lib}/qt6/qml
%cmake_build

%install
%cmake_install

%files
%license LICENSE
%doc README.md
%{_qt6_qmldir}/M3Shapes/

%changelog
* Fri Oct 16 2026 Christoph Pracht - 1.0.0^git20260828.32ad9ce-1
- Initial package
