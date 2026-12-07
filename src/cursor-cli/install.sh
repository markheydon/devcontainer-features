#!/usr/bin/env bash
set -euo pipefail

CURSOR_CLI_SHARE="/usr/local/share/cursor-cli"
INSTALL_SCRIPT_URL="https://cursor.com/install"
PROFILE_SNIPPET_MARKER="# cursor-cli devcontainer feature"
CURSOR_CHANNEL="cursor"

echo "Installing Cursor CLI (channel: ${CURSOR_CHANNEL})..."

export DEBIAN_FRONTEND=noninteractive

assert_supported_os() {
    if [[ ! -f /etc/os-release ]]; then
        echo "cursor-cli: cannot detect OS; Debian or Ubuntu is required." >&2
        exit 1
    fi
    # shellcheck source=/dev/null
    source /etc/os-release
    if [[ "${ID:-}" == "alpine" ]]; then
        echo "cursor-cli: Alpine Linux is not supported (Cursor CLI requires glibc)." >&2
        exit 1
    fi
    if [[ "${ID:-}" != "debian" && "${ID:-}" != "ubuntu" && "${ID_LIKE:-}" != *debian* ]]; then
        echo "cursor-cli: unsupported OS (${ID:-unknown}); use Debian or Ubuntu." >&2
        exit 1
    fi
}

assert_supported_arch() {
    local arch
    arch="$(uname -m)"
    case "${arch}" in
        x86_64 | amd64 | aarch64 | arm64) ;;
        *)
            echo "cursor-cli: unsupported architecture: ${arch}" >&2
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
    echo "cursor-cli: cannot run commands as ${user}: need runuser or su." >&2
    return 1
}

fetch_install_script() {
    local dest="$1"
    if ! curl -fsSL "${INSTALL_SCRIPT_URL}" -o "${dest}"; then
        echo "cursor-cli: could not download ${INSTALL_SCRIPT_URL}" >&2
        exit 1
    fi
    chmod 755 "${dest}"
}

remove_stale_system_binary() {
    if [[ -e /usr/local/bin/cursor-agent ]]; then
        rm -f /usr/local/bin/cursor-agent
        echo "Removed stale /usr/local/bin/cursor-agent."
    fi
    if [[ -e /usr/local/bin/agent ]] && [[ -L /usr/local/bin/agent ]]; then
        local target
        target="$(readlink /usr/local/bin/agent || true)"
        if [[ "${target}" == *cursor-agent* ]]; then
            rm -f /usr/local/bin/agent
        fi
    fi
}

write_system_profile() {
    tee /etc/profile.d/cursor-cli.sh >/dev/null <<'EOF'
# cursor-cli devcontainer feature
if [ -n "${HOME:-}" ] && [ -d "${HOME}/.local/bin" ]; then
  case ":${PATH}:" in
    *":${HOME}/.local/bin:"*) ;;
    *) export PATH="${HOME}/.local/bin:${PATH}" ;;
  esac
fi
EOF
    chmod 644 /etc/profile.d/cursor-cli.sh
}

remove_old_feature_shell_snippet() {
    local rc="$1"
    local tmp
    tmp="$(mktemp)"
    awk -v m="${PROFILE_SNIPPET_MARKER}" '
        $0 == m { inblock=1; next }
        inblock && /^export PATH=.*\.local\/bin:/ { inblock=0; next }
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
export PATH=\"\${HOME}/.local/bin:\${PATH}\""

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

cursor_agent_bin() {
    local home="$1"
    printf '%s' "${home}/.local/bin/cursor-agent"
}

user_path_with_local_bin() {
    local home="$1"
    printf '%s' "${home}/.local/bin:${PATH}"
}

run_official_install() {
    local user="$1"
    local home="$2"
    local script_path="$3"

    mkdir -p "${home}/.local/bin"
    if [[ "${user}" != "root" ]]; then
        chown -R "${user}:${user}" "${home}/.local" 2>/dev/null || true
    fi

    run_as_user "${user}" env \
        "HOME=${home}" \
        "PATH=$(user_path_with_local_bin "${home}")" \
        bash "${script_path}"
}

pin_cursor_channel() {
    local user="$1"
    local home="$2"
    local bin
    bin="$(cursor_agent_bin "${home}")"

    if [[ ! -x "${bin}" ]]; then
        echo "cursor-cli: cursor-agent not found at ${bin} after install." >&2
        exit 1
    fi

    run_as_user "${user}" env \
        "HOME=${home}" \
        "PATH=$(user_path_with_local_bin "${home}")" \
        "${bin}" update --channel "${CURSOR_CHANNEL}"
}

version_first_token() {
    local user="$1"
    local home="$2"
    local bin
    local line
    bin="$(cursor_agent_bin "${home}")"

    if [[ "$(id -un)" == "${user}" ]]; then
        line="$("${bin}" --version 2>/dev/null | head -n1 || true)"
    else
        line="$(run_as_user "${user}" env \
            "HOME=${home}" \
            "PATH=$(user_path_with_local_bin "${home}")" \
            "${bin}" --version 2>/dev/null | head -n1 || true)"
    fi
    echo "${line}" | awk '{print $1}'
}

assert_legacy_cursor_build() {
    local token="$1"
    if [[ -z "${token}" ]]; then
        echo "cursor-cli: cursor-agent --version returned no output." >&2
        exit 1
    fi
    if [[ "${token}" == 2.* ]]; then
        echo "cursor-cli: still on Grok Build unified CLI (version ${token}); expected the Cursor channel." >&2
        exit 1
    fi
}

write_install_receipt() {
    local home="$1"
    local user="$2"
    local version_line
    local bin
    local receipt_dir="${home}/.local/share/cursor-cli"
    local receipt="${receipt_dir}/install-receipt.txt"
    bin="$(cursor_agent_bin "${home}")"

    mkdir -p "${receipt_dir}"
    if [[ "$(id -un)" == "${user}" ]]; then
        version_line="$("${bin}" --version 2>/dev/null | head -n1 || true)"
    else
        version_line="$(run_as_user "${user}" env \
            "HOME=${home}" \
            "PATH=$(user_path_with_local_bin "${home}")" \
            "${bin}" --version 2>/dev/null | head -n1 || true)"
    fi

    cat >"${receipt}" <<EOF
product=cursor-cli
channel=${CURSOR_CHANNEL}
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
apt-get install -y --no-install-recommends ca-certificates curl
apt-get clean
rm -rf /var/lib/apt/lists/*

user="$(container_user_name)"
home="$(remote_user_home)"

remove_stale_system_binary

install_script="$(mktemp)"
trap 'rm -f "${install_script}"' EXIT
fetch_install_script "${install_script}"

run_official_install "${user}" "${home}" "${install_script}"
pin_cursor_channel "${user}" "${home}"

version_token="$(version_first_token "${user}" "${home}")"
assert_legacy_cursor_build "${version_token}"

write_system_profile
append_user_shell_snippet "${home}" "${user}"
write_install_receipt "${home}" "${user}"

mkdir -p "${CURSOR_CLI_SHARE}"
printf '%s\n' "${INSTALL_SCRIPT_URL}" >"${CURSOR_CLI_SHARE}/installer-url.txt"
chmod 644 "${CURSOR_CLI_SHARE}/installer-url.txt"

echo "Cursor CLI installed (${version_token}); update channel pinned to ${CURSOR_CHANNEL}."