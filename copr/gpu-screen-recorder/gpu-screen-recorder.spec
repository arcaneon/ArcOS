# Hardware-accelerated screen recorder. `caelestia record` (and its Ctrl+Alt+R / Super+Alt+R
# keybinds) runs it to record a monitor or a region. Not in Fedora.
#
# Built against Fedora's ffmpeg-free headers; at runtime it uses the base image's
# negativo17 ffmpeg (same ABI), which has the H.264/HEVC VA-API and NVENC encoders.
# Monitor/region capture goes through gsr-kms-server, which needs CAP_SYS_ADMIN to read the
# framebuffer; upstream sets it on install, as we do here, so recording doesn't ask for a
# password each time. The NVIDIA suspend modprobe config is left to the base image.
# Upstream's tarballs have no top-level directory.

Name:           gpu-screen-recorder
Version:        6.1.4
Release:        1%{?dist}
Summary:        Hardware-accelerated screen recorder

License:        GPL-3.0-only
URL:            https://git.dec05eba.com/gpu-screen-recorder/about/
Source0:        https://dec05eba.com/snapshot/%{name}.git.%{version}.tar.gz#/%{name}-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  gcc-c++
BuildRequires:  meson
BuildRequires:  systemd-rpm-macros
BuildRequires:  vulkan-headers
BuildRequires:  pkgconfig(dbus-1)
BuildRequires:  pkgconfig(libavcodec)
BuildRequires:  pkgconfig(libavfilter)
BuildRequires:  pkgconfig(libavformat)
BuildRequires:  pkgconfig(libavutil)
BuildRequires:  pkgconfig(libcap)
BuildRequires:  pkgconfig(libdrm)
BuildRequires:  pkgconfig(libpipewire-0.3)
BuildRequires:  pkgconfig(libpulse)
BuildRequires:  pkgconfig(libspa-0.2)
BuildRequires:  pkgconfig(libswresample)
BuildRequires:  pkgconfig(libva)
BuildRequires:  pkgconfig(libva-drm)
BuildRequires:  pkgconfig(wayland-client)
BuildRequires:  pkgconfig(wayland-egl)
BuildRequires:  pkgconfig(wayland-scanner)
BuildRequires:  pkgconfig(x11)
BuildRequires:  pkgconfig(xcomposite)
BuildRequires:  pkgconfig(xdamage)
BuildRequires:  pkgconfig(xfixes)
BuildRequires:  pkgconfig(xrandr)

%description
GPU Screen Recorder records the screen using only the GPU (VA-API, NVENC or Vulkan
video encoding), with minimal impact on system performance. It can record monitors,
regions, windows and desktop-portal streams, with audio, and supports a replay mode
that keeps the last few minutes in memory.

%prep
%autosetup -c -p1

%build
# capabilities: set below with %%caps instead of upstream's post-install setcap.
%meson \
    -Dcapabilities=false \
    -Dnvidia_suspend_fix=false
%meson_build

%install
%meson_install
# Plugin API header: only for building gsr plugins.
rm -r %{buildroot}%{_includedir}/gsr

%post
%systemd_user_post %{name}.service

%preun
%systemd_user_preun %{name}.service

%files
%license LICENSE
%doc README.md
%{_bindir}/%{name}
%{_bindir}/gsr-cli
%caps(cap_sys_admin+ep) %{_bindir}/gsr-kms-server
%{_datadir}/%{name}/
%{_mandir}/man1/%{name}.1*
%{_mandir}/man1/gsr-cli.1*
%{_mandir}/man1/gsr-kms-server.1*
%{_userunitdir}/%{name}.service

%changelog
* Sat Oct 17 2026 Christoph Pracht - 6.1.4-1
- Initial package
