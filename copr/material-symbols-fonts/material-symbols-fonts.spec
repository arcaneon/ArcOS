# Google's Material Symbols icon font (Rounded, variable). Caelestia's shell draws its
# icons with it. Not in Fedora. Upstream's repo is several GB, so the files are fetched
# individually at a pinned commit.

%global commit 49d4db35df873165d6bd6ba09b063c7dafbac2f4
%global shortcommit %(c=%{commit}; echo ${c:0:7})
%global commitdate 20261009
%global raw https://raw.githubusercontent.com/google/material-design-icons/%{commit}

Name:           material-symbols-fonts
Version:        0^%{commitdate}git%{shortcommit}
Release:        1%{?dist}
Summary:        Material Symbols icon font (Rounded, variable)

License:        Apache-2.0
URL:            https://github.com/google/material-design-icons
Source0:        %{raw}/variablefont/MaterialSymbolsRounded%%5BFILL,GRAD,opsz,wght%%5D.ttf#/MaterialSymbolsRounded-%{shortcommit}.ttf
Source1:        %{raw}/LICENSE#/material-design-icons-LICENSE-%{shortcommit}

BuildArch:      noarch
BuildRequires:  fonts-rpm-macros

%description
Material Symbols Rounded, Google's variable icon font (fill, grade, optical size and
weight axes).

%prep
%setup -q -c -T
cp -p %{SOURCE1} LICENSE

%build

%install
install -Dpm 0644 %{SOURCE0} "%{buildroot}%{_fontbasedir}/material-symbols/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"

%files
%license LICENSE
%{_fontbasedir}/material-symbols/

%changelog
* Fri Oct 16 2026 Christoph Pracht - 0^20261009git49d4db3-1
- Initial package
