# OpenCode CLI

Installs the [official OpenCode CLI](https://opencode.ai/docs) into the container user's `~/.opencode/bin` via the [opencode.ai installer](https://opencode.ai/v2/install), then wires that directory into login-shell PATH.

**Consumer reference:** [OpenCode CLI on the docs site](https://markheydon.github.io/devcontainer-features/features/opencode-cli/)

## What gets installed

| Component | Location |
|-----------|----------|
| **`opencode`** (and `opencode2` shim) | `~/.opencode/bin/` |
| **PATH** | `/etc/profile.d/opencode-cli.sh` and a marked block in the user's `.bashrc` / `.profile` |
| **Install receipt** | `~/.local/share/opencode-cli/install-receipt.txt` |
| **Installer URL record** | `/usr/local/share/opencode-cli/installer-url.txt` |

`apt`: `ca-certificates`, `curl`, `tar` (official installer download and extraction).

The installer runs with `--no-modify-path`, so PATH is owned by this feature (`/etc/profile.d` plus the user shell snippet) rather than by the upstream script. The install removes a stale **`/usr/local/bin/opencode`** (and a matching **`/usr/local/bin/opencode2`** symlink) if present so PATH resolves to the user-local binary.

This feature has no `devcontainer.json` options; it installs the latest release at each image build. It can sit alongside [cursor-cli](../cursor-cli/README.md) — each feature writes its own `profile.d` snippet for its own install directory.

## Testing

Pre-publish: [feature-test.yml](../../.github/workflows/feature-test.yml) / `./scripts/test-features.sh opencode-cli` runs [test/opencode-cli/test.sh](../../test/opencode-cli/test.sh) on the workflow matrix base images.

Post-publish: [test.yml](../../.github/workflows/test.yml) job **`test-opencode-cli`** builds a minimal dev container from the published GHCR feature (`:latest`) and runs the same assertions.

The installer URL is not checksum-pinned; CI needs outbound access to `opencode.ai` and the npm registry (`registry.npmjs.org`) that the installer resolves the release from.

**Not asserted in CI** (documented for consumers on the docs site): provider sign-in, `opencode run` against a live model, and non-login `PATH` without `remoteEnv` — see [PATH and non-login shells](https://markheydon.github.io/devcontainer-features/features/opencode-cli/#path-and-non-login-shells).

```bash
shellcheck src/opencode-cli/install.sh
./scripts/test-features.sh opencode-cli mcr.microsoft.com/devcontainers/base:ubuntu
```
