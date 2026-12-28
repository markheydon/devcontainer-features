#!/usr/bin/env bash
set -euo pipefail

OPENCODE_SHARE="/usr/local/share/opencode-cli"
INSTALL_SCRIPT_URL="https://opencode.ai/v2/install"
PROFILE_SNIPPET_MARKER="# opencode-cli devcontainer feature"

echo "Installing OpenCode CLI..."

export DEBIAN_FRONTEND=noninteractive

assert_supported_os() {
    if [[ ! -f /etc/os-release ]]; then
        echo "opencode-cli: cannot detect OS; Debian or Ubuntu is required." >&2
        exit 1
    fi
    # shellcheck source=/dev/null
    source /etc/os-release
    if [[ "${ID:-}" == "alpine" ]]; then
        echo "opencode-cli: Alpine Linux is not supported (this feature targets glibc base images)." >&2
        exit 1
    fi
    if [[ "${ID:-}" != "debian" && "${ID:-}" != "ubuntu" && "${ID_LIKE:-}" != *debian* ]]; then
        echo "opencode-cli: unsupported OS (${ID:-unknown}); use Debian or Ubuntu." >&2
        exit 1
    fi
}

assert_supported_arch() {
    local arch
    arch="$(uname -m)"
    case "${arch}" in
        x86_64 | amd64 | aarch64 | arm64) ;;
        *)
            echo "opencode-cli: unsupported architecture: ${arch}" >&2
            exit 1
            ;;
    esac
}

container_user_name() {
    if [[ -n "${_REMOTE_USER:-}" && "${_REMOTE_USER}" != "root" ]]; then
        printf '%s' "${_REMOTE_USER}"
        return 0
    fi
    if id -u vscode >/dev/null 2>&1; then
        printf '%s' "vscode"
        return 0
    fi
    if id -u node >/dev/null 2>&1; then
        printf '%s' "node"
        return 0
    fi
    printf '%s' "root"
}

remote_user_home() {
    if [[ -n "${_REMOTE_USER_HOME:-}" ]]; then
        printf '%s' "${_REMOTE_USER_HOME}"
        return 0
    fi
    local user
    user="$(container_user_name)"
    if [[ "${user}" == "root" ]]; then
        printf '%s' "/root"
        return 0
    fi
    getent passwd "${user}" | cut -d: -f6
}

run_as_user() {
    local user="$1"
    shift
    if [[ "${user}" == "root" ]] || [[ "$(id -un)" == "${user}" ]]; then
        "$@"
        return $?
    fi
    if command -v runuser >/dev/null 2>&1; then
        runuser -u "${user}" -- "$@"
        return $?
    fi
    if command -v su >/dev/null 2>&1; then
        su -s /bin/bash "${user}" -c "$(printf '%q ' "$@")"
        return $?
    fi
    echo "opencode-cli: cannot run commands as ${user}: need runuser or su." >&2
    return 1
}

fetch_install_script() {
    local dest="$1"
    if ! curl -fsSL "${INSTALL_SCRIPT_URL}" -o "${dest}"; then
        echo "opencode-cli: could not download ${INSTALL_SCRIPT_URL}" >&2
        exit 1
    fi
    chmod 755 "${dest}"
}

remove_stale_system_binary() {
    if [[ -e /usr/local/bin/opencode || -L /usr/local/bin/opencode ]]; then
        rm -f /usr/local/bin/opencode
        echo "Removed stale /usr/local/bin/opencode."
    fi
    if [[ -L /usr/local/bin/opencode2 ]]; then
        local target
        target="$(readlink /usr/local/bin/opencode2 || true)"
        if [[ "${target}" == *opencode* ]]; then
            rm -f /usr/local/bin/opencode2
        fi
    fi
}

write_system_profile() {
    tee /etc/profile.d/opencode-cli.sh >/dev/null <<'EOF'
# opencode-cli devcontainer feature
if [ -n "${HOME:-}" ] && [ -d "${HOME}/.opencode/bin" ]; then
  case ":${PATH}:" in
    *":${HOME}/.opencode/bin:"*) ;;
    *) export PATH="${HOME}/.opencode/bin:${PATH}" ;;
  esac
fi
EOF
    chmod 644 /etc/profile.d/opencode-cli.sh
}

remove_old_feature_shell_snippet() {
    local rc="$1"
    local tmp
    tmp="$(mktemp)"
    awk -v m="${PROFILE_SNIPPET_MARKER}" '
        $0 == m { inblock=1; next }
        inblock && /^export PATH=.*\.opencode\/bin:/ { inblock=0; next }
        inblock { next }
        { print }
    ' "${rc}" >"${tmp}"
    mv "${tmp}" "${rc}"
}

append_user_shell_snippet() {
    local home="$1"
    local user="$2"
    local snippet
    snippet="${PROFILE_SNIPPET_MARKER}
export PATH=\"\${HOME}/.opencode/bin:\${PATH}\""

    for rc in "${home}/.bashrc" "${home}/.profile"; do
        if [[ ! -f "${rc}" ]]; then
            touch "${rc}"
        fi
        if grep -Fq "${PROFILE_SNIPPET_MARKER}" "${rc}"; then
            remove_old_feature_shell_snippet "${rc}"
        fi
        printf '\n%s\n' "${snippet}" >>"${rc}"
    done
    if [[ "${user}" != "root" ]]; then
        chown "${user}:${user}" "${home}/.bashrc" "${home}/.profile" 2>/dev/null || true
    fi
}

opencode_bin() {
    local home="$1"
    printf '%s' "${home}/.opencode/bin/opencode"
}

user_path_with_opencode_bin() {
    local home="$1"
    printf '%s' "${home}/.opencode/bin:${PATH}"
}

run_official_install() {
    local user="$1"
    local home="$2"
    local script_path="$3"

    mkdir -p "${home}/.opencode/bin"
    if [[ "${user}" != "root" ]]; then
        chown -R "${user}:${user}" "${home}/.opencode" 2>/dev/null || true
    fi

    # SHELL is passed explicitly: the installer reads it to pick shell config files
    # even when --no-modify-path skips the PATH edit, and runuser may not set it.
    run_as_user "${user}" env \
        "HOME=${home}" \
        "SHELL=/bin/bash" \
        "PATH=$(user_path_with_opencode_bin "${home}")" \
        bash "${script_path}" --no-modify-path
}

assert_opencode_runs() {
    local user="$1"
    local home="$2"
    local bin
    bin="$(opencode_bin "${home}")"

    if [[ ! -x "${bin}" ]]; then
        echo "opencode-cli: opencode not found at ${bin} after install." >&2
        exit 1
    fi

    local version_line
    version_line="$(opencode_version_line "${user}" "${home}")"
    if [[ -z "${version_line}" ]]; then
        echo "opencode-cli: opencode --version returned no output." >&2
        exit 1
    fi
    printf '%s' "${version_line}"
}

opencode_version_line() {
    local user="$1"
    local home="$2"
    local bin
    bin="$(opencode_bin "${home}")"

    if [[ "$(id -un)" == "${user}" ]]; then
        "${bin}" --version 2>/dev/null | head -n1 || true
    else
        run_as_user "${user}" env \
            "HOME=${home}" \
            "PATH=$(user_path_with_opencode_bin "${home}")" \
            "${bin}" --version 2>/dev/null | head -n1 || true
    fi
}

write_install_receipt() {
    local home="$1"
    local user="$2"
    local version_line="$3"
    local bin
    local receipt_dir="${home}/.local/share/opencode-cli"
    local receipt="${receipt_dir}/install-receipt.txt"
    bin="$(opencode_bin "${home}")"

    mkdir -p "${receipt_dir}"
    cat >"${receipt}" <<EOF
product=opencode-cli
binary=${bin}
version=${version_line}
installer_url=${INSTALL_SCRIPT_URL}
EOF
    if [[ "${user}" != "root" ]]; then
        chown -R "${user}:${user}" "${receipt_dir}" 2>/dev/null || true
    fi
}

assert_supported_os
assert_supported_arch

apt-get update
apt-get install -y --no-install-recommends ca-certificates curl tar
apt-get clean
rm -rf /var/lib/apt/lists/*

user="$(container_user_name)"
home="$(remote_user_home)"

remove_stale_system_binary

install_script="$(mktemp)"
trap 'rm -f "${install_script}"' EXIT
fetch_install_script "${install_script}"

run_official_install "${user}" "${home}" "${install_script}"

version_line="$(assert_opencode_runs "${user}" "${home}")"

write_system_profile
append_user_shell_snippet "${home}" "${user}"
write_install_receipt "${home}" "${user}" "${version_line}"

mkdir -p "${OPENCODE_SHARE}"
printf '%s\n' "${INSTALL_SCRIPT_URL}" >"${OPENCODE_SHARE}/installer-url.txt"
chmod 644 "${OPENCODE_SHARE}/installer-url.txt"

echo "OpenCode CLI installed (${version_line})."
