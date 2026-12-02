# Solo Vault

Installs the published **`sv`** CLI from [Solo Vault](https://github.com/markheydon/solo-vault) GitHub Releases into the container user's `~/.local/bin`. Use **`sv run`** with a committed `solo-vault.json` manifest so secret values reach a child process only (not the shell).

This feature does **not** install the Azure CLI, the .NET SDK, or sign you in to Azure. It follows the [official Linux install contract](https://github.com/markheydon/solo-vault/blob/main/docs/how-to/install-sv.md): checksum-verified release assets, user-local binary, and a post-install note when runtime prerequisites are missing.

**GHCR:** `ghcr.io/markheydon/devcontainer-features/solo-vault:1`

## What gets installed

| Component | Location |
|-----------|----------|
| **`sv`** | `~/.local/bin/sv` (container user, typically `vscode`) |
| **Install receipt** | `~/.local/share/solo-vault/install-receipt.txt` |
| **Uninstall script copy** | `~/.local/share/solo-vault/uninstall-sv.sh` |
| **PATH** | `/etc/profile.d/solo-vault.sh` and a marked block in the user's `.bashrc` / `.profile` |
| **Prerequisites report** | `/usr/local/share/solo-vault/prerequisites.txt` (also printed at install time) |

`apt`: `ca-certificates`, `curl`, `python3-minimal` (release metadata and scripts only).

## Options

| Option | Default | Description |
|--------|---------|-------------|
| `version` | `latest` | Finished GitHub release to install. Use `latest` for the current finished release, or a semver such as `1.0.0` to pin that tag. Previews and drafts are rejected. |

Pinned semver uses the same official install scripts with `SV_INSTALL_FIXTURE` so the chosen tag's assets are used instead of `releases/latest`.

## Example `devcontainer.json`

**Recommended with Azure CLI** (for `sv run` and Key Vault reads):

```json
{
  "image": "mcr.microsoft.com/devcontainers/dotnet:10.0",
  "features": {
    "ghcr.io/devcontainers/features/azure-cli:1": {},
    "ghcr.io/markheydon/devcontainer-features/solo-vault:1": {
      "version": "latest"
    }
  }
}
```

**Microsoft dev container base:** images such as `mcr.microsoft.com/devcontainers/dotnet:latest` already include [common-utils](https://github.com/devcontainers/features/tree/main/src/common-utils); do not list it again unless you are on a plain base image.

```json
{
  "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
  "features": {
    "ghcr.io/markheydon/devcontainer-features/solo-vault:1": {}
  }
}
```

Without the Azure CLI feature, install still succeeds; the prerequisites report records `az=missing` and points at `ghcr.io/devcontainers/features/azure-cli:1`.

## Prerequisites report

After `sv` installs, the feature writes and prints a short report:

- **`az=missing`:** add the official Azure CLI feature (or another approved install path) before `sv run`.
- **`az=present`:** run **`az login`** in the running container when you need to read secrets. The feature does not sign in at image build time.

This matches Solo Vault's product boundary: install success does not require Azure CLI, but `sv run` does.

## Container environment

The CLI lives under the container user's home, not `/usr/local/bin`. Feature metadata cannot set `containerEnv` paths that depend on that home directory—the devcontainers spec does not expand `_REMOTE_USER_HOME` in `devcontainer-feature.json` ([devcontainers/cli#391](https://github.com/devcontainers/cli/issues/391)).

Login and interactive bash shells pick up `~/.local/bin` from `/etc/profile.d/solo-vault.sh` and the user's shell snippets.

For **VS Code tasks** or other processes that do not run a login shell, add `remoteEnv`:

```json
"remoteEnv": {
  "PATH": "${containerEnv:HOME}/.local/bin:${containerEnv:PATH}"
}
```

## Workflow in the dev container

1. Rebuild or create the container with this feature (and Azure CLI if you use Key Vault).
2. Open a **new terminal** (or use `remoteEnv` as above) and run `sv --version`.
3. Add `solo-vault.json` to your project (see [Solo Vault repository manifest](https://github.com/markheydon/solo-vault/blob/main/docs/reference/repository-manifest.md)).
4. Run `az login`, then `sv run <your command>` from the directory that contains the manifest.

Official install and removal steps for hosts and containers: [Install sv](https://github.com/markheydon/solo-vault/blob/main/docs/how-to/install-sv.md).

## Dependencies

Metadata sets `installsAfter` [common-utils](https://github.com/devcontainers/features/tree/main/src/common-utils) and [azure-cli](https://github.com/devcontainers/features/tree/main/src/azure-cli). Both are **soft** dependencies: the Dev Containers CLI orders them when they appear in your `features` block; if you omit them, `solo-vault` still installs.

On Microsoft dev container bases, omit common-utils. List Azure CLI when you want `sv run` without extra setup. See [Common-utils dependency](../guides/common-utils.md).

## Further reading

- [Source on GitHub](https://github.com/markheydon/devcontainer-features/tree/main/src/solo-vault)
- [Solo Vault product docs](https://markheydon.me.uk/solo-vault/)
- [Report an issue](https://github.com/markheydon/devcontainer-features/issues)