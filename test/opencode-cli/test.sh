#!/usr/bin/env bash
set -euo pipefail

PROFILE_SNIPPET="/etc/profile.d/opencode-cli.sh"
RECEIPT_SUFFIX=".local/share/opencode-cli/install-receipt.txt"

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
  if id -u node >/dev/null 2>&1; then
    printf '%s' "node"
    return 0
  fi
  printf '%s' "$(id -un)"
}

user_home_for() {
  local user="$1"
  getent passwd "${user}" | cut -d: -f6
}

user="$(container_user)"
home="$(user_home_for "${user}")"
opencode_bin="${home}/.opencode/bin/opencode"
receipt="${home}/${RECEIPT_SUFFIX}"

check "opencode exists for ${user}" test -x "${opencode_bin}"
check "opencode not in /usr/local/bin" test ! -e /usr/local/bin/opencode

version_line=""
if [[ "$(id -un)" == "${user}" ]]; then
  version_line="$("${opencode_bin}" --version 2>/dev/null | head -n1)"
else
  version_line="$(runuser -u "${user}" -- env HOME="${home}" PATH="${home}/.opencode/bin:${PATH}" \
    "${opencode_bin}" --version 2>/dev/null | head -n1)"
fi
first_token="$(printf '%s' "${version_line}" | awk '{print $1}')"
if [[ -z "${first_token}" ]]; then
  echo "opencode --version returned no token" >&2
  exit 1
fi
echo "  ${version_line}"

check "install receipt product" grep -q '^product=opencode-cli$' "${receipt}"
check "install receipt binary path" grep -q "^binary=${opencode_bin}$" "${receipt}"

check "profile.d snippet" test -f "${PROFILE_SNIPPET}"
check "profile.d mentions .opencode/bin" grep -q '\.opencode/bin' "${PROFILE_SNIPPET}"
