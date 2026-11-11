# Build environment for ArcOS's RPMs (see build-rpms.sh) and COPR uploads (copr-submit.sh).
# cargo is here for vendoring Rust crates; jq and copr-cli for talking to COPR.
FROM registry.fedoraproject.org/fedora:45
RUN dnf5 -y install rpm-build rpmdevtools createrepo_c 'dnf5-command(builddep)' \
        cargo jq copr-cli && dnf5 clean all
