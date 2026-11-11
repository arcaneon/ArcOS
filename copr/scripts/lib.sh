# Shared by build-rpms.sh and copr-submit.sh (sourced, inside the builder container).

# Prints a spec's source package name-version-release, e.g. hyprland-0.56.2-1.fc45.
spec_nvr() {
    rpmspec -q --srpm --qf '%{name}-%{version}-%{release}\n' "$1"
}

# Puts a spec's sources into the directory $2. Local sources live next to the spec (as in
# COPR's layout) and URL sources are downloaded. Rust packages build offline from a
# <name>-<version>-vendor.tar.xz source, made here from Source0 with `cargo vendor`.
fetch_sources() {
    local spec=$1 dest=$2 vendor source0 work
    find "$(dirname "${spec}")" -maxdepth 1 -type f ! -name '*.spec' -exec cp -t "${dest}" {} +
    spectool -g -C "${dest}" "${spec}"
    vendor=$(rpmspec -q --srpm --qf '[%{SOURCE}\n]' "${spec}" | grep -- '-vendor\.tar\.xz$' || true)
    if [[ -n "${vendor}" && ! -e "${dest}/${vendor}" ]]; then
        echo "== vendoring crates into ${vendor}"
        source0=$(rpmspec -P "${spec}" | awk '/^Source0:/ { print $2 }')
        work=$(mktemp -d)
        tar -xf "${dest}/${source0##*/}" -C "${work}"
        (
            cd "${work}"/*/
            mkdir -p .cargo
            cargo vendor --locked --versioned-dirs vendor > .cargo/config.toml
            tar -cJf "${dest}/${vendor}" .cargo vendor
        )
        rm -rf "${work}"
    fi
}
