# OpenCode CLI

Installs the official **OpenCode CLI** ([opencode.ai/docs](https://opencode.ai/docs)) into the container user's `~/.opencode/bin` using the [opencode.ai installer](https://opencode.ai/v2/install), and wires that directory into login-shell PATH. It is the OpenCode counterpart to the [Cursor CLI feature](cursor-cli.md); both can be used in the same container.

**GHCR:** `ghcr.io/markheydon/devcontainer-features/opencode-cli:1`

## What gets installed

| Component | Location |
|-----------|----------|
| **`opencode`** (and `opencode2` shim) | `~/.opencode/bin/` |
| **PATH** | `/etc/profile.d/opencode-cli.sh` and a marked block in the user's `.bashrc` / `.profile` |
| **Install receipt** | `~/.local/share/opencode-cli/install-receipt.txt` |
| **Installer URL record** | `/usr/local/share/opencode-cli/installer-url.txt` |

`apt`: `ca-certificates`, `curl`, `tar` (to fetch and unpack the official install script's payload).

The upstream installer is invoked with `--no-modify-path`, so this feature — not the upstream script — owns PATH setup. If a previous image or manual step left **`/usr/local/bin/opencode`** (or an `opencode`-targeting **`/usr/local/bin/opencode2`** symlink) on the image, the feature removes those entries so login shells prefer the user-local install under `~/.opencode/bin`.

## Options

This feature has no `devcontainer.json` options. It installs the latest OpenCode release at each image build; there is no version pin or update channel to configure.

## Example `devcontainer.json`

**Microsoft dev container base (recommended):** images such as `mcr.microsoft.com/devcontainers/base:ubuntu` already include [common-utils](https://github.com/devcontainers/features/tree/main/src/common-utils); do not list it again.

```json
{
  "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
  "features": {
    "ghcr.io/markheydon/devcontainer-features/opencode-cli:1": {}
  }
}
```

**Plain or minimal base:** when your image does not already provide common-utils, add it for explicit ordering:

```json
{
  "image": "ubuntu:24.04",
  "features": {
    "ghcr.io/devcontainers/features/common-utils:2": {},
    "ghcr.io/markheydon/devcontainer-features/opencode-cli:1": {}
  }
}
```

Metadata sets `installsAfter` [common-utils](https://github.com/devcontainers/features/tree/main/src/common-utils) so common-utils runs before this feature when both are in the `features` block.

To use OpenCode and Cursor together, list both features:

```json
{
  "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
  "features": {
    "ghcr.io/markheydon/devcontainer-features/cursor-cli:1": {},
    "ghcr.io/markheydon/devcontainer-features/opencode-cli:1": {}
  }
}
```

Each feature adds its own `/etc/profile.d/*.sh` snippet for its own install directory (`~/.local/bin` for Cursor, `~/.opencode/bin` for OpenCode), so there is no PATH conflict.

## PATH and non-login shells

The CLI lives under the container user's home, not `/usr/local/bin`. Feature metadata cannot set `containerEnv` paths that depend on that home directory — the devcontainers spec does not expand `_REMOTE_USER_HOME` in `devcontainer-feature.json` ([devcontainers/cli#391](https://github.com/devcontainers/cli/issues/391)).

Login and interactive bash shells pick up `~/.opencode/bin` from `/etc/profile.d/opencode-cli.sh` and the user's shell snippets.

Tasks, some extensions, or `devcontainer exec` without a login shell may not see `opencode` unless you set `remoteEnv`, for example:

```json
"remoteEnv": {
  "PATH": "${containerEnv:HOME}/.opencode/bin:${containerEnv:PATH}"
}
```

You can omit `remoteEnv` when you only use `opencode` from a login or interactive bash terminal. Otherwise prefer a login shell (`bash -lc 'opencode --version'`) or set `remoteEnv` as above.

## Platform notes

- **Supported:** Debian and Ubuntu on `x86_64` and `aarch64`.
- **Not supported:** Alpine and other musl-only images (this feature targets glibc bases, matching the rest of the collection).
- **CPU:** on `x86_64`, OpenCode needs an SSE4.2 and POPCNT capable CPU (Intel Nehalem / AMD Bulldozer or newer). The upstream installer exits with an error on older CPUs rather than installing a binary that would crash.

## Supply chain

The install script at `https://opencode.ai/v2/install` is downloaded at image build time and executed as the container user. It is not checksum-pinned in this repository (upstream resolves the current release from the npm registry and may change the script). The feature downloads the script to a file before running it; it does not pipe `curl` straight into `bash`. The feature passes `--no-modify-path`, so the script does not edit shell rc files itself.

Provider sign-in and API usage follow the [OpenCode CLI documentation](https://opencode.ai/docs).

## Related

- [Source on GitHub](https://github.com/markheydon/devcontainer-features/tree/main/src/opencode-cli)
- [Cursor CLI feature](cursor-cli.md)
- [Common-utils dependency](../guides/common-utils.md)
