#!/usr/bin/env bash
set -euo pipefail

PROFILE_SNIPPET="/etc/profile.d/cursor-cli.sh"
RECEIPT_SUFFIX=".local/share/cursor-cli/install-receipt.txt"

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

assert_not_grok_unified_version() {
  local token="$1"
  if [[ -z "${token}" ]]; then
    echo "cursor-agent --version returned no token" >&2
    return 1
  fi
  if [[ "${token}" == 2.* ]]; then
    echo "Expected Cursor channel build, got unified Grok version: ${token}" >&2
    return 1
  fi
}

user="$(container_user)"
home="$(user_home_for "${user}")"
agent_bin="${home}/.local/bin/cursor-agent"
receipt="${home}/${RECEIPT_SUFFIX}"

check "cursor-agent exists for ${user}" test -x "${agent_bin}"
check "cursor-agent not in /usr/local/bin" test ! -e /usr/local/bin/cursor-agent

version_line=""
if [[ "$(id -un)" == "${user}" ]]; then
  version_line="$("${agent_bin}" --version 2>/dev/null | head -n1)"
else
  version_line="$(runuser -u "${user}" -- env HOME="${home}" PATH="${home}/.local/bin:${PATH}" \
    "${agent_bin}" --version 2>/dev/null | head -n1)"
fi
first_token="$(printf '%s' "${version_line}" | awk '{print $1}')"
check "cursor-agent version is not Grok unified 2.x" assert_not_grok_unified_version "${first_token}"
echo "  ${version_line}"

check "install receipt channel" grep -q '^channel=cursor$' "${receipt}"
check "install receipt binary path" grep -q "^binary=${agent_bin}$" "${receipt}"

check "profile.d snippet" test -f "${PROFILE_SNIPPET}"
check "profile.d mentions .local/bin" grep -q '\.local/bin' "${PROFILE_SNIPPET}"