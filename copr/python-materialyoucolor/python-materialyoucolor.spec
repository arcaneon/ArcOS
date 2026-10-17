# Material You colour algorithms, used by caelestia-cli to build colour schemes from
# wallpapers. Built with its C++ quantizer extension.

%global pypi_name materialyoucolor

Name:           python-%{pypi_name}
Version:        3.0.4
Release:        1%{?dist}
Summary:        Material You color generation algorithms

License:        MIT
URL:            https://github.com/T-Dynamos/materialyoucolor-python
Source0:        %{url}/archive/v%{version}/%{pypi_name}-%{version}.tar.gz

BuildRequires:  gcc-c++
BuildRequires:  pyproject-rpm-macros
BuildRequires:  python3-devel
BuildRequires:  python3-pip
BuildRequires:  python3-pybind11
BuildRequires:  python3-setuptools
BuildRequires:  python3-wheel

%global _description %{expand:
Material You color generation algorithms (quantization, scoring, dynamic schemes)
for Python, with a C++ quantizer extension.}

%description %_description

%package -n python3-%{pypi_name}
Summary:        %{summary}
Requires:       python3-pillow

%description -n python3-%{pypi_name} %_description

%prep
%autosetup -n %{pypi_name}-python-%{version} -p1

%build
%pyproject_wheel

%install
%pyproject_install
%pyproject_save_files -l %{pypi_name}

%check
# theme_utils imports a string_utils module that upstream doesn't ship (unused by
# caelestia-cli).
%pyproject_check_import -e materialyoucolor.utils.theme_utils

%files -n python3-%{pypi_name} -f %{pyproject_files}
%doc README.md

%changelog
* Fri Oct 16 2026 Christoph Pracht - 3.0.4-1
- Initial package
