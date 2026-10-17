# Termy: GPU-accelerated terminal built with GPUI. Installed in ArcOS; not the default
# terminal yet (foot is). Rust, built offline from a vendored crate tarball.
#
# Source1 isn't downloadable: scripts/build-rpms.sh generates it from Source0 with
# `cargo vendor` when it's missing from output/sources.

%global upstream_version 1.0.0-rc.4

Name:           termy
Version:        1.0.0~rc.4
Release:        1%{?dist}
Summary:        Fast, minimal GPU-accelerated terminal emulator

# termy: MIT. The rest is the union of the vendored crates' License fields (all of
# vendor/, including crates only used on other platforms), choosing MIT where offered.
License:        MIT AND 0BSD AND Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND BSL-1.0 AND bzip2-1.0.6 AND CC0-1.0 AND CDLA-Permissive-2.0 AND ISC AND MPL-2.0 AND NCSA AND Unicode-3.0 AND Zlib
URL:            https://github.com/lassejlv/termy
Source0:        %{url}/archive/v%{upstream_version}/%{name}-%{upstream_version}.tar.gz
Source1:        %{name}-%{upstream_version}-vendor.tar.xz

BuildRequires:  cargo
BuildRequires:  rust
BuildRequires:  rust-srpm-macros
BuildRequires:  clang-devel
BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  perl
BuildRequires:  pkgconfig(alsa)
BuildRequires:  pkgconfig(fontconfig)
BuildRequires:  pkgconfig(freetype2)
BuildRequires:  pkgconfig(libgit2)
BuildRequires:  pkgconfig(libzstd)
BuildRequires:  pkgconfig(openssl)
BuildRequires:  pkgconfig(sqlite3)
BuildRequires:  pkgconfig(vulkan)
BuildRequires:  pkgconfig(wayland-client)
BuildRequires:  pkgconfig(x11)
BuildRequires:  pkgconfig(x11-xcb)
BuildRequires:  pkgconfig(xcb)
BuildRequires:  pkgconfig(xkbcommon)
BuildRequires:  pkgconfig(xkbcommon-x11)

# GPUI loads these at runtime (dlopen), so rpm can't see them.
Requires:       fontconfig
Requires:       libxkbcommon-x11
Requires:       vulkan-loader

%description
Termy is a fast, minimal terminal emulator built with GPUI (Zed's UI framework) and its
own terminal engine: tabs, a command palette and themes. Includes termy-cli.

%prep
%autosetup -n %{name}-%{upstream_version} -p1 -a1
# Some crates ship executable .rs files; rpm takes their `#![...]` first line for a broken
# shebang when it packages the debug sources.
find vendor -type f -name '*.rs' -exec chmod a-x {} +

%build
export RUSTFLAGS="%{build_rustflags}"
cargo build --release --locked --offline -p termy -p termy_cli

%install
# Upstream's launcher: Termy runs on X11 (Xwayland) unless TERMY_LINUX_BACKEND=wayland.
install -Dpm 0755 target/release/termy %{buildroot}%{_libexecdir}/termy/termy-bin
install -d %{buildroot}%{_bindir}
cat > %{buildroot}%{_bindir}/termy <<'LAUNCHER'
#!/usr/bin/bash
set -euo pipefail

if [[ "${TERMY_LINUX_BACKEND:-x11}" == "x11" && -n "${DISPLAY:-}" ]]; then
    unset WAYLAND_DISPLAY
fi

exec /usr/libexec/termy/termy-bin "$@"
LAUNCHER
chmod 0755 %{buildroot}%{_bindir}/termy
install -Dpm 0755 target/release/termy-cli %{buildroot}%{_bindir}/termy-cli
install -Dpm 0644 scripts/aur/termy.desktop %{buildroot}%{_datadir}/applications/termy.desktop
install -Dpm 0644 assets/termy_icon.png %{buildroot}%{_datadir}/pixmaps/termy.png
# Shell integration (OSC 133 prompt marks), sourced from the user's shell rc file.
install -Dpm 0644 -t %{buildroot}%{_datadir}/termy/shell assets/shell/termy.{bash,fish,zsh}

%files
%license LICENSE
%doc README.md
%{_bindir}/termy
%{_bindir}/termy-cli
%{_libexecdir}/termy/
%{_datadir}/applications/termy.desktop
%{_datadir}/pixmaps/termy.png
%{_datadir}/termy/

%changelog
* Fri Oct 16 2026 Christoph Pracht - 1.0.0~rc.4-1
- Initial package
