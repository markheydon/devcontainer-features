# Cursor CLI

Installs the official **Cursor CLI** ([cursor.com/cli](https://cursor.com/cli)) into the container user's `~/.local/bin` using [cursor.com/install](https://cursor.com/install), then runs **`cursor-agent update --channel cursor`** so dev container rebuilds stay on the **Cursor** update channel instead of switching to the Grok Build unified CLI (`2.x`).

**GHCR:** `ghcr.io/markheydon/devcontainer-features/cursor-cli:1`

## What gets installed

| Component | Location |
|-----------|----------|
| **`cursor-agent`** (and `agent` symlink) | `~/.local/bin/` |
| **Version payloads** | `~/.local/share/cursor-agent/versions/` |
| **PATH** | `/etc/profile.d/cursor-cli.sh` and a marked block in the user's `.bashrc` / `.profile` |
| **Install receipt** | `~/.local/share/cursor-cli/install-receipt.txt` (`channel=cursor`) |
| **Installer URL record** | `/usr/local/share/cursor-cli/installer-url.txt` |

`apt`: `ca-certificates`, `curl` (to fetch the official install script).

If a previous image or manual step left **`/usr/local/bin/cursor-agent`** (or a `cursor-agent`-targeting **`/usr/local/bin/agent`** symlink) on the image, the feature removes those entries so login shells prefer the user-local install under `~/.local/bin`.

## Why the channel is pinned

Recent Cursor CLI builds can move onto the unified Grok Build CLI (`cursor-agent update --channel grok`). That changes binaries and behaviour. This feature always runs **`cursor-agent update --channel cursor`** after install (and on every feature install during an image build) so a **rebuild** does not leave you on the Grok channel. To move to Grok intentionally, run `cursor-agent update --channel grok` yourself after the container is up; the next image rebuild will pin Cursor again.

Unified builds report a version starting with **`2.`**; this feature fails the install if `cursor-agent --version` looks like that after pinning.

## Options

This feature has no `devcontainer.json` options. Update channel is fixed to **cursor**.

## Example `devcontainer.json`

**Microsoft dev container base (recommended):** images such as `mcr.microsoft.com/devcontainers/base:ubuntu` already include [common-utils](https://github.com/devcontainers/features/tree/main/src/common-utils); do not list it again.

```json
{
  "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
  "features": {
    "ghcr.io/markheydon/devcontainer-features/cursor-cli:1": {}
  }
}
```

**Plain or minimal base:** when your image does not already provide common-utils, add it for explicit ordering:

```json
{
  "image": "ubuntu:24.04",
  "features": {
    "ghcr.io/devcontainers/features/common-utils:2": {},
    "ghcr.io/markheydon/devcontainer-features/cursor-cli:1": {}
  }
}
```

Metadata sets `installsAfter` [common-utils](https://github.com/devcontainers/features/tree/main/src/common-utils) so common-utils runs before this feature when both are in the `features` block.

## PATH and non-login shells

The CLI lives under the container user's home, not `/usr/local/bin`. Feature metadata cannot set `containerEnv` paths that depend on that home directory — the devcontainers spec does not expand `_REMOTE_USER_HOME` in `devcontainer-feature.json` ([devcontainers/cli#391](https://github.com/devcontainers/cli/issues/391)).

Login and interactive bash shells pick up `~/.local/bin` from `/etc/profile.d/cursor-cli.sh` and the user's shell snippets.

Tasks, some extensions, or `devcontainer exec` without a login shell may not see `cursor-agent` unless you set `remoteEnv`, for example:

```json
"remoteEnv": {
  "PATH": "${containerEnv:HOME}/.local/bin:${containerEnv:PATH}"
}
```

You can omit `remoteEnv` when you only use `cursor-agent` from a login or interactive bash terminal. Otherwise prefer a login shell (`bash -lc 'cursor-agent --version'`) or set `remoteEnv` as above.

## Platform notes

- **Supported:** Debian and Ubuntu on `x86_64` and `aarch64` (glibc).
- **Not supported:** Alpine and other musl-only images. See [Cursor forum discussion](https://forum.cursor.com/t/cursor-agent-does-not-work-with-non-glibc-based-distributions-such-as-alpine-linux/141571).

## Supply chain

The install script at `https://cursor.com/install` is downloaded at image build time and executed as the container user. It is not checksum-pinned in this repository (the script embeds a dated Cursor CLI build and may change upstream). The feature downloads the script to a file before running it; it does not pipe `curl` straight into `bash`. After install, **`cursor-agent update --channel cursor`** controls which channel future `cursor-agent update` runs use.

Sign-in and API usage follow [Cursor CLI documentation](https://cursor.com/cli).

## Related

- [Source on GitHub](https://github.com/markheydon/devcontainer-features/tree/main/src/cursor-cli)
- [Common-utils dependency](../guides/common-utils.md)