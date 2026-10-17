# Paper Mono, a monospace font by Paper (based on Geist Mono). ArcOS's terminal font.
# Not in Fedora. The nerd subpackage is Paper Mono patched with the Nerd Fonts glyphs
# (powerline separators, file and language icons) for prompts like Starship; Paper Mono's
# license has no Reserved Font Name, so the patched font may keep the name.

%global nerd_version 3.5.1

Name:           paper-mono-fonts
Version:        1.000
Release:        2%{?dist}
Summary:        Paper Mono monospace font

License:        OFL-1.1
URL:            https://github.com/paper-design/paper-mono
Source0:        %{url}/releases/download/v%{version}/paper-mono-v%{version}.zip
Source1:        https://github.com/ryanoasis/nerd-fonts/releases/download/v%{nerd_version}/FontPatcher.zip#/nerd-fonts-FontPatcher-%{nerd_version}.zip

BuildArch:      noarch
BuildRequires:  fonts-rpm-macros
BuildRequires:  unzip
BuildRequires:  fontforge
BuildRequires:  python3-fontforge

%description
Paper Mono is a monospace typeface by Paper, based on Geist Mono, in eight weights.

%package -n paper-mono-nerd-fonts
Summary:        Paper Mono patched with Nerd Fonts glyphs
# Paper Mono: OFL-1.1. The added glyph sets (see nerd-fonts/src/glyphs/README.md):
# OFL-1.1, MIT, CC-BY-4.0 (Codicons, Font Awesome), Apache-2.0 (Material Design) and
# Unlicense (Font Logos).
License:        OFL-1.1 AND MIT AND CC-BY-4.0 AND Apache-2.0 AND Unlicense

%description -n paper-mono-nerd-fonts
Paper Mono patched with the Nerd Fonts glyph set (powerline symbols, devicons, Font
Awesome, Material Design icons, ...), as the family "PaperMono Nerd Font".

%prep
%autosetup -n paper-mono-v%{version}
mkdir nerd-fonts nerd-licenses
unzip -q %{SOURCE1} -d nerd-fonts
for f in nerd-fonts/src/glyphs/*/LICENSE*; do
    set=${f%/*}
    cp -p "${f}" "nerd-licenses/${set##*/}-${f##*/}"
done
cp -p nerd-fonts/src/glyphs/README.md nerd-licenses/glyph-sets.md

%build
for ttf in fonts/ttf/*.ttf; do
    fontforge -quiet -script nerd-fonts/font-patcher --complete --no-progressbars \
        --outputdir nerd "${ttf}"
done

%install
install -Dpm 0644 -t %{buildroot}%{_fontbasedir}/paper-mono fonts/otf/*.otf
install -Dpm 0644 -t %{buildroot}%{_fontbasedir}/paper-mono-nerd nerd/*.ttf

%files
%license OFL.txt
%{_fontbasedir}/paper-mono/

%files -n paper-mono-nerd-fonts
%license OFL.txt nerd-licenses/*
%{_fontbasedir}/paper-mono-nerd/

%changelog
* Sat Oct 17 2026 Christoph Pracht - 1.000-2
- Add paper-mono-nerd-fonts, patched with the Nerd Fonts patcher 3.5.1

* Fri Oct 16 2026 Christoph Pracht - 1.000-1
- Initial package
