# Key remapping daemon (evdev/uinput, works on the console and in every compositor).
# ArcOS uses it for Space as Ctrl when held (/etc/keyd/default.conf). Not in Fedora.

Name:           keyd
Version:        2.6.0
Release:        1%{?dist}
Summary:        Key remapping daemon for Linux

License:        MIT
URL:            https://github.com/rvaiya/keyd
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  systemd-rpm-macros

%description
keyd remaps keys at the input-device level using evdev and uinput, so its layers,
overloads and macros work the same on the console, in Wayland compositors and in X.

%prep
%autosetup -p1

%build
# Fedora's CFLAGS/LDFLAGS come from the environment; the Makefile appends them to its own.
%make_build PREFIX=%{_prefix}

%install
# Upstream's `make install` runs groupadd; install the files by hand and let the
# sysusers.d file create the group.
install -Dpm 0755 bin/keyd %{buildroot}%{_bindir}/keyd
install -Dpm 0755 bin/keyd-application-mapper %{buildroot}%{_bindir}/keyd-application-mapper
sed -e 's#@PREFIX@#%{_prefix}#' keyd.service.in > keyd.service
install -Dpm 0644 keyd.service %{buildroot}%{_unitdir}/keyd.service
install -Dpm 0644 data/sysusers.d %{buildroot}%{_sysusersdir}/keyd.conf
install -d %{buildroot}%{_sysconfdir}/keyd
install -d %{buildroot}%{_datadir}/keyd/layouts
install -pm 0644 layouts/* %{buildroot}%{_datadir}/keyd/layouts/
install -pm 0644 data/keyd.compose %{buildroot}%{_datadir}/keyd/
install -Dpm 0644 -t %{buildroot}%{_mandir}/man1 data/keyd.1.gz data/keyd-application-mapper.1.gz

%post
%systemd_post keyd.service

%preun
%systemd_preun keyd.service

%postun
%systemd_postun_with_restart keyd.service

%files
%license LICENSE
%doc README.md docs/*.md examples
%{_bindir}/keyd
%{_bindir}/keyd-application-mapper
%{_unitdir}/keyd.service
%{_sysusersdir}/keyd.conf
%dir %{_sysconfdir}/keyd
%{_datadir}/keyd/
%{_mandir}/man1/keyd.1*
%{_mandir}/man1/keyd-application-mapper.1*

%changelog
* Fri Oct 16 2026 Christoph Pracht - 2.6.0-1
- Initial package
