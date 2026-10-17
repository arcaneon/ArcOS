# Hylki: GNOME-native email client (Rust, GTK4, libadwaita, WebKitGTK). ArcOS's email
# app. Upstream ships a Flatpak from its own remote and its own dnf repo; ArcOS builds it
# from source instead (Flathub and our COPR are the only sources). Built offline from a
# vendored crate tarball, which scripts/build-rpms.sh generates (Source1).

%global appid co.hyprlab.Hylki

Name:           hylki
Version:        1.44.0
Release:        1%{?dist}
Summary:        Modern email client for the Linux desktop

# hylki: AGPL-3.0-or-later. The vendored crates are permissively licensed (MIT,
# Apache-2.0, BSD, ISC, Unicode-3.0, Zlib and similar).
License:        AGPL-3.0-or-later AND MIT AND Apache-2.0 AND BSD-3-Clause AND ISC AND Unicode-3.0 AND Zlib
URL:            https://github.com/hyprlab/hylki
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz
Source1:        %{name}-%{version}-vendor.tar.xz

BuildRequires:  cargo
BuildRequires:  rust
BuildRequires:  rust-srpm-macros
BuildRequires:  gcc
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  pkgconfig(cairo)
BuildRequires:  pkgconfig(dbus-1)
BuildRequires:  pkgconfig(gtk4)
BuildRequires:  pkgconfig(libadwaita-1)
BuildRequires:  pkgconfig(openssl)
BuildRequires:  pkgconfig(pango)
BuildRequires:  pkgconfig(poppler-glib)
BuildRequires:  pkgconfig(webkitgtk-6.0)

# Spell checking in the composer.
Recommends:     hunspell-en

%description
Hylki is an email client for the Linux desktop with a three-pane layout, a unified inbox
and OAuth sign-in for common providers. Built with Rust, GTK4 and libadwaita.

%prep
%autosetup -p1 -a1
# Executable .rs files would look like broken scripts to rpm's debug-source packaging.
find vendor -type f -name '*.rs' -exec chmod a-x {} +

%build
export RUSTFLAGS="%{build_rustflags}"
cargo build --release --locked --offline

%install
install -Dpm 0755 target/release/hylki %{buildroot}%{_bindir}/hylki
install -d %{buildroot}%{_datadir}/applications %{buildroot}%{_datadir}/metainfo
msgfmt --desktop --template=data/%{appid}.desktop -d po -o %{buildroot}%{_datadir}/applications/%{appid}.desktop
msgfmt --xml --template=data/%{appid}.metainfo.xml -d po -o %{buildroot}%{_datadir}/metainfo/%{appid}.metainfo.xml
for size in 256x256 512x512; do
    install -Dpm 0644 data/icons/hicolor/${size}/apps/%{appid}.png %{buildroot}%{_datadir}/icons/hicolor/${size}/apps/%{appid}.png
done
install -Dpm 0644 data/icons/hicolor/scalable/apps/%{appid}.svg %{buildroot}%{_datadir}/icons/hicolor/scalable/apps/%{appid}.svg
install -Dpm 0644 data/icons/hicolor/symbolic/apps/%{appid}-symbolic.svg %{buildroot}%{_datadir}/icons/hicolor/symbolic/apps/%{appid}-symbolic.svg
for po in po/*.po; do
    lang=$(basename "${po}" .po)
    install -d %{buildroot}%{_datadir}/locale/${lang}/LC_MESSAGES
    msgfmt -o %{buildroot}%{_datadir}/locale/${lang}/LC_MESSAGES/hylki.mo "${po}"
done
%find_lang %{name}

%files -f %{name}.lang
%license LICENSE
%doc README.md CHANGELOG.md
%{_bindir}/hylki
%{_datadir}/applications/%{appid}.desktop
%{_datadir}/metainfo/%{appid}.metainfo.xml
%{_datadir}/icons/hicolor/*/apps/%{appid}*

%changelog
* Fri Oct 16 2026 Christoph Pracht - 1.44.0-1
- Initial package
