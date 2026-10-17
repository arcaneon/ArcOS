# Control script for the Caelestia desktop: starts the shell, switches colour schemes and
# wallpapers, takes screenshots, clipboard and emoji pickers.

Name:           caelestia-cli
Version:        1.1.3
Release:        3%{?dist}
Summary:        Control script for the Caelestia shell

License:        GPL-3.0-only
URL:            https://github.com/caelestia-dots/cli
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz
# ArcOS's default colour scheme (`caelestia scheme set --name arcos`): grayscale with neon
# lime and purple accents.
Source1:        arcos-dark.txt

BuildArch:      noarch
BuildRequires:  pyproject-rpm-macros
BuildRequires:  python3-devel >= 3.13
BuildRequires:  python3-hatch-vcs
BuildRequires:  python3-hatchling
BuildRequires:  python3-pip
BuildRequires:  fish
# For the import check.
BuildRequires:  python3-materialyoucolor
BuildRequires:  python3-pillow

Requires:       python3-materialyoucolor
Requires:       python3-pillow
# Tools the subcommands run.
Requires:       cliphist
Requires:       dconf
Requires:       fuzzel
Requires:       glib2
Requires:       grim
Requires:       libnotify
Requires:       psmisc
Requires:       slurp
Requires:       swappy
Requires:       wl-clipboard
Requires:       xdg-utils
# `caelestia record`.
Requires:       gpu-screen-recorder
# What the theme configs it writes name: the Qt platform theme (Caelestia sets
# QT_QPA_PLATFORMTHEME=qtengine), Qt style, icon theme and GTK theme.
Requires:       qtengine
Requires:       darkly
Requires:       papirus-icon-theme
Requires:       adw-gtk3-theme
# Recolours Papirus's folders to match the scheme.
Requires:       papirus-folders
# Not packaged: dart-sass (Discord theme; needs the Dart SDK, which Fedora doesn't have).

%description
The main control script for the Caelestia shell and desktop: starts the shell, applies
colour schemes and wallpapers across apps, takes screenshots and recordings, and
provides clipboard and emoji pickers.

%prep
%autosetup -n cli-%{version} -p1

%build
# The tarball has no git metadata for hatch-vcs.
export SETUPTOOLS_SCM_PRETEND_VERSION=%{version}
%pyproject_wheel

%install
%pyproject_install
%pyproject_save_files caelestia
install -Dpm 0644 completions/caelestia.fish %{buildroot}%{fish_completions_dir}/caelestia.fish
install -Dpm 0644 %{SOURCE1} %{buildroot}%{python3_sitelib}/caelestia/data/schemes/arcos/default/dark.txt

%check
%pyproject_check_import

%files -f %{pyproject_files}
%license LICENSE
%doc README.md
%{_bindir}/caelestia
%{fish_completions_dir}/caelestia.fish
%{python3_sitelib}/caelestia/data/schemes/arcos/

%changelog
* Sat Oct 17 2026 Christoph Pracht - 1.1.3-3
- Require the Qt/GTK theming packages its theme configs name
- Require gpu-screen-recorder and papirus-folders

* Fri Oct 16 2026 Christoph Pracht - 1.1.3-2
- Add the ArcOS colour scheme

* Fri Oct 16 2026 Christoph Pracht - 1.1.3-1
- Initial package
