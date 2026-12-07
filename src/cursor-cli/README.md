# Cursor CLI

Installs the [official Cursor CLI](https://cursor.com/cli) into the container user's `~/.local/bin` via [cursor.com/install](https://cursor.com/install), then runs `cursor-agent update --channel cursor` so image rebuilds stay on the Cursor channel instead of the Grok Build unified CLI.

**Consumer reference:** [Cursor CLI on the docs site](https://markheydon.github.io/devcontainer-features/features/cursor-cli/)

## What gets installed

| Component | Location |
|-----------|----------|
| **`cursor-agent`** (and `agent` symlink) | `~/.local/bin/` |
| **Version payloads** | `~/.local/share/cursor-agent/versions/` |
| **PATH** | `/etc/profile.d/cursor-cli.sh` and a marked block in the user's `.bashrc` / `.profile` |
| **Install receipt** | `~/.local/share/cursor-cli/install-receipt.txt` (`channel=cursor`) |
| **Installer URL record** | `/usr/local/share/cursor-cli/installer-url.txt` |

`apt`: `ca-certificates`, `curl` (official install script download).

The install removes a stale **`/usr/local/bin/cursor-agent`** (and a matching **`/usr/local/bin/agent`** symlink) if present so PATH resolves to the user-local binary.

## Testing

Pre-publish: [feature-test.yml](../../.github/workflows/feature-test.yml) / `./scripts/test-features.sh cursor-cli` runs [test/cursor-cli/test.sh](../../test/cursor-cli/test.sh) on the workflow matrix base images.

Post-publish: [test.yml](../../.github/workflows/test.yml) job **`test-cursor-cli`** builds a minimal dev container from the published GHCR feature (`:latest`) and runs the same assertions.

The installer URL is not checksum-pinned; CI needs outbound access to `cursor.com` and `downloads.cursor.com`.

**Not asserted in CI** (documented for consumers on the docs site): Cursor sign-in, live network behaviour beyond install, and non-login `PATH` without `remoteEnv` — see [PATH and non-login shells](https://markheydon.github.io/devcontainer-features/features/cursor-cli/#path-and-non-login-shells).

```bash
shellcheck src/cursor-cli/install.sh
./scripts/test-features.sh cursor-cli mcr.microsoft.com/devcontainers/base:ubuntu
```