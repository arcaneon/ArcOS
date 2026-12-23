#!/usr/bin/bash
# Shared helpers for building rootless, SELinux-labeled EROFS systemd-sysext images.
# Sourced by build-cuda.sh and build-rocm.sh inside a container based on `arcos`.
set -xeuo pipefail
umask 022

SYSEXT_ROOTFS=/out/rootfs

# Install erofs-utils before snapshotting so builder tools never leak into the sysext delta.
sysext_snapshot_before() {
    dnf5 -y install --repo=fedora --repo=updates --setopt=install_weak_deps=False erofs-utils
    rpm -q kernel-core > /tmp/sysext.kernel-before
    rpm -qa --qf '%{NEVRA}\n' | sort > /tmp/sysext.rpms-before
    rpm -qa --qf '%{NAME}.%{ARCH}\n' | sort -u > /tmp/sysext.rpm-names-before
    find /usr -mindepth 1 -printf '%P\n' | sort > /tmp/sysext.usr-before
    mkdir -p "${SYSEXT_ROOTFS}"
}

# Copy every `/usr` path added by newly installed RPMs into $SYSEXT_ROOTFS.
# Fails if any pre-existing base OS RPM was upgraded (which would shadow future OS updates).
# Optional argument: regex (grep -Ev) to omit from `/usr` (e.g. '^local(/|$)').
sysext_extract_delta() {
    local exclude_re="${1:-}"

    # Compute toolkits are pure userspace; the base kernel must never change.
    [[ "$(rpm -q kernel-core)" == "$(cat /tmp/sysext.kernel-before)" ]] || {
        echo "kernel changed during sysext build" >&2
        exit 1
    }

    rpm -qa --qf '%{NEVRA}\n' | sort > /tmp/sysext.rpms-after
    comm -13 /tmp/sysext.rpms-before /tmp/sysext.rpms-after > /tmp/sysext.rpms-delta

    # Refuse to capture upgraded base-OS packages: overlaying old copies in a sysext would
    # shadow later Fedora security updates to those base packages.
    if [[ -s /tmp/sysext.rpms-delta ]]; then
        xargs -a /tmp/sysext.rpms-delta rpm -q --qf '%{NAME}.%{ARCH}\n' | sort -u > /tmp/sysext.rpm-names-delta
        comm -12 /tmp/sysext.rpm-names-before /tmp/sysext.rpm-names-delta > /tmp/sysext.rpm-upgraded
        if [[ -s /tmp/sysext.rpm-upgraded ]]; then
            echo "sysext transaction upgraded pre-existing base OS packages (would shadow OS updates):" >&2
            cat /tmp/sysext.rpm-upgraded >&2
            exit 1
        fi
    fi

    find /usr -mindepth 1 -printf '%P\n' | sort > /tmp/sysext.usr-after

    # 1. All newly created paths under /usr (files, symlinks, directories — including %post outputs).
    comm -13 /tmp/sysext.usr-before /tmp/sysext.usr-after > /tmp/sysext.delta-raw

    # 2. Any non-directory `/usr` files owned by newly installed RPMs. Normalize Fedora 42+
    #    merged `/usr/sbin/...` paths to `bin/...` so duplicate sbin/bin entries never collide.
    if [[ -s /tmp/sysext.rpms-delta ]]; then
        xargs -a /tmp/sysext.rpms-delta rpm -ql \
            | sed -n 's|^/usr/||p' \
            | sed 's|^sbin/|bin/|' \
            | while IFS= read -r rel; do
                if [[ -e "/usr/${rel}" || -L "/usr/${rel}" ]] && [[ ! -d "/usr/${rel}" || -L "/usr/${rel}" ]]; then
                    printf '%s\n' "${rel}"
                fi
            done >> /tmp/sysext.delta-raw
    fi

    sed 's|^sbin/|bin/|' /tmp/sysext.delta-raw | sort -u > /tmp/sysext.delta-paths
    if [[ -n "${exclude_re}" ]]; then
        grep -Ev "${exclude_re}" /tmp/sysext.delta-paths > /tmp/sysext.delta-filtered || true
        mv /tmp/sysext.delta-filtered /tmp/sysext.delta-paths
    fi

    [[ -s /tmp/sysext.delta-paths ]] || {
        echo "no /usr delta files collected" >&2
        exit 1
    }

    sed 's|^|usr/|' /tmp/sysext.delta-paths > /tmp/sysext.tar-list
    tar -C / --no-recursion --files-from=/tmp/sysext.tar-list -cf - | tar -C "${SYSEXT_ROOTFS}" -xf -
}

# Rewrite any symlink in $SYSEXT_ROOTFS/usr pointing through /etc/alternatives (which sysext
# does not merge) or /usr/local/cuda* to its resolved /usr/... target. Call BEFORE moving
# relocated trees out of the builder filesystem if alternatives point into them.
sysext_resolve_alternatives() {
    while IFS= read -r -d '' link; do
        local target resolved
        target=$(readlink "${link}")
        if [[ "${target}" == /etc/alternatives/* ]]; then
            resolved=$(readlink -f "${target}" || true)
            resolved="${resolved/#\/var\/usrlocal\/cuda/\/usr\/lib\/cuda}"
            resolved="${resolved/#\/usr\/local\/cuda/\/usr\/lib\/cuda}"
            [[ "${resolved}" == /usr/* ]] || {
                echo "unresolvable alternatives symlink: ${link} -> ${target} (${resolved})" >&2
                exit 1
            }
            ln -sfn "${resolved}" "${link}"
        elif [[ "${target}" == /usr/local/cuda* || "${target}" == /var/usrlocal/cuda* ]]; then
            resolved="${target/#\/var\/usrlocal\/cuda/\/usr\/lib\/cuda}"
            resolved="${resolved/#\/usr\/local\/cuda/\/usr\/lib\/cuda}"
            ln -sfn "${resolved}" "${link}"
        fi
    done < <(find "${SYSEXT_ROOTFS}/usr" -type l -print0)
}

# Validate $SYSEXT_ROOTFS, write extension-release, pack EROFS with SELinux labels, and verify.
# Usage: sysext_validate_and_pack <name> <probe_path_in_erofs>
sysext_validate_and_pack() {
    local name=$1
    local probe=$2
    local version_id raw sha

    # shellcheck disable=SC1091
    version_id=$(. /usr/lib/os-release && printf '%s' "${VERSION_ID}")
    [[ -n "${version_id}" ]] || { echo "could not read VERSION_ID from /usr/lib/os-release" >&2; exit 1; }

    # Merge any remaining /usr/sbin entries into /usr/bin (Fedora 42+ sbin merge).
    if [[ -d "${SYSEXT_ROOTFS}/usr/sbin" ]]; then
        mkdir -p "${SYSEXT_ROOTFS}/usr/bin"
        cp -a --no-clobber "${SYSEXT_ROOTFS}/usr/sbin"/. "${SYSEXT_ROOTFS}/usr/bin/"
        rm -rf "${SYSEXT_ROOTFS}/usr/sbin"
    fi

    sysext_resolve_alternatives

    # Write systemd extension-release metadata (must match image basename arcos-${name}).
    install -d -m 0755 "${SYSEXT_ROOTFS}/usr/lib/extension-release.d"
    cat > "${SYSEXT_ROOTFS}/usr/lib/extension-release.d/extension-release.arcos-${name}" <<EOF
ID=fedora
VERSION_ID=${version_id}
ARCHITECTURE=x86-64
EXTENSION_RELOAD_MANAGER=0
EOF

    # Strict tree validation: sysext merges ONLY /usr and must never ship os-release, kernel
    # modules, /usr/local, /usr/sbin, or setuid/setgid binaries.
    local top_entries
    top_entries=$(find "${SYSEXT_ROOTFS}" -mindepth 1 -maxdepth 1 -printf '%f\n' | sort)
    [[ "${top_entries}" == "usr" ]] || {
        echo "sysext rootfs must contain only 'usr', found:" >&2
        echo "${top_entries}" >&2
        exit 1
    }
    for forbidden in usr/local usr/sbin usr/lib/os-release usr/lib/modules; do
        [[ ! -e "${SYSEXT_ROOTFS}/${forbidden}" && ! -L "${SYSEXT_ROOTFS}/${forbidden}" ]] || {
            echo "sysext must not contain /${forbidden}" >&2
            exit 1
        }
    done
    local suid_files
    suid_files=$(find "${SYSEXT_ROOTFS}/usr" -type f -perm /6000)
    [[ -z "${suid_files}" ]] || {
        echo "sysext must not ship setuid/setgid binaries:" >&2
        echo "${suid_files}" >&2
        exit 1
    }

    # Verify no symlink in the sysext points to /etc/alternatives or is broken against sysext+host.
    { set +x; } 2>/dev/null
    local broken=0
    while IFS= read -r -d '' link; do
        local target rel_dir abs_target
        target=$(readlink "${link}")
        if [[ "${target}" == /etc/alternatives/* ]]; then
            echo "broken alternatives symlink remains: ${link} -> ${target}" >&2
            broken=1
            continue
        fi
        if [[ "${target}" == /* ]]; then
            abs_target="${target}"
        else
            rel_dir=$(dirname "${link#"${SYSEXT_ROOTFS}"}")
            abs_target=$(realpath -m "${rel_dir}/${target}")
        fi
        if [[ ! -e "${SYSEXT_ROOTFS}${abs_target}" && ! -L "${SYSEXT_ROOTFS}${abs_target}" && ! -e "${abs_target}" ]]; then
            echo "dangling symlink in sysext: ${link#"${SYSEXT_ROOTFS}"} -> ${target} (resolved ${abs_target})" >&2
            broken=1
        fi
    done < <(find "${SYSEXT_ROOTFS}/usr" -type l -print0)
    set -x
    [[ "${broken}" -eq 0 ]] || exit 1

    mkdir -p /out/artifact
    raw="/out/artifact/arcos-${name}.raw"
    sha="/out/artifact/arcos-${name}.raw.sha256"

    # Pack deterministic, rootless, SELinux-labeled EROFS image (LZ4HC for fast runtime reads).
    mkfs.erofs -zlz4hc -T0 --all-time --force-uid=0 --force-gid=0 \
        --file-contexts=/etc/selinux/targeted/contexts/files/file_contexts \
        "${raw}" "${SYSEXT_ROOTFS}"

    # Verify EROFS structural integrity and confirm SELinux xattrs were written.
    fsck.erofs "${raw}"
    dump.erofs --path="${probe}" "${raw}" | tee /tmp/sysext.probe
    grep -Eq 'Xattr size:[[:space:]]*[1-9][0-9]*' /tmp/sysext.probe || {
        echo "missing SELinux xattr on ${probe} in ${raw}" >&2
        exit 1
    }

    (cd /out/artifact && sha256sum "arcos-${name}.raw" > "${sha}")
    ls -lh "${raw}" "${sha}"
    cat "${sha}"
}
