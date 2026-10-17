# Terminal file manager; ArcOS's default file explorer (Super+E, inode/directory) until
# the GPUI file explorer exists. Rust, built offline from a vendored crate tarball.
#
# Source1 isn't downloadable: scripts/build-rpms.sh generates it from Source0 with
# `cargo vendor` (including cargo's source-replacement config for the vendored and git
# crates) when it's missing from output/sources.

Name:           yazi
Version:        26.9.1
Release:        1%{?dist}
Summary:        Blazing fast terminal file manager

# yazi: MIT. The rest is the union of the vendored crates' License fields (all of vendor/,
# including crates only used on other platforms), choosing MIT where a crate offers it.
License:        MIT AND Apache-2.0 AND BSD-3-Clause AND BSL-1.0 AND BlueOak-1.0.0 AND CC0-1.0 AND CDLA-Permissive-2.0 AND ISC AND MPL-2.0 AND Unicode-3.0 AND Zlib
URL:            https://github.com/sxyazi/yazi
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz
Source1:        %{name}-%{version}-vendor.tar.xz

BuildRequires:  cargo >= 1.95
BuildRequires:  rust >= 1.95
BuildRequires:  gcc
BuildRequires:  rust-srpm-macros

# Previewers and helpers yazi uses when they're installed.
Recommends:     7zip
Recommends:     fd-find
Recommends:     file
Recommends:     fzf
Recommends:     ImageMagick
Recommends:     jq
Recommends:     poppler-utils
Recommends:     ripgrep
Recommends:     wl-clipboard
Recommends:     zoxide

# Upstream builds with panic=abort and strip=true; there's no debuginfo to extract.
%global debug_package %{nil}

%description
Yazi is a terminal file manager written in Rust, based on non-blocking async I/O, with
image previews, a plugin system and a task scheduler. Includes `ya`, its plugin and
package manager.

%prep
%autosetup -p1 -a1

%build
export RUSTFLAGS="%{build_rustflags}"
export YAZI_GEN_COMPLETIONS=1
export YAZI_NO_GITCL=1
cargo build --release --locked --offline

%install
install -Dpm 0755 target/release/yazi %{buildroot}%{_bindir}/yazi
install -Dpm 0755 target/release/ya %{buildroot}%{_bindir}/ya
install -Dpm 0644 assets/yazi.desktop %{buildroot}%{_datadir}/applications/yazi.desktop
install -Dpm 0644 assets/logo.png %{buildroot}%{_datadir}/pixmaps/yazi.png
for bin in yazi ya; do
    dir=$([ "${bin}" = yazi ] && echo yazi-boot || echo yazi-cli)/completions
    install -Dpm 0644 ${dir}/${bin}.bash %{buildroot}%{bash_completions_dir}/${bin}
    install -Dpm 0644 ${dir}/${bin}.fish %{buildroot}%{fish_completions_dir}/${bin}.fish
    install -Dpm 0644 ${dir}/_${bin} %{buildroot}%{zsh_completions_dir}/_${bin}
done

%files
%license LICENSE LICENSE-ICONS
%doc README.md CHANGELOG.md
%{_bindir}/yazi
%{_bindir}/ya
%{_datadir}/applications/yazi.desktop
%{_datadir}/pixmaps/yazi.png
%{bash_completions_dir}/yazi
%{bash_completions_dir}/ya
%{fish_completions_dir}/yazi.fish
%{fish_completions_dir}/ya.fish
%{zsh_completions_dir}/_yazi
%{zsh_completions_dir}/_ya

%changelog
* Fri Oct 16 2026 Christoph Pracht - 26.9.1-1
- Initial package
