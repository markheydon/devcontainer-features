#!/usr/bin/env bash
# Scenario test: install with a pinned semver (fixture mode), not latest.
set -euo pipefail

pin_file="$(dirname "${BASH_SOURCE[0]}")/sync-target-version.txt"
if [[ ! -f "${pin_file}" ]]; then
  echo "Missing ${pin_file}" >&2
  exit 1
fi
expected_pin="$(tr -d '[:space:]' < "${pin_file}")"

PREREQUISITES_FILE="/usr/local/share/solo-dev-vault/prerequisites.txt"
PROFILE_SNIPPET="/etc/profile.d/solo-dev-vault.sh"

check() {
  local label="$1"
  shift
  echo "Checking ${label}"
  "$@"
}

container_user() {
  if id vscode >/dev/null 2>&1; then
    printf '%s' "vscode"
    return 0
  fi
  if id node >/dev/null 2>&1; then
    printf '%s' "node"
    return 0
  fi
  printf '%s' "$(id -un)"
}

user_home_for() {
  local user="$1"
  getent passwd "${user}" | cut -d: -f6
}

assert_sv_version_line() {
  local line="$1"
  local expected_semver="$2"
  if [[ ! "${line}" =~ ^sv\ [0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Expected 'sv MAJOR.MINOR.PATCH', got: ${line}" >&2
    return 1
  fi
  local installed="${line#sv }"
  if [[ "${installed}" != "${expected_semver}" ]]; then
    echo "Expected sv ${expected_semver}, got: ${line}" >&2
    return 1
  fi
}

user="$(container_user)"
home="$(user_home_for "${user}")"
sv_bin="${home}/.local/bin/sv"
receipt="${home}/.local/share/solo-dev-vault/install-receipt.txt"

check "sv binary exists for ${user}" test -x "${sv_bin}"
check "sv not in /usr/local/bin" test ! -e /usr/local/bin/sv

version_line=""
if [[ "$(id -un)" == "${user}" ]]; then
  version_line="$("${sv_bin}" --version 2>/dev/null | head -n1)"
else
  version_line="$(runuser -u "${user}" -- env HOME="${home}" PATH="${home}/.local/bin:${PATH}" \
    "${sv_bin}" --version 2>/dev/null | head -n1)"
fi
check "sv --version matches pin ${expected_pin}" assert_sv_version_line "${version_line}" "${expected_pin}"
echo "  ${version_line}"

check "install receipt" grep -q '^product=solo-dev-vault$' "${receipt}"
check "receipt binary path" grep -q "^binary=${sv_bin}$" "${receipt}"

check "profile.d snippet" test -f "${PROFILE_SNIPPET}"
check "prerequisites file" test -f "${PREREQUISITES_FILE}"