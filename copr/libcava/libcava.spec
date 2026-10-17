# Audio visualizer library (cavacore) from the LukashonakV fork of cava. Caelestia's
# shell links it for its visualizer. Fedora's cava package is only the terminal app.

Name:           libcava
Version:        1.0.0
Release:        1%{?dist}
Summary:        Console-based audio visualizer library

License:        MIT
URL:            https://github.com/LukashonakV/cava
Source0:        %{url}/archive/%{version}/cava-%{version}.tar.gz

# Its config and shader files are embedded with relative `.incbin` paths, which the LTO
# link step can't resolve.
%global _lto_cflags %{nil}

BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  iniparser-devel
BuildRequires:  pkgconfig(alsa)
BuildRequires:  pkgconfig(fftw3)
BuildRequires:  pkgconfig(libpipewire-0.3)
BuildRequires:  pkgconfig(libpulse)
BuildRequires:  pkgconfig(libpulse-simple)

%description
The cava audio visualizer as a shared library (cavacore plus its audio inputs).

%package devel
Summary:        Development files for %{name}
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and pkg-config file for %{name}.

%prep
%autosetup -n cava-%{version} -p1

%build
%meson \
    -Dbuild_target=lib \
    -Dcava_font=false \
    -Dinput_portaudio=disabled \
    -Dinput_sndio=disabled \
    -Dinput_oss=disabled \
    -Dinput_jack=disabled \
    -Doutput_sdl=disabled \
    -Doutput_sdl_glsl=disabled \
    -Doutput_ncurses=disabled
%meson_build

%install
%meson_install

%files
%license LICENSE
%doc README.md CAVACORE.md
%{_libdir}/libcava.so.1{,.*}

%files devel
%{_includedir}/cava/
%{_libdir}/libcava.so
%{_libdir}/pkgconfig/libcava.pc

%changelog
* Fri Oct 16 2026 Christoph Pracht - 1.0.0-1
- Initial package
