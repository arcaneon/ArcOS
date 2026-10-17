# Changes the folder colour of the Papirus icon theme. caelestia-cli runs it on every
# colour-scheme change to match the scheme's primary colour. Not in Fedora.
#
# On ArcOS /usr is read-only, so it can only recolour a copy of Papirus in the user's
# ~/.local/share/icons, not the system theme (Caelestia's `sudo -n` call can't either).

Name:           papirus-folders
Version:        1.14.0
Release:        1%{?dist}
Summary:        Change the folder colour of the Papirus icon theme

License:        MIT
URL:            https://github.com/PapirusDevelopmentTeam/papirus-folders
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz

BuildArch:      noarch

BuildRequires:  make

Requires:       bash
Requires:       gtk-update-icon-cache
Requires:       papirus-icon-theme

%description
papirus-folders changes the colour of folder icons in the Papirus icon theme and its
variants (Papirus-Dark, Papirus-Light), choosing from Papirus's set of folder colours.

%prep
%autosetup -p1

%build

%install
%make_install PREFIX=%{_prefix} ZSHCOMPDIR=%{zsh_completions_dir}

%files
%license LICENSE
%doc README.md
%{_bindir}/%{name}
%{bash_completions_dir}/%{name}
%{zsh_completions_dir}/_%{name}

%changelog
* Sat Oct 17 2026 Christoph Pracht - 1.14.0-1
- Initial package
