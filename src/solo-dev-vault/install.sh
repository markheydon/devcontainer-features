#!/usr/bin/env bash
set -euo pipefail

SOLO_DEV_VAULT_SHARE="/usr/local/share/solo-dev-vault"
PREREQUISITES_FILE="${SOLO_DEV_VAULT_SHARE}/prerequisites.txt"
GITHUB_REPO="markheydon/solo-dev-vault"
PROFILE_SNIPPET_MARKER="# solo-dev-vault devcontainer feature"
LEGACY_PROFILE_SNIPPET_MARKER="# solo-vault devcontainer feature"

echo "Installing Solo Dev Vault (sv)..."

export DEBIAN_FRONTEND=noninteractive

SV_VERSION="${VERSION:-latest}"

apt-get update
apt-get install -y --no-install-recommends ca-certificates curl python3-minimal
apt-get clean
rm -rf /var/lib/apt/lists/*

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
    return 1
}

remote_user_home() {
    if [[ -n "${_REMOTE_USER_HOME:-}" ]]; then
        printf '%s' "${_REMOTE_USER_HOME}"
        return 0
    fi
    local user
    if user="$(container_user_name)"; then
        getent passwd "${user}" | cut -d: -f6
        return 0
    fi
    printf '%s' "/root"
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
    echo "Cannot run commands as ${user}: need runuser or su." >&2
    return 1
}

asset_name_for_machine() {
    local machine
    machine="$(uname -m)"
    case "${machine}" in
        x86_64 | amd64) echo "sv-linux-x64" ;;
        aarch64 | arm64) echo "sv-linux-arm64" ;;
        *)
            echo "The release cannot be obtained." >&2
            exit 1
            ;;
    esac
}

fetch_url() {
    local url="$1"
    local dest="$2"
    if ! curl -fsSL "${url}" -o "${dest}"; then
        echo "The release cannot be obtained." >&2
        exit 1
    fi
}

reject_preview_version() {
    local v="$1"
    if [[ "${v}" == *-* ]]; then
        echo "solo-dev-vault: preview or draft versions are not supported. Use latest or a finished semver." >&2
        exit 1
    fi
}

normalize_pin_to_tag() {
    local v="$1"
    v="${v#v}"
    reject_preview_version "${v}"
    if [[ ! "${v}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "solo-dev-vault: version must be latest or a finished semver (for example 1.0.1)." >&2
        exit 1
    fi
    printf 'v%s' "${v}"
}

github_release_json() {
    local tag="${1:-}"
    local url
    if [[ -n "${tag}" ]]; then
        url="https://api.github.com/repos/${GITHUB_REPO}/releases/tags/${tag}"
    else
        url="https://api.github.com/repos/${GITHUB_REPO}/releases/latest"
    fi
    curl -fsSL "${url}"
}

resolve_release_tag() {
    if [[ "${SV_VERSION}" == "latest" ]]; then
        local json tag
        json="$(github_release_json "")" || {
            echo "The release cannot be obtained." >&2
            exit 1
        }
        tag="$(python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get("tag_name",""))' <<< "${json}")"
        if [[ -z "${tag}" ]]; then
            echo "The release cannot be obtained." >&2
            exit 1
        fi
        local prerelease
        prerelease="$(python3 -c 'import json,sys; d=json.load(sys.stdin); print("1" if d.get("prerelease") else "0")' <<< "${json}")"
        if [[ "${prerelease}" == "1" ]]; then
            echo "The release cannot be obtained." >&2
            exit 1
        fi
        printf '%s' "${tag}"
        return 0
    fi
    normalize_pin_to_tag "${SV_VERSION}"
}

download_install_scripts() {
    local tag="$1"
    local dest_dir="$2"
    local base="https://raw.githubusercontent.com/${GITHUB_REPO}/${tag}/scripts"
    fetch_url "${base}/install-sv.sh" "${dest_dir}/install-sv.sh"
    fetch_url "${base}/uninstall-sv.sh" "${dest_dir}/uninstall-sv.sh"
    chmod 755 "${dest_dir}/install-sv.sh" "${dest_dir}/uninstall-sv.sh"
}

build_release_fixture() {
    local tag="$1"
    local fixture_dir="$2"
    local asset_name
    asset_name="$(asset_name_for_machine)"
    mkdir -p "${fixture_dir}"
    fetch_url "https://github.com/${GITHUB_REPO}/releases/download/${tag}/SHA256SUMS" \
        "${fixture_dir}/SHA256SUMS"
    fetch_url "https://github.com/${GITHUB_REPO}/releases/download/${tag}/${asset_name}" \
        "${fixture_dir}/${asset_name}"
}

remove_stale_system_sv() {
    if [[ -e /usr/local/bin/sv ]]; then
        rm -f /usr/local/bin/sv
        echo "Removed stale /usr/local/bin/sv."
    fi
}

write_system_profile() {
    rm -f /etc/profile.d/solo-vault.sh
    tee /etc/profile.d/solo-dev-vault.sh >/dev/null <<'EOF'
# solo-dev-vault devcontainer feature
if [ -n "${HOME:-}" ] && [ -d "${HOME}/.local/bin" ]; then
  case ":${PATH}:" in
    *":${HOME}/.local/bin:"*) ;;
    *) export PATH="${HOME}/.local/bin:${PATH}" ;;
  esac
fi
EOF
    chmod 644 /etc/profile.d/solo-dev-vault.sh
}

remove_old_feature_shell_snippet() {
    local rc="$1"
    local tmp
    tmp="$(mktemp)"
    awk -v m1="${LEGACY_PROFILE_SNIPPET_MARKER}" -v m2="${PROFILE_SNIPPET_MARKER}" '
        $0 == m1 || $0 == m2 { inblock=1; next }
        inblock && /^export PATH=.*\.local\/bin:/ { inblock=0; next }
        inblock { next }
        { print }
    ' "${rc}" >"${tmp}"
    mv "${tmp}" "${rc}"
}

append_user_shell_snippet() {
    local home="$1"
    local snippet
    snippet="${PROFILE_SNIPPET_MARKER}
export PATH=\"\${HOME}/.local/bin:\${PATH}\""

    for rc in "${home}/.bashrc" "${home}/.profile"; do
        if [[ ! -f "${rc}" ]]; then
            touch "${rc}"
        fi
        if grep -Fq "${PROFILE_SNIPPET_MARKER}" "${rc}" \
            || grep -Fq "${LEGACY_PROFILE_SNIPPET_MARKER}" "${rc}"; then
            remove_old_feature_shell_snippet "${rc}"
        fi
        printf '\n%s\n' "${snippet}" >>"${rc}"
    done
}

run_official_install() {
    local user="$1"
    local home="$2"
    local script_dir="$3"
    local fixture_dir="${4:-}"

    mkdir -p "${home}/.local/bin"
    if [[ "${user}" != "root" ]]; then
        chown -R "${user}:${user}" "${home}/.local" 2>/dev/null || true
    fi

    local -a env_args=(
        "HOME=${home}"
        "PATH=${home}/.local/bin:${PATH}"
    )
    if [[ -n "${fixture_dir}" ]]; then
        env_args+=("SV_INSTALL_FIXTURE=${fixture_dir}")
    fi

    run_as_user "${user}" env "${env_args[@]}" bash "${script_dir}/install-sv.sh"
}

write_prerequisites_report() {
    mkdir -p "${SOLO_DEV_VAULT_SHARE}"
    {
        echo "# Solo Dev Vault runtime prerequisites (not install failures)"
        if command -v az >/dev/null 2>&1; then
            echo "az=present"
            echo "Azure CLI is on PATH. Run az login in the running container before sv run."
        else
            echo "az=missing"
            echo "sv run cannot read Key Vault until Azure CLI is available."
            echo "Add ghcr.io/devcontainers/features/azure-cli:1 to your devcontainer.json features block."
        fi
    } | tee "${PREREQUISITES_FILE}" >/dev/null
    cat "${PREREQUISITES_FILE}"
}

release_tag="$(resolve_release_tag)"
script_workspace="${SOLO_DEV_VAULT_SHARE}/install-scripts"
fixture_workspace=""
mkdir -p "${script_workspace}"
chmod 755 "${script_workspace}"
rm -f "${script_workspace}/install-sv.sh" "${script_workspace}/uninstall-sv.sh"

download_install_scripts "${release_tag}" "${script_workspace}"

use_fixture=0
if [[ "${SV_VERSION}" != "latest" ]]; then
    use_fixture=1
    fixture_workspace="${SOLO_DEV_VAULT_SHARE}/release-fixture"
    rm -rf "${fixture_workspace}"
    mkdir -p "${fixture_workspace}"
    chmod 755 "${fixture_workspace}"
    build_release_fixture "${release_tag}" "${fixture_workspace}"
fi

remove_stale_system_sv
write_system_profile

target_user="root"
user_home="/root"
if user="$(container_user_name)"; then
    target_user="${user}"
    user_home="$(remote_user_home)"
fi

if [[ "${use_fixture}" -eq 1 ]]; then
    run_official_install "${target_user}" "${user_home}" "${script_workspace}" "${fixture_workspace}"
else
    run_official_install "${target_user}" "${user_home}" "${script_workspace}"
fi

append_user_shell_snippet "${user_home}"

if [[ "${target_user}" != "root" ]]; then
    chown "${target_user}:${target_user}" "${user_home}/.bashrc" "${user_home}/.profile" 2>/dev/null || true
fi

sv_bin="${user_home}/.local/bin/sv"
if [[ ! -x "${sv_bin}" ]]; then
    echo "solo-dev-vault: install finished but ${sv_bin} is not executable." >&2
    exit 1
fi

run_as_user "${target_user}" env HOME="${user_home}" PATH="${user_home}/.local/bin:${PATH}" \
    "${sv_bin}" --version

echo ""
write_prerequisites_report

echo "Solo Dev Vault (sv) installed."