# Starship: cross-shell prompt; ArcOS's zsh prompt. Not in Fedora. Rust, built offline
# from a vendored crate tarball.
#
# Source1 isn't downloadable: scripts/build-rpms.sh generates it from Source0 with
# `cargo vendor` when it's missing from output/sources.

Name:           starship
Version:        1.27.0
Release:        1%{?dist}
Summary:        Minimal, fast and customizable prompt for any shell

# starship: ISC. The rest is the union of the vendored crates' License fields (all of
# vendor/, including crates only used on other platforms), choosing MIT where offered.
License:        ISC AND MIT AND Apache-2.0 AND BSD-3-Clause AND CC0-1.0 AND MPL-2.0 AND Unicode-3.0 AND Unlicense AND WTFPL AND Zlib
URL:            https://github.com/starship/starship
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz
Source1:        %{name}-%{version}-vendor.tar.xz

BuildRequires:  cargo >= 1.95
BuildRequires:  rust >= 1.95
BuildRequires:  gcc
BuildRequires:  rust-srpm-macros

%global debug_package %{nil}

%description
Starship is a minimal, fast and customizable prompt for any shell, showing the
information you need (git status, language versions, command duration, ...) while
staying out of the way.

%prep
%autosetup -p1 -a1

%build
export RUSTFLAGS="%{build_rustflags}"
cargo build --release --locked --offline
for sh in bash fish zsh; do
    target/release/starship completions ${sh} > completions.${sh}
done

%install
install -Dpm 0755 target/release/starship %{buildroot}%{_bindir}/starship
install -Dpm 0644 completions.bash %{buildroot}%{bash_completions_dir}/starship
install -Dpm 0644 completions.fish %{buildroot}%{fish_completions_dir}/starship.fish
install -Dpm 0644 completions.zsh %{buildroot}%{zsh_completions_dir}/_starship

%files
%license LICENSE
%doc README.md CHANGELOG.md
%{_bindir}/starship
%{bash_completions_dir}/starship
%{fish_completions_dir}/starship.fish
%{zsh_completions_dir}/_starship

%changelog
* Sat Oct 17 2026 Christoph Pracht - 1.27.0-1
- Initial package
